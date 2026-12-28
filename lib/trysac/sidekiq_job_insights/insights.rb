# frozen_string_literal: true

module Trysac
  module SidekiqJobInsights
    # Records job samples into a store and reports per class statistics.
    class Insights
      # Fixed histogram upper limits in milliseconds.
      BUCKETS = [5, 10, 50, 100, 250, 500, 1000, 5000, 10_000, 60_000].freeze
      # Seconds in one hour.
      HOUR = 3600

      # @param store [#incr, #fetch, #keys] the store
      # @param clock [#call] returns the current Time
      def initialize(store:, clock: -> { Time.now })
        @store = store
        @clock = clock
      end

      # Records one job sample. Arguments are never accepted.
      #
      # @param job_class [String] the job class name
      # @param duration_ms [Numeric] the run time
      # @param wait_ms [Numeric] the waiting time
      # @param failed [Boolean] whether the job raised
      # @param attempt [Integer] attempt number, 1 for the first
      # @return [void]
      def record(job_class:, duration_ms:, wait_ms:, failed:, attempt: 1)
        key = key_for(Text.normalize(job_class))
        @store.incr(key, "count")
        @store.incr(key, "duration_ms", duration_ms.round)
        @store.incr(key, "wait_ms", wait_ms.round)
        @store.incr(key, "bucket:#{bucket_for(duration_ms)}")
        @store.incr(key, "failed") if failed
        @store.incr(key, "retried_ok") if !failed && attempt > 1
        nil
      end

      # Builds the report per class, summing hours.
      #
      # @return [Hash{String=>Hash}] statistics per class
      def report
        by_class = @store.keys.group_by { |key| key.split("|", 3)[1] }
        by_class.transform_values { |keys| summarize(sum_hours(keys)) }
      end

      # @param duration_ms [Numeric] a duration
      # @return [Integer] the histogram bucket limit holding it
      def bucket_for(duration_ms)
        BUCKETS.find { |b| duration_ms <= b } || BUCKETS.last
      end

      private

      def key_for(klass)
        hour = (@clock.call.to_i / HOUR) * HOUR
        "job|#{klass}|#{hour}"
      end

      def sum_hours(keys)
        keys.each_with_object(Hash.new(0)) do |key, totals|
          @store.fetch(key).each { |field, value| totals[field] += value }
        end
      end

      def summarize(totals)
        count = totals["count"]
        failed = totals["failed"]
        {
          count: count, failed: failed,
          failure_rate: count.zero? ? nil : failed.fdiv(count),
          p50_ms: percentile(totals, 0.50), p95_ms: percentile(totals, 0.95),
          p99_ms: percentile(totals, 0.99),
          retried_ok: totals["retried_ok"]
        }
      end

      def percentile(totals, quantile)
        total = BUCKETS.sum { |b| totals["bucket:#{b}"] }
        return nil if total.zero?

        target = (quantile * total).ceil
        seen = 0
        BUCKETS.each do |b|
          seen += totals["bucket:#{b}"]
          return b if seen >= target
        end
        BUCKETS.last
      end
    end
  end
end
