# frozen_string_literal: true

module Aiko
  class Conversation
    attr_reader :messages

    def initialize(system_prompt:)
      @system_prompt = system_prompt
      @messages = [{ "role" => "system", "content" => system_prompt }]
    end

    def add_user(text)
      @messages << { "role" => "user", "content" => text }
    end

    def add_assistant(message)
      @messages << message
    end

    def add_tool_result(tool_call_id:, content:)
      @messages << { "role" => "tool", "tool_call_id" => tool_call_id, "content" => content }
    end

    def clear
      @messages = [{ "role" => "system", "content" => @system_prompt }]
    end
  end
end
