# frozen_string_literal: true

require "json"

module Aiko
  class Config
    DEFAULTS = {
      base_url: "https://api.deepseek.com",
      model: "deepseek-v4-flash",
      max_iterations: 20
    }.freeze

    FILE_KEYS = %w[base_url model max_iterations].freeze

    attr_reader :api_key, :base_url, :model, :max_iterations, :workdir

    def self.load(cli_options = {}, config_path: default_config_path, env: ENV)
      file = load_file(config_path)
      merged = DEFAULTS.dup
      FILE_KEYS.each do |key|
        merged[key.to_sym] = file[key] if file.key?(key)
      end
      merged[:base_url] = env["AIKO_BASE_URL"] if env["AIKO_BASE_URL"]
      merged[:model] = env["AIKO_MODEL"] if env["AIKO_MODEL"]
      merged[:api_key] = env["AIKO_API_KEY"]
      %i[api_key base_url model max_iterations workdir].each do |key|
        merged[key] = cli_options[key] if cli_options.key?(key) && !cli_options[key].nil?
      end
      new(**merged)
    end

    def self.default_config_path
      File.join(Dir.home, ".aiko", "config.json")
    end

    def self.load_file(path)
      return {} unless File.exist?(path)

      JSON.parse(File.read(path))
    rescue JSON::ParserError => e
      raise ConfigError, "invalid JSON in config file #{path}: #{e.message}"
    end
    private_class_method :load_file

    def initialize(api_key:, base_url:, model:, max_iterations:, workdir: nil)
      @api_key = api_key
      @base_url = base_url
      @model = model
      @max_iterations = max_iterations
      @workdir = File.expand_path(workdir || Dir.pwd)
      validate!
    end

    private

    def validate!
      raise ConfigError, "API key is not set (set AIKO_API_KEY)" if @api_key.nil? || @api_key.empty?
      raise ConfigError, "base_url must start with http:// or https://: #{@base_url}" unless %r{\Ahttps?://}.match?(@base_url)
      unless @max_iterations.is_a?(Integer) && @max_iterations.positive?
        raise ConfigError, "max_iterations must be a positive integer: #{@max_iterations.inspect}"
      end
    end
  end
end
