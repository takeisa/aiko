# frozen_string_literal: true

class FakeLLMClient < Aiko::LLM::Client
  attr_reader :calls

  def initialize(responses)
    super()
    @responses = responses.dup
    @calls = []
  end

  def chat(messages:, tools: [])
    @calls << { messages: messages.map(&:dup), tools: tools }
    @responses.shift or raise "FakeLLMClient: script exhausted (chat called #{@calls.size} times)"
  end
end
