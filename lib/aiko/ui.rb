# frozen_string_literal: true

module Aiko
  class UI
    TOOL_ARGS_WIDTH = 120
    RESULT_PREVIEW_LINES = 5

    def initialize(input: $stdin, output: $stdout, error: $stderr, auto_approve: false)
      @input = input
      @output = output
      @error = error
      @auto_approve = auto_approve
    end

    def on_assistant_text(text)
      @output.puts(text)
    end

    def on_request_start
      return unless @output.tty?

      @output.print(dim("考え中…"))
      @output.flush
    end

    def on_request_end
      return unless @output.tty?

      @output.print("\r\e[K")
      @output.flush
    end

    def on_tool_start(name, arguments)
      args = arguments.map { |k, v| "#{k}: #{v.inspect}" }.join(", ")
      line = "⏺ #{bold(name)}(#{args})"
      line = "#{line[0, TOOL_ARGS_WIDTH]}…" if line.length > TOOL_ARGS_WIDTH
      @output.puts(line)
    end

    def on_tool_result(_name, result)
      lines = result.lines.first(RESULT_PREVIEW_LINES)
      lines.each { |line| @output.puts(dim("  #{line.chomp}")) }
    end

    def confirm?(message)
      return true if @auto_approve
      return false unless @input.tty?

      @output.puts(message)
      @output.print("実行しますか？ [y/N] ")
      answer = @input.gets
      !answer.nil? && %w[y Y].include?(answer.strip)
    end

    def show_error(message)
      @error.puts("Error: #{message}")
    end

    def puts(text = "")
      @output.puts(text)
    end

    private

    def bold(text)
      @output.tty? ? "\e[1m#{text}\e[0m" : text
    end

    def dim(text)
      @output.tty? ? "\e[2m#{text}\e[0m" : text
    end
  end
end
