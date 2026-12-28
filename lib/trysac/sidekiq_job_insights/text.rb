# frozen_string_literal: true

module Trysac
  module SidekiqJobInsights
    # Helpers for job class names.
    module Text
      # Maximum length of a stored class name.
      MAX_LENGTH = 200

      # Normalizes a class name: trims and truncates it.
      #
      # @param input [String] the class name
      # @return [String] the trimmed class name
      # @raise [BlankInputError] when nothing is left after trimming
      def self.normalize(input)
        trimmed = input.to_s.strip
        raise BlankInputError if trimmed.empty?

        trimmed.tr("|", "/")[0, MAX_LENGTH]
      end
    end
  end
end
