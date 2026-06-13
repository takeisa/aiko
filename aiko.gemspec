# frozen_string_literal: true

require_relative "lib/aiko/version"

Gem::Specification.new do |spec|
  spec.name          = "aiko"
  spec.version       = Aiko::VERSION
  spec.authors       = ["Satoshi Takei"]
  spec.email         = ["s.takei.dev@gmail.com"]
  spec.summary       = "AI coding agent CLI"
  spec.description   = "A CLI coding agent powered by OpenAI-compatible LLM APIs."
  spec.license       = "MIT"
  spec.homepage      = "https://github.com/takeisa/aiko"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata = {
    "source_code_uri"       => spec.homepage,
    "bug_tracker_uri"       => "#{spec.homepage}/issues",
    "rubygems_mfa_required" => "true",
  }

  spec.files         = Dir["lib/**/*.rb"] + Dir["exe/*"] + ["README.md", "README.ja.md", "LICENSE.txt"]
  spec.bindir        = "exe"
  spec.executables   = ["aiko"]
  spec.require_paths = ["lib"]
end
