# frozen_string_literal: true

require_relative "../test_helper"
require "tmpdir"

class TestReadFile < Minitest::Test
  def setup
    @workdir = Dir.mktmpdir
    @tool = Aiko::Tools::ReadFile.new(workdir: @workdir)
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def test_reads_with_line_numbers
    File.write(File.join(@workdir, "a.txt"), "foo\nbar\n")
    assert_equal "1: foo\n2: bar\n", @tool.call({ "path" => "a.txt" })
  end

  def test_missing_file
    assert_match(/\AError: no such file/, @tool.call({ "path" => "nope.txt" }))
  end

  def test_directory
    Dir.mkdir(File.join(@workdir, "sub"))
    assert_match(/\AError: is a directory/, @tool.call({ "path" => "sub" }))
  end

  def test_binary_file
    File.binwrite(File.join(@workdir, "bin.dat"), "abc\x00def")
    assert_match(/\AError: binary file/, @tool.call({ "path" => "bin.dat" }))
  end

  def test_path_traversal_rejected
    assert_raises(Aiko::Tools::ToolError) { @tool.call({ "path" => "../outside.txt" }) }
  end

  def test_long_output_truncated
    File.write(File.join(@workdir, "big.txt"), "x" * 60_000)
    result = @tool.call({ "path" => "big.txt" })
    assert_includes result, "[出力が長いため切り詰めました]"
    assert_operator result.length, :<, 60_000
  end
end
