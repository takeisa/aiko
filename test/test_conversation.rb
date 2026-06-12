# frozen_string_literal: true

require_relative "test_helper"

class TestConversation < Minitest::Test
  def setup
    @conversation = Aiko::Conversation.new(system_prompt: "SYSTEM")
  end

  def test_initial_state_has_only_system_message
    assert_equal [{ "role" => "system", "content" => "SYSTEM" }], @conversation.messages
  end

  def test_add_user
    @conversation.add_user("hello")
    assert_equal({ "role" => "user", "content" => "hello" }, @conversation.messages.last)
  end

  def test_add_assistant_keeps_message_as_is
    message = { "role" => "assistant", "content" => nil, "tool_calls" => [{ "id" => "call_1" }] }
    @conversation.add_assistant(message)
    assert_equal message, @conversation.messages.last
  end

  def test_add_tool_result
    @conversation.add_tool_result(tool_call_id: "call_1", content: "ok")
    assert_equal(
      { "role" => "tool", "tool_call_id" => "call_1", "content" => "ok" },
      @conversation.messages.last
    )
  end

  def test_clear_keeps_only_system_message
    @conversation.add_user("hello")
    @conversation.add_assistant({ "role" => "assistant", "content" => "hi" })
    @conversation.clear
    assert_equal [{ "role" => "system", "content" => "SYSTEM" }], @conversation.messages
  end
end
