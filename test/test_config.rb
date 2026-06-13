# frozen_string_literal: true

require_relative "test_helper"
require "tmpdir"

class TestConfig < Minitest::Test
  NO_FILE = "/nonexistent/aiko-config.json"

  def load_config(cli = {}, env: {}, config_path: NO_FILE)
    env = { "AIKO_API_KEY" => "test-key" }.merge(env)
    Aiko::Config.load(cli, config_path: config_path, env: env)
  end

  def test_defaults
    config = load_config
    assert_equal "test-key", config.api_key
    assert_equal "https://api.deepseek.com", config.base_url
    assert_equal "deepseek-v4-flash", config.model
    assert_equal 20, config.max_iterations
    assert_equal File.expand_path(Dir.pwd), config.workdir
  end

  def test_workdir_normalized_to_absolute_path
    config = load_config({ workdir: "." })
    assert_equal File.expand_path("."), config.workdir
  end

  def test_priority_cli_over_env_over_file
    with_config_file({ "base_url" => "https://file.example.com", "model" => "file-model" }) do |path|
      env = { "AIKO_BASE_URL" => "https://env.example.com", "AIKO_MODEL" => "env-model" }
      config = load_config({ base_url: "https://cli.example.com" }, env: env, config_path: path)
      assert_equal "https://cli.example.com", config.base_url
      assert_equal "env-model", config.model
    end
  end

  def test_env_over_file
    with_config_file({ "base_url" => "https://file.example.com" }) do |path|
      env = { "AIKO_BASE_URL" => "https://env.example.com" }
      config = load_config({}, env: env, config_path: path)
      assert_equal "https://env.example.com", config.base_url
    end
  end

  def test_file_over_defaults
    with_config_file({ "base_url" => "https://file.example.com", "model" => "file-model", "max_iterations" => 30 }) do |path|
      config = load_config({}, config_path: path)
      assert_equal "https://file.example.com", config.base_url
      assert_equal "file-model", config.model
      assert_equal 30, config.max_iterations
    end
  end

  def test_unknown_file_keys_ignored
    with_config_file({ "api_key" => "leaked", "unknown" => 1 }) do |path|
      config = load_config({}, config_path: path)
      assert_equal "test-key", config.api_key
    end
  end

  def test_missing_api_key_raises
    error = assert_raises(Aiko::ConfigError) do
      Aiko::Config.load({}, config_path: NO_FILE, env: {})
    end
    assert_match(/API key/, error.message)
  end

  def test_empty_api_key_raises
    assert_raises(Aiko::ConfigError) do
      Aiko::Config.load({}, config_path: NO_FILE, env: { "AIKO_API_KEY" => "" })
    end
  end

  def test_invalid_base_url_raises
    assert_raises(Aiko::ConfigError) { load_config({ base_url: "ftp://example.com" }) }
  end

  def test_invalid_max_iterations_raises
    assert_raises(Aiko::ConfigError) { load_config({ max_iterations: 0 }) }
    assert_raises(Aiko::ConfigError) { load_config({ max_iterations: -1 }) }
    assert_raises(Aiko::ConfigError) { load_config({ max_iterations: "20" }) }
  end

  def test_invalid_json_config_file_raises
    Dir.mktmpdir do |dir|
      path = File.join(dir, "config.json")
      File.write(path, "{ not json")
      assert_raises(Aiko::ConfigError) { load_config({}, config_path: path) }
    end
  end

  def test_missing_config_file_is_ignored
    config = load_config({}, config_path: NO_FILE)
    assert_equal "https://api.deepseek.com", config.base_url
  end

  private

  def with_config_file(hash)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "config.json")
      File.write(path, JSON.generate(hash))
      yield path
    end
  end
end
