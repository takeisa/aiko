# frozen_string_literal: true

require_relative "../test_helper"
require "tmpdir"

class TestEditFile < Minitest::Test
  def setup
    @workdir = Dir.mktmpdir
    @tool = Aiko::Tools::EditFile.new(workdir: @workdir)
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def write(content)
    File.write(File.join(@workdir, "a.txt"), content)
  end

  def read
    File.read(File.join(@workdir, "a.txt"))
  end

  def test_unique_replacement
    write("foo\nbar\nbaz\n")
    result = @tool.call({ "path" => "a.txt", "old_string" => "bar", "new_string" => "BAR" })
    assert_equal "Edited a.txt", result
    assert_equal "foo\nBAR\nbaz\n", read
  end

  def test_not_found
    write("foo\n")
    result = @tool.call({ "path" => "a.txt", "old_string" => "missing", "new_string" => "x" })
    assert_equal "Error: old_string not found", result
    assert_equal "foo\n", read
  end

  def test_not_unique
    write("foo foo\n")
    result = @tool.call({ "path" => "a.txt", "old_string" => "foo", "new_string" => "x" })
    assert_equal "Error: old_string is not unique (2 matches)", result
    assert_equal "foo foo\n", read
  end

  def test_regexp_metachars_treated_literally
    write("a.*b\naxxb\n")
    result = @tool.call({ "path" => "a.txt", "old_string" => "a.*b", "new_string" => "X" })
    assert_equal "Edited a.txt", result
    assert_equal "X\naxxb\n", read
  end

  def test_missing_file
    result = @tool.call({ "path" => "nope.txt", "old_string" => "a", "new_string" => "b" })
    assert_match(/\AError: no such file/, result)
  end

  def test_requires_approval
    assert @tool.requires_approval?({})
  end

  def test_path_traversal_rejected
    assert_raises(Aiko::Tools::ToolError) do
      @tool.call({ "path" => "../a.txt", "old_string" => "a", "new_string" => "b" })
    end
  end
end
