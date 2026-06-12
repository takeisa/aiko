# frozen_string_literal: true

require_relative "test_helper"
require "stringio"

class TestUI < Minitest::Test
  def build_ui(input: "", auto_approve: false)
    @input = StringIO.new(input)
    @output = StringIO.new
    @error = StringIO.new
    Aiko::UI.new(input: @input, output: @output, error: @error, auto_approve: auto_approve)
  end

  def tty_input(text)
    io = StringIO.new(text)
    def io.tty? = true
    io
  end

  def tty_output
    io = StringIO.new
    def io.tty? = true
    io
  end

  def test_confirm_yes
    ui = Aiko::UI.new(input: tty_input("y\n"), output: StringIO.new, error: StringIO.new)
    assert ui.confirm?("really?")
  end

  def test_confirm_no
    ui = Aiko::UI.new(input: tty_input("n\n"), output: StringIO.new, error: StringIO.new)
    refute ui.confirm?("really?")
  end

  def test_confirm_empty_input_is_decline
    ui = Aiko::UI.new(input: tty_input("\n"), output: StringIO.new, error: StringIO.new)
    refute ui.confirm?("really?")
  end

  def test_confirm_auto_approve_skips_input
    ui = build_ui(auto_approve: true)
    assert ui.confirm?("really?")
    assert_empty @output.string
  end

  def test_confirm_non_tty_auto_declines
    ui = build_ui(input: "y\n")
    refute ui.confirm?("really?")
  end

  def test_no_ansi_codes_on_non_tty
    ui = build_ui
    ui.on_tool_start("read_file", { "path" => "a.txt" })
    ui.on_tool_result("read_file", "line\n")
    refute_includes @output.string, "\e["
  end

  def test_tool_result_limited_to_five_lines
    ui = build_ui
    ui.on_tool_result("x", (1..10).map { |i| "line#{i}" }.join("\n"))
    assert_equal 5, @output.string.lines.size
    assert_includes @output.string, "line5"
    refute_includes @output.string, "line6"
  end

  def test_tool_start_line_truncated
    ui = build_ui
    ui.on_tool_start("write_file", { "content" => "x" * 300 })
    line = @output.string.lines.first.chomp
    assert_operator line.length, :<=, 121
    assert line.end_with?("…")
  end

  def test_request_indicator_shown_and_cleared_on_tty
    output = tty_output
    ui = Aiko::UI.new(input: StringIO.new, output: output, error: StringIO.new)
    ui.on_request_start
    assert_includes output.string, "考え中…"
    ui.on_request_end
    assert_includes output.string, "\r\e[K"
  end

  def test_request_indicator_silent_on_non_tty
    ui = build_ui
    ui.on_request_start
    ui.on_request_end
    assert_empty @output.string
  end

  def test_error_goes_to_stderr
    ui = build_ui
    ui.show_error("boom")
    assert_equal "Error: boom\n", @error.string
  end
end
