# frozen_string_literal: true

require_relative "../test_helper"

class StubOpenAICompatible < Aiko::LLM::OpenAICompatible
  attr_reader :sent_bodies

  def initialize(responses:, **kwargs)
    super(api_key: "test-key", base_url: "https://api.example.com",
          model: "test-model", sleeper: ->(sec) { (@slept ||= []) << sec }, **kwargs)
    @responses = responses
    @sent_bodies = []
  end

  def slept
    @slept || []
  end

  private

  def post_json(body)
    @sent_bodies << body
    @responses.shift or raise "no stub response left"
  end
end

class TestOpenAICompatible < Minitest::Test
  def text_api_response(content = "hello")
    JSON.generate({
      "choices" => [{ "message" => { "role" => "assistant", "content" => content } }],
      "usage" => { "prompt_tokens" => 1, "completion_tokens" => 2 }
    })
  end

  def tool_call_api_response(arguments_json)
    JSON.generate({
      "choices" => [{
        "message" => {
          "role" => "assistant",
          "content" => nil,
          "tool_calls" => [{
            "id" => "call_1",
            "type" => "function",
            "function" => { "name" => "read_file", "arguments" => arguments_json }
          }]
        }
      }]
    })
  end

  def test_request_body_contains_model_and_messages
    client = StubOpenAICompatible.new(responses: [[200, text_api_response]])
    messages = [{ "role" => "user", "content" => "hi" }]
    client.chat(messages: messages)
    body = client.sent_bodies.first
    assert_equal "test-model", body["model"]
    assert_equal messages, body["messages"]
    refute body.key?("tools")
  end

  def test_request_body_contains_tools_when_given
    client = StubOpenAICompatible.new(responses: [[200, text_api_response]])
    tools = [{ "type" => "function", "function" => { "name" => "t" } }]
    client.chat(messages: [], tools: tools)
    assert_equal tools, client.sent_bodies.first["tools"]
  end

  def test_text_response
    client = StubOpenAICompatible.new(responses: [[200, text_api_response("hi there")]])
    response = client.chat(messages: [])
    assert_equal "hi there", response.content
    assert_empty response.tool_calls
    assert_equal "assistant", response.raw_message["role"]
    assert_equal({ "prompt_tokens" => 1, "completion_tokens" => 2 }, response.usage)
  end

  def test_tool_call_response
    client = StubOpenAICompatible.new(
      responses: [[200, tool_call_api_response('{"path": "a.txt"}')]]
    )
    response = client.chat(messages: [])
    assert_equal "", response.content
    tool_call = response.tool_calls.first
    assert_equal "call_1", tool_call.id
    assert_equal "read_file", tool_call.name
    assert_equal({ "path" => "a.txt" }, tool_call.arguments)
    assert_nil tool_call.parse_error
  end

  def test_invalid_arguments_json_sets_parse_error
    client = StubOpenAICompatible.new(responses: [[200, tool_call_api_response("{not json")]])
    tool_call = client.chat(messages: []).tool_calls.first
    assert_equal({}, tool_call.arguments)
    refute_nil tool_call.parse_error
  end

  def test_http_error_raises_api_error
    client = StubOpenAICompatible.new(responses: [[400, '{"error": "bad request"}']])
    error = assert_raises(Aiko::LLM::APIError) { client.chat(messages: []) }
    assert_includes error.message, "400"
    assert_includes error.message, "bad request"
  end

  def test_retry_on_429_then_success
    client = StubOpenAICompatible.new(
      responses: [[429, "rate limited"], [429, "rate limited"], [200, text_api_response]]
    )
    response = client.chat(messages: [])
    assert_equal "hello", response.content
    assert_equal [1, 4], client.slept
    assert_equal 3, client.sent_bodies.size
  end

  def test_three_failures_raise_api_error
    client = StubOpenAICompatible.new(
      responses: [[500, "boom"], [500, "boom"], [500, "boom"]]
    )
    error = assert_raises(Aiko::LLM::APIError) { client.chat(messages: []) }
    assert_includes error.message, "500"
  end

  def test_invalid_response_json_raises_api_error
    client = StubOpenAICompatible.new(responses: [[200, "not json"]])
    assert_raises(Aiko::LLM::APIError) { client.chat(messages: []) }
  end

  def test_missing_choices_raises_api_error
    client = StubOpenAICompatible.new(responses: [[200, '{"choices": []}']])
    assert_raises(Aiko::LLM::APIError) { client.chat(messages: []) }
  end
end
