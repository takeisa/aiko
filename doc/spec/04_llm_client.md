# 04. LLMクライアント仕様

## 1. 概要

LLM API呼び出しを担う層。`net/http` による自前実装とし、外部gemは使わない。

- 共通インターフェース: `Aiko::LLM::Client`（抽象クラス）
- 初期実装: `Aiko::LLM::OpenAICompatible`（OpenAI Chat Completions互換）
- レスポンスはプロバイダ非依存の `Aiko::LLM::Response` に正規化して返す

開発中はDeepSeek API（本家）またはOpenRouterを利用する。どちらもOpenAI Chat Completions互換であるため、`OpenAICompatible` 1実装で両対応できる。

## 2. 共通インターフェース `LLM::Client`

```ruby
class Aiko::LLM::Client
  # messages: OpenAI互換形式のメッセージ配列
  # tools:    OpenAI互換形式のツール定義配列（空配列可）
  # 戻り値:   Aiko::LLM::Response
  def chat(messages:, tools: [])
    raise NotImplementedError
  end
end
```

実装クラスはコンストラクタで `Config`（またはapi_key/base_url/model）を受け取る。

## 3. 正規化レスポンス `LLM::Response`

| 属性 | 型 | 内容 |
|---|---|---|
| `content` | String | アシスタントの本文テキスト（なければ空文字列） |
| `tool_calls` | Array\<ToolCall\> | ツール呼び出しの配列（なければ空配列） |
| `raw_message` | Hash | 会話履歴へそのまま追加するためのassistantメッセージ（OpenAI互換形式） |
| `usage` | Hash | トークン使用量（取得できた場合。`{prompt_tokens:, completion_tokens:}`） |

`ToolCall` は以下を持つ小さな値オブジェクト:

| 属性 | 型 | 内容 |
|---|---|---|
| `id` | String | tool_call_id。tool結果メッセージと対応付ける |
| `name` | String | ツール名 |
| `arguments` | Hash | 引数（JSON文字列をパース済み。パース失敗時は §6 参照） |

## 4. `LLM::OpenAICompatible` 実装仕様

### 4.1 リクエスト

- エンドポイント: `POST {base_url}/chat/completions`
- ヘッダー:
  - `Authorization: Bearer {api_key}`
  - `Content-Type: application/json`
- ボディ:

```json
{
  "model": "deepseek-v4-flash",
  "messages": [ ... ],
  "tools": [
    {
      "type": "function",
      "function": {
        "name": "read_file",
        "description": "...",
        "parameters": { ... JSONスキーマ ... }
      }
    }
  ]
}
```

- `tools` が空配列の場合はキー自体を送らない。
- ストリーミング（`stream: true`）は初期バージョンでは使用しない。

### 4.2 HTTPクライアント要件

- `Net::HTTP` を使用し、`open_timeout: 10秒`、`read_timeout: 300秒` を設定する（コーディングタスクは応答が長くなるため読み取りは長めに取る）。
- HTTPSを使用する（`use_ssl: true`）。
- リトライ: HTTPステータス 429 / 5xx の場合のみ、待機を入れて最大2回リトライする（待機秒数は1秒→4秒程度の単純な指数バックオフで十分とする）。

### 4.3 レスポンス解釈

`choices[0].message` を読み取り `Response` に変換する:

- `message.content` → `Response#content`
- `message.tool_calls[].function.name / .arguments` → `Response#tool_calls`（argumentsはJSONパース）
- `message` 全体 → `Response#raw_message`
- `usage` → `Response#usage`

`finish_reason` は初期バージョンでは制御に使わない（`tool_calls` の有無で判定する）。

## 5. プロバイダ設定例

接続先は設定（[07_config.md](07_config.md)）で切り替える。コード変更は不要。

| プロバイダ | base_url | model例 |
|---|---|---|
| DeepSeek（本家） | `https://api.deepseek.com` | `deepseek-v4-flash` |
| OpenRouter | `https://openrouter.ai/api/v1` | `deepseek/deepseek-v4-pro` |

備考:
- DeepSeek本家のパスは `https://api.deepseek.com/chat/completions`（`/v1` なしでも可、互換のため `/v1` 付きも受け付けられる）。base_url末尾の `/` 有無やパス結合は実装で吸収する。
- OpenRouterは任意で `HTTP-Referer` / `X-Title` ヘッダーを付与できるが、初期バージョンでは送らない。

**拡張ポイント**: Anthropic Messages API等の別形式に対応する場合は、`LLM::Client` を継承した新クラス（例 `LLM::Anthropic`）を追加し、(1) OpenAI互換形式で保持している会話履歴を当該API形式へ変換、(2) レスポンスを `Response` へ正規化、の2点を実装する。Agent・Conversation・Toolsは変更不要。

## 6. エラー処理

| 状況 | 挙動 |
|---|---|
| HTTPステータスが2xx以外（リトライ後も） | `LLM::APIError` をraise。メッセージにステータスとレスポンスボディ（先頭500文字程度）を含める |
| レスポンスJSONのパース失敗 / `choices` 欠落 | `LLM::APIError` をraise |
| tool_callsの `arguments` がJSONとして不正 | 例外にせず、argumentsを `{}` とし、パースエラーの旨をツール実行結果としてLLMへ返せるよう `ToolCall` にエラー情報を保持する |
| タイムアウト・接続失敗 | `LLM::APIError` にラップしてraise |
