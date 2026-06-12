# frozen_string_literal: true

module Aiko
  module LLM
    class ToolCall
      attr_reader :id, :name, :arguments, :parse_error

      def initialize(id:, name:, arguments:, parse_error: nil)
        @id = id
        @name = name
        @arguments = arguments
        @parse_error = parse_error
        freeze
      end
    end

    class Response
      attr_reader :content, :tool_calls, :raw_message, :usage

      def initialize(content:, tool_calls: [], raw_message: {}, usage: {})
        @content = content.to_s
        @tool_calls = tool_calls
        @raw_message = raw_message
        @usage = usage
        freeze
      end

      def tool_calls?
        !tool_calls.empty?
      end
    end
  end
end
