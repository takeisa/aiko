# frozen_string_literal: true

module Aiko
  module Tools
    class Base
      OUTPUT_LIMIT = 50_000

      def initialize(workdir:)
        @workdir = workdir
      end

      def name
        raise NotImplementedError
      end

      def description
        raise NotImplementedError
      end

      def input_schema
        raise NotImplementedError
      end

      def call(arguments)
        raise NotImplementedError
      end

      def requires_approval?(_arguments)
        false
      end

      def approval_message(arguments)
        "#{name}(#{arguments.inspect})"
      end

      protected

      attr_reader :workdir

      def resolve_path(relative)
        resolved = File.expand_path(relative, workdir)
        unless resolved == workdir || resolved.start_with?(workdir + File::SEPARATOR)
          raise ToolError, "path escapes the working directory: #{relative}"
        end
        resolved
      end

      def truncate(text, limit = OUTPUT_LIMIT)
        return text if text.length <= limit

        "#{text[0, limit]}\n[出力が長いため切り詰めました]"
      end
    end
  end
end
