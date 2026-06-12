# Step 05: エージェントコア

参照仕様: [03_agent_loop.md](../spec/03_agent_loop.md)

## 1. 作成するファイル

```
lib/aiko/conversation.rb
lib/aiko/system_prompt.rb
lib/aiko/agent.rb
test/fakes/fake_llm_client.rb
test/test_conversation.rb
test/test_system_prompt.rb
test/test_agent.rb
```

`lib/aiko.rb` にrequireを追記する。

## 2. 実装指示

### 2.1 `Conversation`

仕様 §2.2 のメソッドをそのまま実装。内部は `@messages = [Hash]` のみの薄いクラス。

- メッセージのキーは**文字列キー**で統一する（`raw_message` がAPIレスポンス由来のHashであるため。`add_user` 等で作るHashも文字列キーにする）。
- `messages` は防御的に `dup` を返す必要はない（パフォーマンスより簡潔さ優先、ただし破壊的変更しない規約とする）。

### 2.2 `SystemPrompt`

- `SystemPrompt.build(workdir:) → String`。
- 内容は仕様 §2.3 の4項目（役割・作業ディレクトリ・ツール方針・回答スタイル）。ヒアドキュメントで組み立てる。
- プロンプト本文は英語で書く（モデルの追従性が安定するため）。ただし「ユーザーへの回答はユーザーの言語に合わせること」という指示を含める。

### 2.3 `Agent`

仕様 §2.1・§3・§4 の通り。実装上の補足:

- `initialize(llm:, registry:, callbacks:, conversation:, max_iterations: 20)`。
- `run(user_input)` のループは仕様 §3 のステップ番号に対応するprivateメソッドに分割し、`run` 自体は10行程度に収める。
- tool_callの `parse_error` が設定されている場合（[04_llm_client.md](04_llm_client.md) §2.2）は、ツールをdispatchせず `"Error: invalid tool arguments JSON: <parse_error>"` をtool結果として履歴に追加する。
- 最大回数到達時の戻り値: `"(最大ループ回数に達したため処理を打ち切りました)"`。
- `Interrupt` はAgent内で捕捉しない（CLI層で処理。仕様 §4）。

### 2.4 `test/fakes/fake_llm_client.rb`

仕様 [08_testing.md](../spec/08_testing.md) §3.1 の通り。

- `FakeLLMClient.new(responses)` — `LLM::Response` の配列（台本）。
- `chat` が呼ばれるたびに台本を順に返し、受け取った `messages` / `tools` を記録する（`calls` 配列）。
- 台本が尽きたら例外を投げる（テストの書き間違い検出）。
- テストヘルパーとして `text_response(content)` / `tool_call_response(name, args, id: "call_1")` のようなResponse生成メソッドを `test_helper.rb` に用意してよい。

## 3. テスト観点

### test_conversation.rb

- 初期状態でsystemメッセージのみ / add系3種の形式 / `clear` 後にsystemのみ残る

### test_system_prompt.rb

- workdirの絶対パスが本文に含まれる / 空でない文字列が返る

### test_agent.rb

`FakeLLMClient` + `FakeCallbacks` + 実物の `Registry`（一時ディレクトリ上のツール）で検証する。

- tool_callsなし応答 → 1回で終了し、contentが戻り値になる
- tool_call 1回 → tool結果が履歴に `role: "tool"` で積まれ、2回目の応答で終了する。`llm.calls[1]` のmessagesにtool結果が含まれること
- 複数tool_callsを含む応答 → 全部実行され、それぞれの `tool_call_id` が対応する
- 未知ツール名 → エラー文字列がtool結果に入りループ継続
- 承認拒否（confirm: false） → 拒否メッセージがtool結果に入りループ継続、ファイル未変更
- max_iterations 到達 → 打ち切りメッセージが返る（台本: tool_call応答のみをmax回分用意）
- callbacks: on_tool_start / on_tool_result / on_assistant_text が期待順で呼ばれている

## 4. 完了条件

- [ ] `rake test` 全件成功
- [ ] `test_agent.rb` が実APIなしで「ツール実行を伴う2往復の会話」を検証できている
