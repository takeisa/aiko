# 08. テスト方針

## 1. 概要

- テストフレームワーク: **Minitest**（`Minitest::Test` のassertスタイル）
- 実行: `rake test`（Rakefileに `Rake::TestTask` を定義）
- 実APIは呼ばない。LLMクライアントはFakeに差し替え、HTTP層はスタブする。
- CIは初期バージョンでは設定しない（ローカル実行のみ）。

## 2. ディレクトリ構成

`test/` は `lib/aiko/` の構成に対応させる。

```
test/
├── test_helper.rb            # minitest/autorun、共通ヘルパー
├── fakes/
│   └── fake_llm_client.rb    # 台本ベースのLLM::Client実装
│   └── fake_callbacks.rb     # 承認応答を固定できるコールバック実装
├── test_config.rb
├── test_conversation.rb
├── test_agent.rb
├── test_system_prompt.rb
├── llm/
│   ├── test_response.rb
│   └── test_openai_compatible.rb
└── tools/
    ├── test_registry.rb
    ├── test_read_file.rb
    ├── test_write_file.rb
    ├── test_edit_file.rb
    ├── test_list_files.rb
    ├── test_run_command.rb
    └── test_search.rb
```

## 3. テスト用Fake/スタブ

### 3.1 `FakeLLMClient`

`LLM::Client` と同じ `chat(messages:, tools:)` を持ち、コンストラクタで渡した `Response` の配列（台本）を順に返す。これによりエージェントループを実APIなしで検証できる。

```ruby
fake = FakeLLMClient.new([
  response_with_tool_call("write_file", {path: "a.rb", content: "puts 1"}),
  response_with_text("作成しました")
])
```

### 3.2 `FakeCallbacks`

[03_agent_loop.md](03_agent_loop.md) §5 のコールバックインターフェースを実装し、`confirm?` の戻り値を固定でき、通知されたイベントを記録する。承認フローのテストに使う。

### 3.3 HTTP層のスタブ

`OpenAICompatible` のテストでは、`Net::HTTP` への依存を直接スタブする代わりに、リクエスト送信部分を1メソッド（例: `post_json(body) → [status, body]`）に分離し、テストではそのメソッドをオーバーライドしたサブクラスを使う。外部のWebモックgemは導入しない。

## 4. テスト対象と観点

| 対象 | 主な観点 |
|---|---|
| `Config` | 優先順位（CLI > 環境変数 > ファイル > デフォルト）、必須項目欠落時の `ConfigError`、不正JSON |
| `Conversation` | system/user/assistant/toolメッセージの積み方、`clear` でsystemのみ残ること |
| `Agent` | tool_callsなし応答で即終了、ツール実行→結果がtoolメッセージとして履歴に入る、複数ループ、最大回数到達、承認拒否時の継続、未知ツール名 |
| `LLM::OpenAICompatible` | リクエストボディの形（model/messages/tools）、正常レスポンスの `Response` 変換、tool_callsのargumentsパース、HTTPエラー時の `APIError`、429/5xxリトライ |
| `LLM::Response` | content/tool_calls/raw_messageの取り出し |
| `Tools::Registry` | 登録・重複登録エラー、`schemas` の形式、dispatch（正常・未知ツール・承認拒否・ToolError捕捉） |
| 各ツール | 正常系、パストラバーサル拒否、存在しないファイル、`edit_file` の一意性（0件/複数件エラー）、`run_command` のexit code・タイムアウト、`search` のマッチ形式・不正正規表現、出力切り詰め |

ファイル操作系ツールのテストは `Dir.mktmpdir` で作った一時ディレクトリを作業ディレクトリとして行い、テスト後に削除する。

## 5. 手動受け入れテスト

自動テストとは別に、実APIを使った手動確認シナリオを定義する（実装指示書に手順を記載）。

1. `aiko "fizzbuzz.rb を作成し、実行して動作確認してください"` を実行
2. write_file / run_command の承認確認が表示されること
3. ファイルが生成され、実行結果を踏まえた最終回答が表示されること
4. REPLで追加指示（「3の倍数のときだけ出力を変えて」等）が文脈を保って処理されること
