# frozen_string_literal: true

require_relative "../test_helper"
require "tmpdir"

class TestListFiles < Minitest::Test
  def setup
    @workdir = Dir.mktmpdir
    @tool = Aiko::Tools::ListFiles.new(workdir: @workdir)
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def test_flat_listing_with_dir_suffix
    File.write(File.join(@workdir, "a.txt"), "")
    Dir.mkdir(File.join(@workdir, "sub"))
    assert_equal "a.txt\nsub/", @tool.call({})
  end

  def test_recursive_listing
    FileUtils.mkdir_p(File.join(@workdir, "sub/deep"))
    File.write(File.join(@workdir, "sub/deep/b.txt"), "")
    File.write(File.join(@workdir, "a.txt"), "")
    result = @tool.call({ "recursive" => true })
    assert_equal "a.txt\nsub/\nsub/deep/\nsub/deep/b.txt", result
  end

  def test_recursive_skips_excluded_and_hidden
    FileUtils.mkdir_p(File.join(@workdir, ".git"))
    File.write(File.join(@workdir, ".git/config"), "")
    FileUtils.mkdir_p(File.join(@workdir, "node_modules/pkg"))
    File.write(File.join(@workdir, ".hidden"), "")
    File.write(File.join(@workdir, "a.txt"), "")
    assert_equal "a.txt", @tool.call({ "recursive" => true })
  end

  def test_subdirectory_path
    FileUtils.mkdir_p(File.join(@workdir, "sub"))
    File.write(File.join(@workdir, "sub/c.txt"), "")
    assert_equal "c.txt", @tool.call({ "path" => "sub" })
  end

  def test_missing_directory
    assert_match(/\AError: no such directory/, @tool.call({ "path" => "nope" }))
  end

  def test_path_traversal_rejected
    assert_raises(Aiko::Tools::ToolError) { @tool.call({ "path" => ".." }) }
  end
end
