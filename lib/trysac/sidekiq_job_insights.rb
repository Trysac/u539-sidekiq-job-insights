# frozen_string_literal: true

require_relative "sidekiq_job_insights/version"
require_relative "sidekiq_job_insights/blank_input_error"
require_relative "sidekiq_job_insights/text"

# The namespace of the Trysac factory's Ruby libraries.
module Trysac
  # Sidekiq middleware that records duration, waiting time, failures and retries per job class and answers which ones need work
  module SidekiqJobInsights
  end
end
