# frozen_string_literal: true

module Trysac
  module SidekiqJobInsights
    # Thread-safe in-memory counter store with a max-entries bound.
    class MemoryStore
      # Maximum number of distinct keys kept.
      MAX_KEYS = 10_000

      # @param max_keys [Integer] maximum number of distinct keys, at least 1
      # @raise [ArgumentError] when max_keys is not a positive Integer
      def initialize(max_keys: MAX_KEYS)
        raise ArgumentError, "max_keys must be a positive Integer" unless max_keys.is_a?(Integer) && max_keys.positive?

        @max_keys = max_keys
        @data = {}
        @mutex = Mutex.new
      end

      # Adds an integer to a field of a key.
      #
      # @param key [String] the key
      # @param field [String] the field
      # @param amount [Integer] the increment
      # @return [Integer] the new value
      def incr(key, field, amount = 1)
        @mutex.synchronize do
          hash = (@data[key] ||= {})
          evict(key) while @data.size > @max_keys
          hash[field] = hash.fetch(field, 0) + amount
        end
      end

      # @param key [String] the key
      # @return [Hash{String=>Integer}] a copy of the fields of the key
      def fetch(key)
        @mutex.synchronize { (@data[key] || {}).dup }
      end

      # @return [Array<String>] all keys
      def keys
        @mutex.synchronize { @data.keys }
      end

      private

      def evict(current)
        oldest = @data.keys.find { |k| k != current }
        @data.delete(oldest)
      end
    end
  end
end
