# frozen_string_literal: true

require_relative "test_helper"

class TestSystemPrompt < Minitest::Test
  def test_returns_non_empty_string
    prompt = Aiko::SystemPrompt.build(workdir: "/tmp/project")
    assert_kind_of String, prompt
    refute_empty prompt
  end

  def test_contains_workdir
    prompt = Aiko::SystemPrompt.build(workdir: "/tmp/aiko-project")
    assert_includes prompt, "/tmp/aiko-project"
  end
end
