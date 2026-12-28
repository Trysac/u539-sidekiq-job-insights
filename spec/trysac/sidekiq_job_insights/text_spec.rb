# frozen_string_literal: true

require "trysac/sidekiq_job_insights"

RSpec.describe Trysac::SidekiqJobInsights::Text do
  it "trims" do
    expect(described_class.normalize("  Foo ")).to eq("Foo")
  end

  it "raises on blank" do
    expect { described_class.normalize("  ") }.to raise_error(Trysac::SidekiqJobInsights::BlankInputError) { |e|
      expect(e.code).to eq("blank_input")
      expect(e.message).to eq("input is blank")
    }
  end
end
