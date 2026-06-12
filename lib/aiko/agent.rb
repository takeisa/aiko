# frozen_string_literal: true

module Aiko
  class Agent
    MAX_ITERATIONS_MESSAGE = "(最大ループ回数に達したため処理を打ち切りました)"

    attr_reader :conversation

    def initialize(llm:, registry:, callbacks:, conversation:, max_iterations: 20)
      @llm = llm
      @registry = registry
      @callbacks = callbacks
      @conversation = conversation
      @max_iterations = max_iterations
    end

    def run(user_input)
      @conversation.add_user(user_input)
      @max_iterations.times do
        response = request_completion
        return final_answer(response) unless response.tool_calls?

        report_progress(response)
        execute_tool_calls(response.tool_calls)
      end
      @callbacks.on_assistant_text(MAX_ITERATIONS_MESSAGE)
      MAX_ITERATIONS_MESSAGE
    end

    private

    def request_completion
      @callbacks.on_request_start
      response = begin
        @llm.chat(messages: @conversation.messages, tools: @registry.schemas)
      ensure
        @callbacks.on_request_end
      end
      @conversation.add_assistant(response.raw_message)
      response
    end

    def final_answer(response)
      @callbacks.on_assistant_text(response.content)
      response.content
    end

    def report_progress(response)
      @callbacks.on_assistant_text(response.content) unless response.content.empty?
    end

    def execute_tool_calls(tool_calls)
      tool_calls.each do |tool_call|
        @callbacks.on_tool_start(tool_call.name, tool_call.arguments)
        result = execute_tool_call(tool_call)
        @callbacks.on_tool_result(tool_call.name, result)
        @conversation.add_tool_result(tool_call_id: tool_call.id, content: result)
      end
    end

    def execute_tool_call(tool_call)
      if tool_call.parse_error
        "Error: invalid tool arguments JSON: #{tool_call.parse_error}"
      else
        @registry.dispatch(tool_call.name, tool_call.arguments, callbacks: @callbacks)
      end
    end
  end
end
