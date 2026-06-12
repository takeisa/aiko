# frozen_string_literal: true

module Aiko
  module Tools
    class EditFile < Base
      def name
        "edit_file"
      end

      def description
        "Replace a unique occurrence of old_string with new_string in a file. " \
          "old_string must match exactly one location in the file; read the file first."
      end

      def input_schema
        {
          "type" => "object",
          "properties" => {
            "path" => {
              "type" => "string",
              "description" => "File path relative to the working directory"
            },
            "old_string" => {
              "type" => "string",
              "description" => "Exact text to replace (must be unique in the file)"
            },
            "new_string" => {
              "type" => "string",
              "description" => "Replacement text"
            }
          },
          "required" => %w[path old_string new_string]
        }
      end

      def call(arguments)
        path = resolve_path(arguments.fetch("path"))
        return "Error: no such file: #{arguments["path"]}" unless File.file?(path)

        old_string = arguments.fetch("old_string")
        new_string = arguments.fetch("new_string")
        content = File.read(path)

        count = count_occurrences(content, old_string)
        return "Error: old_string not found" if count.zero?
        return "Error: old_string is not unique (#{count} matches)" if count > 1

        index = content.index(old_string)
        File.write(path, content[0, index] + new_string + content[(index + old_string.length)..])
        "Edited #{arguments["path"]}"
      end

      def requires_approval?(_arguments)
        true
      end

      def approval_message(arguments)
        "edit_file: #{arguments["path"]} を編集します\n--- 置換前 ---\n#{arguments["old_string"]}\n--- 置換後 ---\n#{arguments["new_string"]}"
      end

      private

      # 正規表現メタ文字を含むold_stringでも誤動作しないよう、プレーン文字列として数える
      def count_occurrences(content, old_string)
        return 0 if old_string.empty?

        count = 0
        index = 0
        while (index = content.index(old_string, index))
          count += 1
          index += 1
        end
        count
      end
    end
  end
end
