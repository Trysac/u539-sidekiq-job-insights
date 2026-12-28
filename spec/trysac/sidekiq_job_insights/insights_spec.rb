# frozen_string_literal: true

require "trysac/sidekiq_job_insights"
require "sidekiq"
require "sidekiq/testing"
require "logger"
require "stringio"

module InsightsSpecSupport
  NOW = Time.at(1_700_000_000)

  # Double recording redis commands.
  class FakeRedis
    attr_reader :commands

    def initialize
      @commands = []
      @hashes = Hash.new { |h, k| h[k] = Hash.new(0) }
    end

    def hincrby(key, field, amount)
      @commands << ["HINCRBY", key, field, amount]
      @hashes[key][field] += amount
    end

    def expire(key, ttl)
      @commands << ["EXPIRE", key, ttl]
    end

    def hgetall(key)
      @hashes[key].transform_values(&:to_s)
    end

    def pipelined
      yield self
      @commands.last(2).map { 1 }
    end

    def scan_each(match:)
      prefix = match.delete_suffix("*")
      @hashes.keys.select { |k| k.start_with?(prefix) }.each
    end
  end

  # Store that always fails.
  class BrokenStore
    def incr(*)
      raise "boom"
    end
  end

  # Sidekiq-like worker class for the chain.
  class SampleJob
    include Sidekiq::Job
  end
end

