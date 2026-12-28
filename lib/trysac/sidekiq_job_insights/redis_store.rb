# frozen_string_literal: true

module Trysac
  module SidekiqJobInsights
    # Redis backed store using HINCRBY and EXPIRE in one pipeline. Any client answering
    # pipelined, hgetall and scan_each like the redis gem is accepted.
    class RedisStore
      # Key time to live: 7 days in seconds.
      TTL_SECONDS = 7 * 24 * 60 * 60
      # Key prefix.
      PREFIX = "insights:"

      # @param redis [#pipelined, #hgetall, #scan_each] a client with the API of the redis gem
      # @param ttl [Integer] seconds before keys expire
      def initialize(redis, ttl: TTL_SECONDS)
        @redis = redis
        @ttl = ttl
      end

      # Adds an integer to a field of a key and refreshes the expiry.
      #
      # @param key [String] the key
      # @param field [String] the field
      # @param amount [Integer] the increment
      # @return [Integer] the new value
      def incr(key, field, amount = 1)
        full = PREFIX + key
        results = @redis.pipelined do |pipe|
          pipe.hincrby(full, field, amount)
          pipe.expire(full, @ttl)
        end
        results.first
      end

      # @param key [String] the key
      # @return [Hash{String=>Integer}] the fields of the key
      def fetch(key)
        @redis.hgetall(PREFIX + key).transform_values(&:to_i)
      end

      # @return [Array<String>] all keys without the prefix
      def keys
        @redis.scan_each(match: "#{PREFIX}*").map { |k| k.delete_prefix(PREFIX) }
      end
    end
  end
end
