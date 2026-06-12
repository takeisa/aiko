# frozen_string_literal: true

require "open3"

module Aiko
  module Tools
    class RunCommand < Base
      DEFAULT_TIMEOUT = 60
      MAX_TIMEOUT = 600

      def name
        "run_command"
      end

      def description
        "Run a shell command in the working directory and return its combined " \
          "stdout/stderr with the exit status. Use this to run tests, scripts, " \
          "or inspect the environment."
      end

      def input_schema
        {
          "type" => "object",
          "properties" => {
            "command" => {
              "type" => "string",
              "description" => "Shell command to execute"
            },
            "timeout" => {
              "type" => "integer",
              "description" => "Timeout in seconds (default: 60, max: 600)"
            }
          },
          "required" => ["command"]
        }
      end

      def call(arguments)
        command = arguments.fetch("command")
        timeout = [(arguments["timeout"] || DEFAULT_TIMEOUT).to_i, MAX_TIMEOUT].min
        timeout = DEFAULT_TIMEOUT unless timeout.positive?

        output, status = run_with_timeout(command, timeout)
        return "Error: command timed out after #{timeout} seconds" unless status

        truncate("exit status: #{status.exitstatus}\n--- output ---\n#{output}")
      end

      def requires_approval?(_arguments)
        true
      end

      def approval_message(arguments)
        "run_command: #{arguments["command"]}"
      end

      private

      def run_with_timeout(command, timeout)
        Open3.popen2e(command, chdir: workdir) do |stdin, stdout_err, wait_thread|
          stdin.close
          reader = Thread.new { stdout_err.read }
          if wait_thread.join(timeout)
            [reader.value, wait_thread.value]
          else
            Process.kill("KILL", wait_thread.pid)
            wait_thread.join
            [nil, nil]
          end
        end
      end
    end
  end
end
