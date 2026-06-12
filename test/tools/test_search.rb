# frozen_string_literal: true

require_relative "../test_helper"
require "tmpdir"

class TestSearch < Minitest::Test
  def setup
    @workdir = Dir.mktmpdir
    @tool = Aiko::Tools::Search.new(workdir: @workdir)
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def test_match_format
    File.write(File.join(@workdir, "a.rb"), "def foo\nend\n")
    assert_equal "a.rb:1: def foo", @tool.call({ "pattern" => "def \\w+" })
  end

  def test_glob_filter
    File.write(File.join(@workdir, "a.rb"), "target\n")
    File.write(File.join(@workdir, "b.txt"), "target\n")
    assert_equal "a.rb:1: target", @tool.call({ "pattern" => "target", "glob" => "*.rb" })
  end

  def test_searches_subdirectories
    FileUtils.mkdir_p(File.join(@workdir, "sub"))
    File.write(File.join(@workdir, "sub/c.rb"), "needle\n")
    assert_equal "sub/c.rb:1: needle", @tool.call({ "pattern" => "needle" })
  end

  def test_skips_excluded_dirs_and_binary
    FileUtils.mkdir_p(File.join(@workdir, ".git"))
    File.write(File.join(@workdir, ".git/config"), "needle\n")
    File.binwrite(File.join(@workdir, "bin.dat"), "needle\x00")
    assert_equal "(no matches)", @tool.call({ "pattern" => "needle" })
  end

  def test_invalid_regexp
    assert_match(/\AError: invalid regexp/, @tool.call({ "pattern" => "(" }))
  end

  def test_no_matches
    File.write(File.join(@workdir, "a.txt"), "foo\n")
    assert_equal "(no matches)", @tool.call({ "pattern" => "zzz" })
  end

  def test_match_limit
    File.write(File.join(@workdir, "many.txt"), "hit\n" * 300)
    result = @tool.call({ "pattern" => "hit" })
    assert_includes result, "省略しました"
    assert_operator result.lines.size, :<=, 201
  end

  def test_path_traversal_rejected
    assert_raises(Aiko::Tools::ToolError) { @tool.call({ "pattern" => "x", "path" => ".." }) }
  end
end
