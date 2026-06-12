# frozen_string_literal: true

require_relative "../test_helper"
require_relative "../fakes/fake_callbacks"
require "tmpdir"

class TestRegistry < Minitest::Test
  def setup
    @workdir = Dir.mktmpdir
    @registry = Aiko::Tools::Registry.new
    @write_tool = Aiko::Tools::WriteFile.new(workdir: @workdir)
    @registry.register(Aiko::Tools::ReadFile.new(workdir: @workdir))
    @registry.register(@write_tool)
  end

  def teardown
    FileUtils.remove_entry(@workdir)
  end

  def test_duplicate_registration_raises
    assert_raises(ArgumentError) do
      @registry.register(Aiko::Tools::ReadFile.new(workdir: @workdir))
    end
  end

  def test_schemas_format
    schemas = @registry.schemas
    assert_equal 2, schemas.size
    schema = schemas.first
    assert_equal "function", schema["type"]
    assert_equal "read_file", schema["function"]["name"]
    assert_kind_of String, schema["function"]["description"]
    assert_equal "object", schema["function"]["parameters"]["type"]
  end

  def test_dispatch_success
    File.write(File.join(@workdir, "a.txt"), "hi\n")
    result = @registry.dispatch("read_file", { "path" => "a.txt" }, callbacks: FakeCallbacks.new)
    assert_equal "1: hi\n", result
  end

  def test_dispatch_unknown_tool
    result = @registry.dispatch("nope", {}, callbacks: FakeCallbacks.new)
    assert_equal "Error: unknown tool 'nope'", result
  end

  def test_dispatch_approval_granted
    callbacks = FakeCallbacks.new(confirm: true)
    result = @registry.dispatch("write_file", { "path" => "a.txt", "content" => "x" }, callbacks: callbacks)
    assert_match(/\AWrote /, result)
    assert callbacks.events.any? { |e| e.first == :confirm }
  end

  def test_dispatch_approval_declined
    callbacks = FakeCallbacks.new(confirm: false)
    result = @registry.dispatch("write_file", { "path" => "a.txt", "content" => "x" }, callbacks: callbacks)
    assert_equal "User declined to run this tool.", result
    refute File.exist?(File.join(@workdir, "a.txt"))
  end

  def test_dispatch_catches_tool_error
    result = @registry.dispatch("read_file", { "path" => "../etc/passwd" }, callbacks: FakeCallbacks.new)
    assert_match(/\AError: path escapes/, result)
  end
end
