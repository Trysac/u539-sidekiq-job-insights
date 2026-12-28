# frozen_string_literal: true

require "logger"

module Trysac
  module SidekiqJobInsights
    # Sidekiq server middleware recording duration, wait, failures and retries.
    class ServerMiddleware
      # Sidekiq builds the middleware with one options Hash, so the options are positional here.
      #
      # @param options [Hash] `insights:` (required, an {Insights}), `clock:` (monotonic time in seconds),
      #   `wall:` (epoch time in seconds) and `logger:` (for warnings)
      def initialize(options)
        configure(**options)
      end

      # Attempt number: no retry_count means 1, retry_count 1 means 3rd attempt
      # (Sidekiq counts the first retry as 0, so the second retry is 1 and the third attempt).
      #
      # @param job [Hash] the job hash
      # @return [Integer] the attempt number
      def self.attempt(job)
        count = job["retry_count"]
        count.nil? ? 1 : count + 2
      end

      # Sidekiq middleware entry point.
      #
      # @param _worker [Object] the worker
      # @param job [Hash] the job hash (arguments are never read)
      # @param _queue [String] the queue
      # @return [Object] the block's value
      def call(_worker, job, _queue)
        wait_ms = wait_for(job)
        started = @clock.call
        failed = true
        result = yield
        failed = false
        result
      ensure
        store_sample(job, started, wait_ms, failed)
      end

      private

      def configure(insights:, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) },
                    wall: -> { Time.now.to_f }, logger: Logger.new($stderr))
        @insights = insights
        @clock = clock
        @wall = wall
        @logger = logger
      end

      def wait_for(job)
        enqueued = job["enqueued_at"]
        return 0 unless enqueued

        # Sidekiq 8 stores enqueued_at in epoch milliseconds.
        [((@wall.call * 1000) - enqueued).round, 0].max
      end

      def store_sample(job, started, wait_ms, failed)
        duration = ((@clock.call - started) * 1000).round
        @insights.record(job_class: (job["wrapped"] || job["class"]).to_s, duration_ms: duration,
                         wait_ms: wait_ms, failed: failed, attempt: self.class.attempt(job))
      rescue StandardError
        @logger.warn("insights store failed")
      end
    end
  end
end
