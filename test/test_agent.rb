# frozen_string_literal: true

require_relative "test_helper"
require_relative "fakes/fake_llm_client"
require_relative "fakes/fake_callbacks"
require "tmpdir"

class TestAgent < Minitest::Test
  include ResponseHelpers

  def setup
    @workdir = Dir.mktmpdir
    @registry = Aiko::Tools::Registry.new
    @registry.register(Aiko::Tools::ReadFile.new(workdir: @workdir))
    @registry.register(Aiko::Tools::WriteFile.new(workdir: @workdir))
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def build_agent(responses, callbacks: FakeCallbacks.new, max_iterations: 20)
    @llm = FakeLLMClient.new(responses)
    @callbacks = callbacks
    @conversation = Aiko::Conversation.new(system_prompt: "SYSTEM")
    Aiko::Agent.new(llm: @llm, registry: @registry, callbacks: @callbacks,
                    conversation: @conversation, max_iterations: max_iterations)
  end

  def test_text_only_response_finishes_in_one_round
    agent = build_agent([text_response("done")])
    assert_equal "done", agent.run("hi")
    assert_equal 1, @llm.calls.size
    assert_includes @callbacks.events, [:assistant_text, "done"]
  end

  def test_tool_call_round_trip
    File.write(File.join(@workdir, "a.txt"), "hello\n")
    agent = build_agent([
      tool_call_response("read_file", { "path" => "a.txt" }),
      text_response("読みました")
    ])
    assert_equal "読みました", agent.run("read a.txt")

    tool_message = @llm.calls[1][:messages].find { |m| m["role"] == "tool" }
    assert_equal "call_1", tool_message["tool_call_id"]
    assert_equal "1: hello\n", tool_message["content"]
  end

  def test_multiple_tool_calls_in_one_response
    File.write(File.join(@workdir, "a.txt"), "A\n")
    File.write(File.join(@workdir, "b.txt"), "B\n")
    calls = [
      Aiko::LLM::ToolCall.new(id: "call_a", name: "read_file", arguments: { "path" => "a.txt" }),
      Aiko::LLM::ToolCall.new(id: "call_b", name: "read_file", arguments: { "path" => "b.txt" })
    ]
    multi = Aiko::LLM::Response.new(content: nil, tool_calls: calls,
                                    raw_message: { "role" => "assistant", "content" => nil })
    agent = build_agent([multi, text_response("done")])
    agent.run("read both")

    tool_messages = @llm.calls[1][:messages].select { |m| m["role"] == "tool" }
    assert_equal %w[call_a call_b], tool_messages.map { |m| m["tool_call_id"] }
    assert_equal ["1: A\n", "1: B\n"], tool_messages.map { |m| m["content"] }
  end

  def test_unknown_tool_continues_loop
    agent = build_agent([
      tool_call_response("no_such_tool", {}),
      text_response("recovered")
    ])
    assert_equal "recovered", agent.run("go")
    tool_message = @llm.calls[1][:messages].find { |m| m["role"] == "tool" }
    assert_equal "Error: unknown tool 'no_such_tool'", tool_message["content"]
  end

  def test_declined_approval_continues_loop
    agent = build_agent(
      [
        tool_call_response("write_file", { "path" => "a.txt", "content" => "x" }),
        text_response("了解しました")
      ],
      callbacks: FakeCallbacks.new(confirm: false)
    )
    assert_equal "了解しました", agent.run("write")
    tool_message = @llm.calls[1][:messages].find { |m| m["role"] == "tool" }
    assert_equal "User declined to run this tool.", tool_message["content"]
    refute File.exist?(File.join(@workdir, "a.txt"))
  end

  def test_parse_error_tool_call_not_dispatched
    agent = build_agent([
      tool_call_response("write_file", {}, parse_error: "unexpected token"),
      text_response("done")
    ])
    agent.run("go")
    tool_message = @llm.calls[1][:messages].find { |m| m["role"] == "tool" }
    assert_equal "Error: invalid tool arguments JSON: unexpected token", tool_message["content"]
    refute @callbacks.events.any? { |e| e.first == :confirm }
  end

  def test_max_iterations_reached
    File.write(File.join(@workdir, "a.txt"), "x\n")
    responses = Array.new(3) { tool_call_response("read_file", { "path" => "a.txt" }) }
    agent = build_agent(responses, max_iterations: 3)
    assert_equal "(最大ループ回数に達したため処理を打ち切りました)", agent.run("loop")
    assert_equal 3, @llm.calls.size
  end

  def test_callback_order
    File.write(File.join(@workdir, "a.txt"), "x\n")
    agent = build_agent([
      tool_call_response("read_file", { "path" => "a.txt" }),
      text_response("done")
    ])
    agent.run("go")
    kinds = @callbacks.events.map(&:first)
    assert_equal %i[request_start request_end tool_start tool_result
                    request_start request_end assistant_text], kinds
  end

  def test_request_end_called_even_on_api_error
    failing_llm = Class.new(Aiko::LLM::Client) do
      def chat(messages:, tools: [])
        raise Aiko::LLM::APIError, "boom"
      end
    end.new
    callbacks = FakeCallbacks.new
    conversation = Aiko::Conversation.new(system_prompt: "SYSTEM")
    agent = Aiko::Agent.new(llm: failing_llm, registry: @registry, callbacks: callbacks,
                            conversation: conversation, max_iterations: 3)
    assert_raises(Aiko::LLM::APIError) { agent.run("go") }
    assert_equal [[:request_start], [:request_end]], callbacks.events
  end
end
