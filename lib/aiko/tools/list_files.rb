# frozen_string_literal: true

module Aiko
  module Tools
    class ListFiles < Base
      EXCLUDED_DIRS = %w[.git node_modules vendor tmp].freeze
      MAX_ENTRIES = 1_000

      def name
        "list_files"
      end

      def description
        "List files and directories. Directories have a trailing '/'. " \
          "Set recursive to true to list the whole tree (hidden files and " \
          "directories like .git/node_modules are skipped when recursive)."
      end

      def input_schema
        {
          "type" => "object",
          "properties" => {
            "path" => {
              "type" => "string",
              "description" => "Directory path relative to the working directory (default: working directory)"
            },
            "recursive" => {
              "type" => "boolean",
              "description" => "List entries recursively (default: false)"
            }
          },
          "required" => []
        }
      end

      def call(arguments)
        base = resolve_path(arguments["path"] || ".")
        return "Error: no such directory: #{arguments["path"]}" unless File.directory?(base)

        entries = arguments["recursive"] ? collect_recursive(base) : collect_flat(base)
        entries.sort!
        return "(empty)" if entries.empty?

        if entries.size > MAX_ENTRIES
          entries = entries.first(MAX_ENTRIES)
          entries << "[#{MAX_ENTRIES}エントリを超えたため省略しました]"
        end
        truncate(entries.join("\n"))
      end

      private

      def collect_flat(base)
        Dir.children(base).map do |entry|
          File.directory?(File.join(base, entry)) ? "#{entry}/" : entry
        end
      end

      def collect_recursive(base, prefix = "")
        entries = []
        Dir.children(base).each do |entry|
          next if entry.start_with?(".") || EXCLUDED_DIRS.include?(entry)

          full = File.join(base, entry)
          relative = prefix.empty? ? entry : "#{prefix}/#{entry}"
          if File.directory?(full)
            entries << "#{relative}/"
            entries.concat(collect_recursive(full, relative))
          else
            entries << relative
          end
        end
        entries
      end
    end
  end
end