RSpec.describe "Trysac::SidekiqJobInsights" do
  shared_examples "a store" do
    it "increments and fetches" do
      store.incr("k", "f")
      store.incr("k", "f", 4)
      expect(store.fetch("k")).to eq("f" => 5)
      expect(store.keys).to eq(["k"])
    end

    it "returns empty for unknown keys" do
      expect(store.fetch("none")).to eq({})
    end
  end

  describe Trysac::SidekiqJobInsights::MemoryStore do
    let(:store) { described_class.new }

    it_behaves_like "a store"

    it "evicts beyond max keys" do
      small = described_class.new(max_keys: 2)
      5.times { |i| small.incr("k#{i}", "f") }
      expect(small.keys).to eq(%w[k3 k4])
    end

    it "rejects a limit that is not a positive Integer" do
      [0, -1, nil, 1.5].each do |limit|
        expect { described_class.new(max_keys: limit) }.to raise_error(ArgumentError, /max_keys/)
      end
    end

    it "counts 8000 samples from 8 threads" do
      store = described_class.new
      insights = Trysac::SidekiqJobInsights::Insights.new(store: store, clock: -> { InsightsSpecSupport::NOW })
      Array.new(8) do
        Thread.new do
          1000.times do
            insights.record(job_class: "A", duration_ms: 1, wait_ms: 0, failed: false)
          end
        end
      end.each(&:join)
      expect(insights.report["A"][:count]).to eq(8000)
    end
  end

  describe Trysac::SidekiqJobInsights::RedisStore do
    let(:redis) { InsightsSpecSupport::FakeRedis.new }
    let(:store) { described_class.new(redis) }

    it_behaves_like "a store"

    it "issues HINCRBY and EXPIRE with a 7 day ttl" do
      store.incr("k", "f")
      expect(redis.commands.map(&:first)).to eq(%w[HINCRBY EXPIRE])
      expect(redis.commands.last.last).to eq(7 * 24 * 3600)
    end
  end

  describe Trysac::SidekiqJobInsights::Insights do
    let(:store) { Trysac::SidekiqJobInsights::MemoryStore.new }
    let(:insights) { described_class.new(store: store, clock: -> { InsightsSpecSupport::NOW }) }

    it "puts durations in fixed buckets" do
      [10, 20, 30, 40, 1000].each { |d| insights.record(job_class: "J", duration_ms: d, wait_ms: 0, failed: false) }
      r = insights.report["J"]
      expect(r[:p50_ms]).to eq(50)
      expect(r[:p99_ms]).to eq(1000)
      expect(r[:p95_ms]).to eq(1000)
    end

    it "reports failures and retried_ok" do
      insights.record(job_class: "J", duration_ms: 1, wait_ms: 0, failed: true)
      insights.record(job_class: "J", duration_ms: 1, wait_ms: 0, failed: false, attempt: 3)
      r = insights.report["J"]
      expect([r[:count], r[:failed], r[:failure_rate], r[:retried_ok]]).to eq([2, 1, 0.5, 1])
    end

    it "maps huge durations to the last bucket" do
      expect(insights.bucket_for(10**9)).to eq(60_000)
    end

    it "returns nil rate and percentile for empty counts" do
      store.incr("job|Z|0", "count", 0)
      r = insights.report["Z"]
      expect([r[:failure_rate], r[:p50_ms]]).to eq([nil, nil])
    end

    it "never stores arguments" do
      insights.record(job_class: "J", duration_ms: 1, wait_ms: 0, failed: false)
      expect(store.keys.map { |k| store.fetch(k).to_s + k }.join).not_to include("secret-token")
    end
  end

  describe Trysac::SidekiqJobInsights::ServerMiddleware do
    let(:store) { Trysac::SidekiqJobInsights::MemoryStore.new }
    let(:insights) { Trysac::SidekiqJobInsights::Insights.new(store: store, clock: -> { InsightsSpecSupport::NOW }) }
    let(:log) { StringIO.new }
    let(:mw) do
      ticks = [10.0, 10.12]
      described_class.new(insights: insights, clock: -> { ticks.shift }, wall: -> { 1000.8 },
                          logger: Logger.new(log))
    end
    let(:job) { { "class" => "Foo", "args" => ["secret-token"], "enqueued_at" => 1_000_000 } }

    it "records duration 120 and wait 800 and returns the block value" do
      expect(mw.call(nil, job, "q") { :ok }).to eq(:ok)
      key = store.keys.first
      expect(store.fetch(key)).to include("duration_ms" => 120, "wait_ms" => 800, "count" => 1)
      expect(store.keys.join + store.keys.map { |k| store.fetch(k).to_s }.join).not_to include("secret-token")
    end

    it "measures the wait of a job enqueued by Sidekiq itself" do
      Sidekiq::Testing.fake! do
        InsightsSpecSupport::SampleJob.perform_async
        queued = InsightsSpecSupport::SampleJob.jobs.last
        late = described_class.new(insights: insights, wall: -> { (queued["enqueued_at"] / 1000.0) + 5 })
        late.call(nil, queued, "default") { :ok }
      end
      expect(store.fetch(store.keys.first)).to include("wait_ms" => 5000)
    ensure
      InsightsSpecSupport::SampleJob.clear
    end

    it "counts failures and re-raises" do
      expect { mw.call(nil, job, "q") { raise ArgumentError, "x" } }.to raise_error(ArgumentError)
      expect(insights.report["Foo"][:failed]).to eq(1)
    end

    it "computes the attempt" do
      expect(described_class.attempt({ "retry_count" => 1 })).to eq(3)
      expect(described_class.attempt({})).to eq(1)
      expect(described_class.attempt({ "retry_count" => 0 })).to eq(2)
    end

    it "survives a failing store and logs a warning" do
      bad = described_class.new(insights: Trysac::SidekiqJobInsights::Insights.new(store: InsightsSpecSupport::BrokenStore.new),
                                clock: -> { 1.0 }, wall: -> { 0.0 }, logger: Logger.new(log))
      expect(bad.call(nil, job, "q") { 7 }).to eq(7)
      expect(log.string).to include("insights store failed")
    end

    it "handles jobs without enqueued_at and wrapped classes" do
      mw.call(nil, { "class" => "X", "wrapped" => "Wrapped" }, "q") { 1 }
      expect(insights.report.keys).to eq(["Wrapped"])
    end

    it "works with Sidekiq::Testing.inline! and Insights.report" do
      Sidekiq::Testing.inline! do
        expect(mw.call(nil, job, "q") { :ok }).to eq(:ok)
      end
      expect(insights.report["Foo"][:count]).to eq(1)
    end

    it "runs via Sidekiq::Middleware::Chain#invoke" do
      chain = Sidekiq::Middleware::Chain.new(Sidekiq.default_configuration)
      chain.add(described_class, insights: insights)
      chain.invoke(InsightsSpecSupport::SampleJob.new, { "class" => "Inv" }, "default") { :done }
      expect(insights.report["Inv"][:count]).to eq(1)
    end

    it "runs in a real Sidekiq middleware chain" do
      chain = Sidekiq::Middleware::Chain.new(Sidekiq.default_configuration)
      chain.add(described_class, insights: insights)
      chain.invoke(InsightsSpecSupport::SampleJob.new, { "class" => "Chained" }, "default") { :done }
      expect(insights.report["Chained"][:count]).to eq(1)
    end
  end
end
