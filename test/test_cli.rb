# frozen_string_literal: true

require_relative "test_helper"

class TestCLI < Minitest::Test
  def test_short_options
    options, prompt = Aiko::CLI.parse(["-y", "-w", "/tmp", "-m", "my-model", "do it"])
    assert options[:yes]
    assert_equal "/tmp", options[:workdir]
    assert_equal "my-model", options[:model]
    assert_equal "do it", prompt
  end

  def test_long_options
    options, = Aiko::CLI.parse(
      ["--workdir", "/tmp", "--model", "m", "--base-url", "https://x.example.com", "--max-iterations", "5"]
    )
    assert_equal "/tmp", options[:workdir]
    assert_equal "m", options[:model]
    assert_equal "https://x.example.com", options[:base_url]
    assert_equal 5, options[:max_iterations]
  end

  def test_no_prompt_is_nil
    _, prompt = Aiko::CLI.parse([])
    assert_nil prompt
  end

  def test_multiple_positional_args_joined
    _, prompt = Aiko::CLI.parse(%w[hello world])
    assert_equal "hello world", prompt
  end

  def test_version_and_help_flags
    options, = Aiko::CLI.parse(["-v"])
    assert options[:version]
    options, = Aiko::CLI.parse(["-h"])
    assert options[:help]
  end

  def test_invalid_option_raises
    assert_raises(OptionParser::InvalidOption) { Aiko::CLI.parse(["--bogus"]) }
  end

  def test_start_returns_2_on_invalid_option
    assert_output(nil, /Error:/) do
      assert_equal 2, Aiko::CLI.start(["--bogus"])
    end
  end

  def test_start_returns_2_on_config_error
    original = ENV.delete("AIKO_API_KEY")
    assert_output(nil, /Error:/) do
      assert_equal 2, Aiko::CLI.start(["prompt"])
    end
  ensure
    ENV["AIKO_API_KEY"] = original if original
  end

  def test_version_exits_zero
    assert_output(/aiko #{Regexp.escape(Aiko::VERSION)}/) do
      assert_equal 0, Aiko::CLI.start(["-v"])
    end
  end
end
