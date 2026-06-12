# frozen_string_literal: true

require_relative "../test_helper"
require "tmpdir"

class TestWriteFile < Minitest::Test
  def setup
    @workdir = Dir.mktmpdir
    @tool = Aiko::Tools::WriteFile.new(workdir: @workdir)
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def test_creates_file_with_parent_dirs
    result = @tool.call({ "path" => "sub/dir/a.txt", "content" => "hello" })
    assert_equal "Wrote 5 bytes to sub/dir/a.txt", result
    assert_equal "hello", File.read(File.join(@workdir, "sub/dir/a.txt"))
  end

  def test_overwrites_existing_file
    File.write(File.join(@workdir, "a.txt"), "old")
    @tool.call({ "path" => "a.txt", "content" => "new" })
    assert_equal "new", File.read(File.join(@workdir, "a.txt"))
  end

  def test_requires_approval
    assert @tool.requires_approval?({ "path" => "a.txt", "content" => "x" })
  end

  def test_approval_message_distinguishes_new_and_overwrite
    args = { "path" => "a.txt", "content" => "x" }
    assert_includes @tool.approval_message(args), "新規作成"
    File.write(File.join(@workdir, "a.txt"), "old")
    assert_includes @tool.approval_message(args), "上書き"
  end

  def test_path_traversal_rejected
    assert_raises(Aiko::Tools::ToolError) do
      @tool.call({ "path" => "../evil.txt", "content" => "x" })
    end
  end
end
