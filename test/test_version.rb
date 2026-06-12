# frozen_string_literal: true

require_relative "test_helper"

class TestVersion < Minitest::Test
  def test_version_defined
    refute_nil Aiko::VERSION
    assert_match(/\A\d+\.\d+\.\d+\z/, Aiko::VERSION)
  end
end
