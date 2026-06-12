# frozen_string_literal: true

module Aiko
  module Tools
    class Search < Base
      MAX_MATCHES = 200

      def name
        "search"
      end

      def description
        "Search file contents with a Ruby regular expression (like grep). " \
          "Returns matching lines as 'path:line_number: line'. " \
          "Optionally restrict to a subdirectory and/or a filename glob like '*.rb'."
      end

      def input_schema
        {
          "type" => "object",
          "properties" => {
            "pattern" => {
              "type" => "string",
              "description" => "Ruby regular expression to search for"
            },
            "path" => {
              "type" => "string",
              "description" => "Directory to search, relative to the working directory (default: working directory)"
            },
            "glob" => {
              "type" => "string",
              "description" => "Filename glob filter, e.g. '*.rb'"
            }
          },
          "required" => ["pattern"]
        }
      end

      def call(arguments)
        regexp = begin
          Regexp.new(arguments.fetch("pattern"))
        rescue RegexpError => e
          return "Error: invalid regexp: #{e.message}"
        end

        base = resolve_path(arguments["path"] || ".")
        return "Error: no such directory: #{arguments["path"]}" unless File.directory?(base)

        matches = search_files(base, regexp, arguments["glob"])
        return "(no matches)" if matches.empty?

        truncated = matches.size > MAX_MATCHES
        matches = matches.first(MAX_MATCHES)
        matches << "[#{MAX_MATCHES}マッチを超えたため省略しました]" if truncated
        truncate(matches.join("\n"))
      end

      private

      def search_files(base, regexp, glob)
        matches = []
        each_text_file(base) do |path|
          next if glob && !File.fnmatch?(glob, File.basename(path))

          relative = path.delete_prefix(workdir + File::SEPARATOR)
          begin
            File.foreach(path).with_index(1) do |line, number|
              matches << "#{relative}:#{number}: #{line.chomp}" if regexp.match?(line)
              break if matches.size > MAX_MATCHES
            end
          rescue ArgumentError
            # 非UTF-8バイト列を含むファイルはスキップ
          end
          break if matches.size > MAX_MATCHES
        end
        matches
      end

      def each_text_file(dir, &block)
        Dir.children(dir).sort.each do |entry|
          next if entry.start_with?(".") || ListFiles::EXCLUDED_DIRS.include?(entry)

          full = File.join(dir, entry)
          if File.directory?(full)
            each_text_file(full, &block)
          elsif File.file?(full) && !binary?(full)
            block.call(full)
          end
        end
      end

      def binary?(path)
        head = File.binread(path, 8192) || ""
        head.include?("\x00")
      end
    end
  end
end
