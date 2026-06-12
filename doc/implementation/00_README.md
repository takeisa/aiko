# 実装指示書: 初期バージョン (v0.1)

## 1. 本指示書について

[doc/spec/](../spec/01_overview.md) の仕様に基づき、初期バージョン（v0.1.0）を実装するための手順書である。
**仕様と本指示書が食い違う場合は仕様書を正とし、本指示書を修正する。**

## 2. 実装ステップ

依存関係の順（土台→外側）に実装する。各ステップは「テストが通る状態」で完了させてから次へ進む。

| ステップ | 内容 | 主な参照仕様 |
|---|---|---|
| [01_project_setup.md](01_project_setup.md) | プロジェクト骨格・Gemfile・gemspec・Rakefile・errors | [02_architecture.md](../spec/02_architecture.md) |
| [02_config.md](02_config.md) | `Aiko::Config` | [07_config.md](../spec/07_config.md) |
| [03_tools.md](03_tools.md) | `Tools::Base` / `Registry` / 6ツール | [05_tools.md](../spec/05_tools.md) |
| [04_llm_client.md](04_llm_client.md) | `LLM::Response` / `Client` / `OpenAICompatible` | [04_llm_client.md](../spec/04_llm_client.md) |
| [05_agent.md](05_agent.md) | `Conversation` / `SystemPrompt` / `Agent` | [03_agent_loop.md](../spec/03_agent_loop.md) |
| [06_cli.md](06_cli.md) | `UI` / `CLI` / `exe/aiko`・受け入れテスト | [06_cli.md](../spec/06_cli.md) |

ツール（03）をLLMクライアント（04）より先に実装するのは、ツールが外部依存なしで完結しテストしやすいため。

## 3. コーディング規約

- 全ファイル先頭に `# frozen_string_literal: true` を付ける。
- 1ファイル1クラス。ファイル名はクラス名のsnake_case。
- `require` は `lib/aiko.rb` に集約し、各ファイルでは相対requireを書かない（依存が必要な場合のみ `require_relative` を最小限使用）。
- メソッドは短く保ち、コメントは「コードから読み取れない意図・制約」のみ書く。
- 外部gemの追加は禁止（開発依存の minitest / rake を除く）。
- 文字列エンコーディングはUTF-8前提。ファイルI/Oは `File.read(path)` / `File.write(path)` を基本とする。

## 4. テスト実行・動作確認

- 各ステップ完了時に `rake test` が全件成功すること。
- 06完了後、[06_cli.md](06_cli.md) §5 の手動受け入れテストを実施する（要 `AIKO_API_KEY`）。

## 5. バージョン

- `Aiko::VERSION = "0.1.0"` から始める。
