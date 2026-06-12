# 02. アーキテクチャ

## 1. 設計方針

1. **レイヤー分離**: CLI（入出力）・エージェント（制御）・LLMクライアント（通信）・ツール（実行）を独立したモジュールに分け、依存方向を一方向に保つ。
2. **標準ライブラリ中心**: HTTP通信は `net/http`、JSONは `json`、引数解析は `optparse` を使用。AI関連の外部gemは使わない。
3. **拡張ポイントの明示**: 初期バージョンで実装しない機能（AGENTS.md / MCP / ACP）の差し込み位置を最初から確保する。
4. **テスタビリティ**: LLMクライアントとユーザー承認処理は注入可能にし、テスト時にモックへ差し替えられるようにする。

## 2. 全体構成図

```
                  ┌──────────────────────┐
 ユーザー ◄──────►│  CLI (cli.rb)        │  入出力・REPL/ワンショット分岐
                  │   └ UI (ui.rb)       │  表示・承認プロンプト
                  └─────────┬────────────┘
                            │ 依存
                  ┌─────────▼────────────┐
                  │  Agent (agent.rb)    │  エージェントループ制御
                  │   ├ Conversation     │  会話履歴管理
                  │   └ SystemPrompt     │  システムプロンプト組み立て
                  └───┬──────────────┬───┘
                      │              │
        ┌─────────────▼──┐      ┌────▼──────────────┐
        │ LLM::Client    │      │ Tools::Registry   │
        │  └ OpenAI互換  │      │  ├ ReadFile       │
        │    (net/http)  │      │  ├ WriteFile      │
        └───────┬────────┘      │  ├ EditFile       │
                │               │  ├ ListFiles      │
                ▼               │  ├ RunCommand     │
          LLM API               │  └ Search         │
   (DeepSeek / OpenRouter)      └───────────────────┘

   Config (config.rb) … 全レイヤーから参照される設定（環境変数・設定ファイル）
```

依存方向は常に「CLI → Agent → (LLM, Tools)」。逆方向の依存は持たない。
AgentはCLIを知らず、結果やイベントを呼び出し元に返すだけとする（将来ACPサーバー等の別フロントエンドから再利用するため）。

## 3. ディレクトリ構成

```
coding_agent/                 # リポジトリルート（ディレクトリ名は任意。gem名は aiko）
├── Gemfile
├── Rakefile                  # rake test / run / install（§8参照）
├── aiko.gemspec              # gem定義（§8参照）
├── README.md
├── doc/
│   ├── spec/                 # 仕様書（本ドキュメント群）
│   └── implementation/       # 実装指示書（次フェーズで作成）
├── exe/
│   └── aiko                  # 実行ファイル（エントリポイント）
├── lib/
│   ├── aiko.rb               # require集約・エントリ
│   └── aiko/
│       ├── version.rb
│       ├── cli.rb            # 引数解析・REPL/ワンショット分岐
│       ├── ui.rb             # コンソール表示・ユーザー承認
│       ├── config.rb         # 設定（環境変数・設定ファイル）
│       ├── agent.rb          # エージェントループ本体
│       ├── conversation.rb   # 会話履歴(messages)の管理
│       ├── system_prompt.rb  # システムプロンプト組み立て
│       ├── errors.rb         # 例外クラス定義
│       ├── llm/
│       │   ├── client.rb             # プロバイダ共通インターフェース(抽象)
│       │   ├── response.rb           # 正規化されたレスポンス表現
│       │   └── openai_compatible.rb  # OpenAI互換実装
│       └── tools/
│           ├── base.rb       # ツール基底クラス
│           ├── registry.rb   # ツール登録・スキーマ生成・ディスパッチ
│           ├── read_file.rb
│           ├── write_file.rb
│           ├── edit_file.rb
│           ├── list_files.rb
│           ├── run_command.rb
│           └── search.rb
└── test/
    ├── test_helper.rb
    ├── fakes/                # FakeLLMClient等のテスト用実装
    ├── llm/
    ├── tools/
    └── ...                   # lib構成に対応させる（08_testing.md参照）
```

## 4. モジュール（名前空間）構成

トップレベル名前空間は `Aiko` とする。

| クラス/モジュール | 責務 | 詳細仕様 |
|---|---|---|
| `Aiko::CLI` | 引数解析、REPL/ワンショットの分岐、Agentの起動 | [06_cli.md](06_cli.md) |
| `Aiko::UI` | コンソール出力の整形、ユーザーへの承認確認 | [06_cli.md](06_cli.md) |
| `Aiko::Config` | 環境変数・設定ファイルの読み込みと検証 | [07_config.md](07_config.md) |
| `Aiko::Agent` | エージェントループの制御 | [03_agent_loop.md](03_agent_loop.md) |
| `Aiko::Conversation` | messages配列の保持・追加・参照 | [03_agent_loop.md](03_agent_loop.md) |
| `Aiko::SystemPrompt` | システムプロンプト文字列の組み立て | [03_agent_loop.md](03_agent_loop.md) |
| `Aiko::LLM::Client` | LLMプロバイダの共通インターフェース | [04_llm_client.md](04_llm_client.md) |
| `Aiko::LLM::OpenAICompatible` | OpenAI互換APIの実装 | [04_llm_client.md](04_llm_client.md) |
| `Aiko::LLM::Response` | プロバイダ非依存のレスポンス表現 | [04_llm_client.md](04_llm_client.md) |
| `Aiko::Tools::Base` | ツールの共通インターフェース | [05_tools.md](05_tools.md) |
| `Aiko::Tools::Registry` | ツールの登録・検索・実行ディスパッチ | [05_tools.md](05_tools.md) |
| `Aiko::Tools::*` | 各ツール実装（6種） | [05_tools.md](05_tools.md) |
| `Aiko::Error` ほか | 例外クラス群 | 本書 §6 |

