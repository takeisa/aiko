# 01. 概要

> このプロジェクトは、AIコーディングエージェントを利用して設計・実装しています。本ドキュメント群はその設計仕様の記録です（開発時点のスナップショットであり、現在の実装と一部異なる場合があります）。

## 1. 本ドキュメントについて

本書は、Ruby製CLIコーディングエージェント（以下「本エージェント」）の仕様書群の概要編である。
仕様書は `doc/spec/` 配下に分割して管理し、実装指示書は別途 `doc/implementation/` 配下に作成する。

| ドキュメント | 内容 |
|---|---|
| [01_overview.md](01_overview.md) | 概要・目的・スコープ・用語集（本書） |
| [02_architecture.md](02_architecture.md) | 全体アーキテクチャ・モジュール構成 |
| [03_agent_loop.md](03_agent_loop.md) | エージェントループ仕様 |
| [04_llm_client.md](04_llm_client.md) | LLMクライアント仕様 |
| [05_tools.md](05_tools.md) | ツール仕様 |
| [06_cli.md](06_cli.md) | CLI仕様 |
| [07_config.md](07_config.md) | 設定仕様 |
| [08_testing.md](08_testing.md) | テスト方針 |
| [09_roadmap.md](09_roadmap.md) | 将来拡張計画 |

## 2. 目的

Codex CLI / Claude Code / Gemini CLI のような「コーディングエージェント」をRubyで自作する。
製品名・コマンド名・gem名は **aiko**（AI + coding）とする。

- LLMにツール（ファイル操作・コマンド実行・検索）を与え、自律的にコードを書かせる仕組みを自前で実装し、動作原理を理解できるようにする。
- LangChain等のAI関連外部ライブラリは使用せず、Ruby標準ライブラリ中心の読みやすい実装とする。
- モジュール化を徹底し、将来の機能拡張（AGENTS.md対応・MCP・ACP等）に耐える構成とする。

## 3. 初期バージョンのスコープ

### やること

- CLIプログラムとして動作する（ワンショット実行・対話REPLの両対応）。
- OpenAI Chat Completions互換APIを自前のHTTPクライアントで呼び出す（開発中はDeepSeek API本家、またはOpenRouter経由を使用）。
- LLMのtool calling（function calling）に対応し、以下のツールを提供する:
  - `read_file` / `write_file` / `edit_file` / `list_files` / `run_command` / `search`
- ツール呼び出し→実行→結果返却を繰り返す「エージェントループ」を実装する。
- 破壊的操作（ファイル書き込み・コマンド実行）の前にユーザー承認を求める。
- Gemfile（Bundler）でプロジェクトを管理し、gemとしてパッケージ化する（gemspec）。`rake install` でインストールすると `claude` や `gemini` のように `aiko` コマンドで起動できる。開発中の動作確認は `rake run` で行う（[02_architecture.md](02_architecture.md) §8）。
- Minitestによるテストコードを作成する（実行は `rake test`）。
- 「簡単なプログラムを作成して」と指示すると、ファイルを生成し動作確認まで行えることをゴールとする。

### やらないこと（初期バージョン）

以下は実装しないが、[02_architecture.md](02_architecture.md) で示す拡張ポイントを設計に織り込む。

- AGENTS.md等のプロジェクト指示ファイルの読み込み（[agents.md](https://agents.md/) 標準に準拠予定）
- MCP（Model Context Protocol）サーバーへの接続
- ACP（Agent Client Protocol）によるエディタ統合
- ストリーミング表示、コンテキスト圧縮、サブエージェント、複数プロバイダの同時サポート
- 凝ったTUI（色付けは最小限の装飾に留める）

## 4. 対象プラットフォーム

- **初期バージョン**: Linux（WSL2を含む）
- **将来対応**: Windows 11 ネイティブ
  - これを見据え、パス操作は `File.join` 等のRuby標準APIで行い、シェル呼び出しはツール実装内に局所化する（[05_tools.md](05_tools.md) 参照）。

## 5. 動作環境

- Ruby 3.2 以上（開発環境は Ruby 4.0.3）
- Bundler
- インターネット接続（LLM API呼び出しのため）
- 環境変数によるAPIキー設定（[07_config.md](07_config.md) 参照）

## 6. 用語集

| 用語 | 意味 |
|---|---|
| エージェントループ | LLM応答に含まれるツール呼び出しを実行し、結果をLLMに返すことを、最終回答が得られるまで繰り返す処理。 |
| ツール (Tool) | LLMが呼び出せる機能。名前・説明・入力JSONスキーマ・実行処理を持つ。 |
| tool calling | LLMが「このツールをこの引数で呼べ」と構造化された形式で指示するLLM APIの機能。function callingとも呼ぶ。 |
| ワンショットモード | コマンドライン引数で渡されたプロンプトを1回処理して終了する実行形態。 |
| REPLモード | 対話的にプロンプトを入力し続けられる実行形態。 |
| OpenAI互換API | OpenAI Chat Completions API と同じリクエスト/レスポンス形式を持つAPI。DeepSeek・OpenRouter等が提供。 |
| AGENTS.md | エージェントへのプロジェクト固有指示を記述する標準ファイル形式。 |
| MCP | Model Context Protocol。外部ツール/リソースをエージェントに提供する標準プロトコル。 |
| ACP | Agent Client Protocol。エディタ等のクライアントとエージェントを接続する標準プロトコル。 |
