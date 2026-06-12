# 03. エージェントループ仕様

## 1. 概要

エージェントループは本エージェントの中核であり、`Aiko::Agent` が実装する。

「ユーザーの指示 → LLM応答 → （ツール呼び出しがあれば）ツール実行 → 結果をLLMへ返す」を、LLMがツールを呼ばなくなる（＝最終回答を返す）まで繰り返す。

```
ユーザー入力
    │
    ▼
[1] Conversationにuserメッセージ追加
    │
    ▼
[2] LLM呼び出し ◄────────────────────────┐
    │                                    │
    ▼                                    │
[3] 応答にtool_callsがあるか？            │
    │                                    │
    ├─ ない → assistantメッセージを       │
    │         履歴に追加し、本文を返して終了 │
    │                                    │
    └─ ある → [4] 各ツールを実行           │
              （承認が必要なら確認）        │
                  │                      │
                  ▼                      │
              [5] tool結果メッセージを      │
                  履歴に追加 ─────────────┘
```

## 2. クラス仕様

### 2.1 `Aiko::Agent`

| 項目 | 内容 |
|---|---|
| 生成 | `Agent.new(llm:, registry:, conversation:, callbacks:)` |
| `llm` | `LLM::Client` のサブクラスインスタンス（テスト時はFakeに差し替え） |
| `registry` | `Tools::Registry`。利用可能なツール一覧の提供と実行ディスパッチを担う |
| `conversation` | `Conversation`。省略時は新規生成（システムプロンプト込み） |
| `callbacks` | UI層への通知用コールバック群（§5参照）。AgentはUIに直接依存しない |

公開メソッド:

| メソッド | 仕様 |
|---|---|
| `run(user_input) → String` | ユーザー入力1件を処理し、最終回答テキストを返す。内部で上記ループを回す。 |

### 2.2 `Aiko::Conversation`

OpenAI互換APIの `messages` 配列をそのままの形式で保持・管理する。

| メソッド | 仕様 |
|---|---|
| `initialize(system_prompt:)` | 先頭に `{role: "system", content: ...}` を積む |
| `add_user(text)` | `{role: "user", content: text}` を追加 |
| `add_assistant(message)` | LLM応答のassistantメッセージ（`tool_calls` 含む場合あり）をそのまま追加 |
| `add_tool_result(tool_call_id:, content:)` | `{role: "tool", tool_call_id:, content:}` を追加 |
| `messages → Array<Hash>` | API送信用の配列を返す |
| `clear` | システムプロンプトのみ残して履歴を消去（REPLの `/clear` 用） |

会話履歴の保持形式をOpenAI互換形式に揃えるのは初期バージョンの割り切りである。
将来プロバイダを追加する際は、`LLM::Client` 実装側で形式変換する（[04_llm_client.md](04_llm_client.md) §5）。

### 2.3 `Aiko::SystemPrompt`

| メソッド | 仕様 |
|---|---|
| `SystemPrompt.build(workdir:) → String` | システムプロンプト文字列を組み立てて返す |

初期バージョンのシステムプロンプトに含める内容:

- 役割定義（「あなたはコーディングエージェントである」）
- 作業ディレクトリの絶対パスと、相対パスはそこ起点である旨
- 提供ツールの使い方の方針（ファイルを変更する前に読むこと、確認のためにコマンドを実行してよいこと等）
- 回答スタイル（簡潔に、作業内容を要約して報告すること）

**拡張ポイント**: 将来のAGENTS.md対応では、`build` がプロジェクトルートからAGENTS.mdを探索し、その内容をプロンプト末尾に「プロジェクト固有指示」として連結する（[09_roadmap.md](09_roadmap.md) §2）。

## 3. ループの詳細仕様

`Agent#run` の処理:

1. `conversation.add_user(user_input)`
2. ループ開始（最大 `Config.max_iterations` 回。デフォルト20）
   1. `llm.chat(messages: conversation.messages, tools: registry.schemas)` を呼ぶ
   2. 返ってきた `Response` の assistantメッセージを `conversation.add_assistant` で履歴に追加
   3. `response.tool_calls` が空なら、`response.content` を最終回答として返却しループ終了
   4. `response.content` が空でなければ途中経過テキストとして `callbacks` 経由で表示
   5. 各 `tool_call` について順番に:
      - `callbacks` 経由でツール名と引数を表示
      - `registry.dispatch(name, arguments, callbacks:)` で実行（承認確認はツール側→callbacks経由。[05_tools.md](05_tools.md) §3）
      - 戻り値（文字列）を `conversation.add_tool_result` で履歴に追加
3. 最大回数に達した場合は、その旨のメッセージを返して正常終了する（例外にはしない）

## 4. エラー処理

| エラー | 挙動 |
|---|---|
| ツール実行エラー（`ToolError`、引数不正、対象ファイルなし等） | エラーメッセージを文字列としてtool結果に入れ、ループ継続。LLMに自己修正の機会を与える。 |
| ユーザーがツール実行を拒否 | 「ユーザーが実行を拒否した」旨をtool結果としてLLMへ返し、ループ継続。 |
| 未知のツール名が呼ばれた | 「そのツールは存在しない」旨をtool結果として返し、ループ継続。 |
| LLM APIエラー（`LLM::APIError`） | ループを中断し例外を上位（CLI層）へ伝播。 |
| 割り込み（Ctrl-C） | ループを中断。REPLではプロンプトに戻る（[06_cli.md](06_cli.md) §5）。 |

## 5. コールバックインターフェース

AgentとUI層の結合を避けるため、Agentは以下のコールバック（メソッドを持つオブジェクト1つ）を介して外部とやり取りする。CLIでは `Aiko::UI` がこれを実装する。

| メソッド | 用途 |
|---|---|
| `on_assistant_text(text)` | LLMの途中経過・最終回答テキストの表示 |
| `on_request_start` / `on_request_end` | LLM呼び出しの開始/終了通知（応答待ち表示用。エラー時も `on_request_end` は必ず呼ばれる） |
| `on_tool_start(name, arguments)` | ツール実行開始の表示 |
| `on_tool_result(name, result)` | ツール実行結果（要約）の表示 |
| `confirm?(message) → true/false` | 破壊的操作の承認確認。ワンショットの `--yes` 指定時は常にtrueを返す実装を渡す |

**拡張ポイント**: ACP対応時はこのコールバックをACPサーバー実装に差し替えることで、Agent本体を変更せずエディタ統合できる（[09_roadmap.md](09_roadmap.md) §4）。
