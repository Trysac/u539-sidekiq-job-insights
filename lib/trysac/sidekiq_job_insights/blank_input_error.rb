# frozen_string_literal: true

# Namespace of the gems of this author.
module Trysac
  module SidekiqJobInsights
    # Base error of the library.
    class BlankInputError < ArgumentError
      # @return [String] stable machine-readable code
      def code
        "blank_input"
      end

      # @return [String] the message
      def message
        "input is blank"
      end
    end
  end
end
