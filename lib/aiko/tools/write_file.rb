# frozen_string_literal: true

require "fileutils"

module Aiko
  module Tools
    class WriteFile < Base
      def name
        "write_file"
      end

      def description
        "Create a new file or overwrite an existing file with the given content. " \
          "Parent directories are created automatically."
      end

      def input_schema
        {
          "type" => "object",
          "properties" => {
            "path" => {
              "type" => "string",
              "description" => "File path relative to the working directory"
            },
            "content" => {
              "type" => "string",
              "description" => "Full content to write to the file"
            }
          },
          "required" => %w[path content]
        }
      end

      def call(arguments)
        path = resolve_path(arguments.fetch("path"))
        content = arguments.fetch("content")
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, content)
        "Wrote #{content.bytesize} bytes to #{arguments["path"]}"
      end

      def requires_approval?(_arguments)
        true
      end

      def approval_message(arguments)
        path = resolve_path(arguments.fetch("path"))
        content = arguments.fetch("content")
        action = File.exist?(path) ? "上書き" : "新規作成"
        preview = content.lines.first(5).join
        "write_file: #{arguments["path"]} を#{action}します（#{content.bytesize} bytes）\n--- 内容（先頭5行） ---\n#{preview}"
      end
    end
  end
end
