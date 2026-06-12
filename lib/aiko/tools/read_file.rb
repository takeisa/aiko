# frozen_string_literal: true

module Aiko
  module Tools
    class ReadFile < Base
      def name
        "read_file"
      end

      def description
        "Read the contents of a text file. Returns the content with line numbers " \
          "(e.g. \"1: ...\"). Use this before editing a file."
      end

      def input_schema
        {
          "type" => "object",
          "properties" => {
            "path" => {
              "type" => "string",
              "description" => "File path relative to the working directory"
            }
          },
          "required" => ["path"]
        }
      end

      def call(arguments)
        path = resolve_path(arguments.fetch("path"))
        return "Error: no such file: #{arguments["path"]}" unless File.exist?(path)
        return "Error: is a directory: #{arguments["path"]}" if File.directory?(path)
        return "Error: binary file: #{arguments["path"]}" if binary?(path)

        numbered = File.read(path).each_line.with_index(1).map do |line, i|
          format("%d: %s", i, line)
        end.join
        truncate(numbered)
      end

      private

      def binary?(path)
        head = File.binread(path, 8192) || ""
        head.include?("\x00")
      end
    end
  end
end
