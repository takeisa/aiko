# Step 04: LLMクライアント

参照仕様: [04_llm_client.md](../spec/04_llm_client.md)

## 1. 作成するファイル

```
lib/aiko/llm/client.rb
lib/aiko/llm/response.rb
lib/aiko/llm/openai_compatible.rb
test/llm/test_response.rb
test/llm/test_openai_compatible.rb
```

`lib/aiko.rb` にrequireを追記する。

## 2. 実装指示

### 2.1 `LLM::Client`

仕様 §2 の抽象クラスそのまま。

### 2.2 `LLM::Response` / `LLM::ToolCall`

仕様 §3 の属性を持つ不変の値オブジェクト。`Data.define` または読み取り専用attr付きクラスで実装する。

- `Response.new(content:, tool_calls:, raw_message:, usage:)`。`content` はnilを空文字列に正規化。
- `ToolCall.new(id:, name:, arguments:, parse_error: nil)`。`parse_error` はargumentsのJSONパース失敗時のエラーメッセージ（仕様 §6）。
- 便利メソッド `Response#tool_calls?` を設けてよい。

### 2.3 `LLM::OpenAICompatible`

- `initialize(api_key:, base_url:, model:)`（Configそのものではなく値を受け取る。結合を減らすため）。
- `chat(messages:, tools: [])`:
  1. リクエストボディ組み立て（仕様 §4.1。tools空なら `tools` キーを含めない）
  2. `post_json(body) → [status_code, response_body_string]` でHTTP実行
  3. ステータス・JSONを検証して `Response` に変換（仕様 §4.3、§6）
- **`post_json` は1メソッドに分離する**（テストでオーバーライドするため。仕様 [08_testing.md](../spec/08_testing.md) §3.3）。
- URL組み立て: `base_url` 末尾の `/` を除去してから `+ "/chat/completions"`。
- `Net::HTTP` 設定: `open_timeout = 10` / `read_timeout = 300` / `use_ssl: true`（URLスキームがhttpsの場合。httpはローカルLLM用に許可）。
- リトライ（仕様 §4.2）: status 429 / 500..599 のとき `sleep 1` → 再試行 → `sleep 4` → 再試行（最大2回）。リトライ対象判定とsleepはテスト可能なよう、sleep処理を `@sleeper.call(sec)` のような注入可能な形にしてよい。
- タイムアウト・接続例外（`Net::OpenTimeout` / `Net::ReadTimeout` / `SystemCallError` / `OpenSSL::SSL::SSLError`）は `APIError` にラップ。

## 3. テスト観点

### test_response.rb

- content正規化（nil→""）、tool_calls空配列、raw_messageの保持

### test_openai_compatible.rb

`post_json` をオーバーライドしたサブクラス（記録用に受け取ったbodyを保存し、固定レスポンスを返す）でテストする。

- リクエストボディ: model / messages がそのまま入る、toolsありの形式、tools空でキーが無い
- 正常レスポンス（テキストのみ）→ `Response#content` に入り `tool_calls` 空
- tool_callsありレスポンス → ToolCallのid/name/argumentsが正しくパースされる
- argumentsが不正JSON → 例外にならず `arguments == {}` かつ `parse_error` にメッセージ
- status 400 → `APIError`（メッセージにステータスとbody断片を含む）
- status 429 → 2回リトライ後に成功するケース / 3回失敗で `APIError`
- レスポンスJSONが不正 / `choices` 欠落 → `APIError`

実APIを呼ぶテストは書かない。

## 4. 完了条件

- [ ] `rake test` 全件成功
- [ ] （任意・手動）`AIKO_API_KEY` を設定し、irbから `chat` を1回実行してDeepSeek/OpenRouterで応答が返ることを確認
