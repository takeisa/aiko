# frozen_string_literal: true

require_relative "lib/aiko/version"

Gem::Specification.new do |spec|
  spec.name          = "aiko"
  spec.version       = Aiko::VERSION
  spec.authors       = ["satoshi"]
  spec.summary       = "AI coding agent CLI"
  spec.description   = "A CLI coding agent powered by OpenAI-compatible LLM APIs."
  spec.license       = "MIT"
  spec.homepage      = "https://github.com/satoshi/aiko"
  spec.required_ruby_version = ">= 3.2"

  spec.files         = Dir["lib/**/*.rb"] + Dir["exe/*"] + ["README.md"]
  spec.bindir        = "exe"
  spec.executables   = ["aiko"]
  spec.require_paths = ["lib"]
end
