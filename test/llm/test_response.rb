# frozen_string_literal: true

require_relative "../test_helper"

class TestResponse < Minitest::Test
  def test_nil_content_normalized_to_empty_string
    response = Aiko::LLM::Response.new(content: nil)
    assert_equal "", response.content
  end

  def test_defaults
    response = Aiko::LLM::Response.new(content: "hi")
    assert_equal "hi", response.content
    assert_equal [], response.tool_calls
    assert_equal({}, response.raw_message)
    assert_equal({}, response.usage)
    refute response.tool_calls?
  end

  def test_tool_calls_and_raw_message_held
    tool_call = Aiko::LLM::ToolCall.new(id: "call_1", name: "read_file", arguments: { "path" => "a" })
    raw = { "role" => "assistant", "content" => nil }
    response = Aiko::LLM::Response.new(content: nil, tool_calls: [tool_call], raw_message: raw)
    assert response.tool_calls?
    assert_equal "call_1", response.tool_calls.first.id
    assert_equal "read_file", response.tool_calls.first.name
    assert_equal({ "path" => "a" }, response.tool_calls.first.arguments)
    assert_nil response.tool_calls.first.parse_error
    assert_equal raw, response.raw_message
  end
end
