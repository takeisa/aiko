# frozen_string_literal: true

require_relative "../test_helper"
require "tmpdir"

class TestRunCommand < Minitest::Test
  def setup
    @workdir = Dir.mktmpdir
    @tool = Aiko::Tools::RunCommand.new(workdir: @workdir)
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def test_exit_zero
    result = @tool.call({ "command" => "echo hello" })
    assert_equal "exit status: 0\n--- output ---\nhello\n", result
  end

  def test_nonzero_exit
    result = @tool.call({ "command" => "exit 3" })
    assert_match(/\Aexit status: 3\n/, result)
  end

  def test_stderr_combined
    result = @tool.call({ "command" => "echo out && echo err 1>&2" })
    assert_includes result, "out"
    assert_includes result, "err"
  end

  def test_runs_in_workdir
    result = @tool.call({ "command" => "pwd" })
    assert_includes result, File.realpath(@workdir)
  end

  def test_timeout
    result = @tool.call({ "command" => "sleep 5", "timeout" => 1 })
    assert_equal "Error: command timed out after 1 seconds", result
  end

  def test_requires_approval
    assert @tool.requires_approval?({})
  end

  def test_approval_message_contains_command
    assert_includes @tool.approval_message({ "command" => "rm -rf /" }), "rm -rf /"
  end
end
