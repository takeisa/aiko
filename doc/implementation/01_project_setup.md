# Step 01: プロジェクト骨格

参照仕様: [02_architecture.md](../spec/02_architecture.md) §3, §6, §7, §8

## 1. 作成するファイル

```
Gemfile
aiko.gemspec
Rakefile
README.md
.gitignore
exe/aiko                      # この時点では仮実装（後述）
lib/aiko.rb
lib/aiko/version.rb
lib/aiko/errors.rb
test/test_helper.rb
test/test_version.rb          # 動作確認用の最小テスト
```

## 2. 各ファイルの内容

### aiko.gemspec

```ruby
# frozen_string_literal: true

require_relative "lib/aiko/version"

Gem::Specification.new do |spec|
  spec.name          = "aiko"
  spec.version       = Aiko::VERSION
  spec.authors       = ["<作者名>"]
  spec.summary       = "AI coding agent CLI"
  spec.description   = "A CLI coding agent powered by OpenAI-compatible LLM APIs."
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.files         = Dir["lib/**/*.rb"] + Dir["exe/*"] + ["README.md"]
  spec.bindir        = "exe"
  spec.executables   = ["aiko"]
  spec.require_paths = ["lib"]
end
```

実行時依存（`add_dependency`）は書かない。

### Gemfile

```ruby
# frozen_string_literal: true

source "https://rubygems.org"

gemspec

group :development do
  gem "minitest"
  gem "rake"
end
```

### Rakefile

```ruby
# frozen_string_literal: true

require "bundler/gem_tasks"   # build / install / release
require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "test" << "lib"
  t.test_files = FileList["test/**/test_*.rb"]
end

desc "Run aiko in development (rake run -- [args...])"
task :run do
  args = ARGV.drop_while { |a| a != "--" }.drop(1)
  exec RbConfig.ruby, "-Ilib", "exe/aiko", *args
end

task default: :test
```

### lib/aiko/version.rb

```ruby
# frozen_string_literal: true

module Aiko
  VERSION = "0.1.0"
end
```

### lib/aiko/errors.rb

仕様 [02_architecture.md](../spec/02_architecture.md) §6 の通り:

```ruby
# frozen_string_literal: true

module Aiko
  class Error < StandardError; end
  class ConfigError < Error; end

  module LLM
    class APIError < Error; end
  end

  module Tools
    class ToolError < Error; end
  end
end
```

### lib/aiko.rb

require集約ファイル。このステップでは version / errors のみrequireし、以降のステップで実装が増えるたびに追記する。

```ruby
# frozen_string_literal: true

require_relative "aiko/version"
require_relative "aiko/errors"
# 以降のステップで追記:
# require_relative "aiko/config"
# require_relative "aiko/tools/base" ...
```

### exe/aiko（仮実装）

Step 06 で本実装する。それまではバージョンを出力するだけのスタブとする:

```ruby
#!/usr/bin/env ruby
# frozen_string_literal: true

require "aiko"
puts "aiko #{Aiko::VERSION}"
```

実行権限を付けること（`chmod +x exe/aiko`）。

### test/test_helper.rb

```ruby
# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "aiko"
require "minitest/autorun"
```

### test/test_version.rb

`Aiko::VERSION` が定義されていることを確認するだけの最小テスト。

### .gitignore

```
*.gem
/pkg/
/Gemfile.lock      # gemとして配布するためlockはコミットしない方針（プロジェクト判断で変更可）
```

## 3. 完了条件

- [ ] `bundle install` が成功する
- [ ] `rake test` が成功する（test_version 1件）
- [ ] `rake run` で `aiko 0.1.0` が表示される
- [ ] `gem build aiko.gemspec` が警告なく成功する