## 5. 拡張ポイント

初期バージョンでは実装しないが、以下の差し込み位置を設計として確保する。
詳細は [09_roadmap.md](09_roadmap.md) を参照。

| 将来機能 | 差し込み位置 | 設計上の備え |
|---|---|---|
| AGENTS.md対応 | `SystemPrompt` | システムプロンプト組み立てを独立クラスにし、「追加コンテキスト」を合成するメソッドを設ける。 |
| MCPサーバー対応 | `Tools::Registry` | ツールは `Base` のインターフェース（`name`/`description`/`input_schema`/`call`）さえ満たせば登録可能。MCP由来のツールも同じ形でRegistryに動的登録する。 |
| ACP対応 | `Agent` の呼び出し元 | AgentはUIに直接依存せず、コールバック（イベント通知・承認問い合わせ）経由で外部とやり取りする。CLIの代わりにACPサーバーを被せられる。 |
| 別形式LLM API（Anthropic等） | `LLM::Client` | `chat(messages:, tools:)` の共通インターフェースと正規化済み `Response` を介すため、実装クラスの追加のみで対応可能。 |
| Windowsネイティブ対応 | `Tools::RunCommand` / `Search` | OS依存処理（シェル・grep相当）をツール実装内に局所化する。 |

## 6. 例外設計

`lib/aiko/errors.rb` に以下を定義する。

```
Aiko::Error < StandardError          # 基底
├── Aiko::ConfigError                # 設定不備（APIキー未設定等）
├── Aiko::LLM::APIError              # API呼び出し失敗（HTTPエラー・不正レスポンス）
└── Aiko::Tools::ToolError           # ツール実行時の業務エラー
```

- `ToolError` はエージェントループ内で捕捉し、エラーメッセージをツール実行結果としてLLMへ返す（ループは継続）。
- `APIError` / `ConfigError` はCLI層まで伝播させ、メッセージを表示して終了する（[06_cli.md](06_cli.md) 参照）。

## 7. 依存ライブラリ方針

| 用途 | 採用 | 備考 |
|---|---|---|
| HTTP通信 | `net/http`（標準） | タイムアウト設定必須 |
| JSON | `json`（標準） | |
| 引数解析 | `optparse`（標準） | |
| REPL入力 | `readline`（標準添付。Ruby 3.3以降は `reline`） | 行編集・履歴のため |
| テスト | `minitest`（gem。Gemfileに記載） | [08_testing.md](08_testing.md) |
| タスクランナー | `rake`（gem。Gemfileに記載） | §8 |

実行時依存gemはゼロとする（gemspecに `add_dependency` を書かない）。開発依存（`minitest`・`rake`）はGemfileに記載し、Gemfileは `gemspec` メソッドでgemspecを参照する構成とする。

## 8. パッケージング（gemspec / Rakefile）

本プロジェクトは **gemとしてパッケージ化**し、`claude` や `gemini` のようにコマンド一発で起動できるようにする。

### 8.1 aiko.gemspec

| 項目 | 値 |
|---|---|
| `name` | `aiko` |
| `executables` | `["aiko"]`（`exe/aiko` を指す。`bindir = "exe"`） |
| `files` | `lib/**/*.rb` と `exe/*`（doc/・test/は含めない） |
| `required_ruby_version` | `>= 3.2` |
| 実行時依存 | なし |

RubyGemsへの公開（`gem push`）は当面行わず、ローカルインストールでの利用とする（gem名 `aiko` はRubyGems上で空きであることを確認済み。将来公開する場合も名前変更は不要）。

### 8.2 Rakefile タスク

| タスク | 内容 |
|---|---|
| `rake test` | Minitest実行（`Rake::TestTask`）。**デフォルトタスク** |
| `rake run` | 開発中の動作確認用。`ruby -Ilib exe/aiko` を起動する。引数は `rake run -- -y "プロンプト"` 形式、または `rake "run[プロンプト]"` で渡せるようにする |
| `rake install` | `bundler/gem_tasks` 由来。gemをビルドしてローカルインストールし、`aiko` コマンドをPATHに登録する |
| `rake build` / `rake release` | `bundler/gem_tasks` 由来（releaseは公開時まで使用しない） |

### 8.3 起動方法まとめ

| フェーズ | 起動方法 |
|---|---|
| 開発中 | `rake run` または `bundle exec exe/aiko` |
| インストール後 | `aiko`（`rake install` 後、どのディレクトリからでも起動可能） |
