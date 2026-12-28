# frozen_string_literal: true

require "trysac/sidekiq_job_insights"

RSpec.describe Trysac::SidekiqJobInsights::Text do
  it "never returns more than the maximum length" do
    rng = Random.new(42)
    20.times do
      s = Array.new(rng.rand(1..400)) { (97 + rng.rand(26)).chr }.join
      expect(described_class.normalize(s).length).to be <= described_class::MAX_LENGTH
    end
  end
end
