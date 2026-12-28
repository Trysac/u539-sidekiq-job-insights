# frozen_string_literal: true

require "trysac/sidekiq_job_insights/version"
require "trysac/sidekiq_job_insights/blank_input_error"
require "trysac/sidekiq_job_insights/text"
require "trysac/sidekiq_job_insights/memory_store"
require "trysac/sidekiq_job_insights/redis_store"
require "trysac/sidekiq_job_insights/insights"
require "trysac/sidekiq_job_insights/server_middleware"

module Trysac
  # Per class duration, failure and retry insights for Sidekiq jobs.
  module SidekiqJobInsights
  end
end
