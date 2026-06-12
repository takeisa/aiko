# frozen_string_literal: true

module Aiko
  module Tools
    class Registry
      def initialize
        @tools = {}
      end

      def register(tool)
        raise ArgumentError, "tool already registered: #{tool.name}" if @tools.key?(tool.name)

        @tools[tool.name] = tool
      end

      def schemas
        @tools.values.map do |tool|
          {
            "type" => "function",
            "function" => {
              "name" => tool.name,
              "description" => tool.description,
              "parameters" => tool.input_schema
            }
          }
        end
      end

      def dispatch(name, arguments, callbacks:)
        tool = @tools[name]
        return "Error: unknown tool '#{name}'" unless tool

        if tool.requires_approval?(arguments) && !callbacks.confirm?(tool.approval_message(arguments))
          return "User declined to run this tool."
        end

        begin
          tool.call(arguments)
        rescue ToolError, SystemCallError => e
          "Error: #{e.message}"
        end
      end
    end
  end
end
