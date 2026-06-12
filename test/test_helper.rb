# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "aiko"
require "minitest/autorun"

module ResponseHelpers
  def text_response(content)
    Aiko::LLM::Response.new(
      content: content,
      raw_message: { "role" => "assistant", "content" => content }
    )
  end

  def tool_call_response(name, args, id: "call_1", parse_error: nil)
    tool_call = Aiko::LLM::ToolCall.new(id: id, name: name, arguments: args, parse_error: parse_error)
    Aiko::LLM::Response.new(
      content: nil,
      tool_calls: [tool_call],
      raw_message: {
        "role" => "assistant",
        "content" => nil,
        "tool_calls" => [{
          "id" => id,
          "type" => "function",
          "function" => { "name" => name, "arguments" => JSON.generate(args) }
        }]
      }
    )
  end
end
