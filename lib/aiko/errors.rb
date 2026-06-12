# frozen_string_literal: true

module Aiko
  class Error < StandardError; end
  class ConfigError < Error; end

  module LLM
    class APIError < Error; end
  end

  module Tools
    class ToolError < Error; end
  end
end
