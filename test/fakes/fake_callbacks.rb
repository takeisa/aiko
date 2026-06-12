# frozen_string_literal: true

class FakeCallbacks
  attr_reader :events

  def initialize(confirm: true)
    @confirm = confirm
    @events = []
  end

  def on_assistant_text(text)
    @events << [:assistant_text, text]
  end

  def on_request_start
    @events << [:request_start]
  end

  def on_request_end
    @events << [:request_end]
  end

  def on_tool_start(name, arguments)
    @events << [:tool_start, name, arguments]
  end

  def on_tool_result(name, result)
    @events << [:tool_result, name, result]
  end

  def confirm?(message)
    @events << [:confirm, message]
    @confirm
  end
end
