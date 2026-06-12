# 09. 将来拡張計画（ロードマップ）

初期バージョンでは実装しないが、設計上考慮している拡張機能の計画。
各機能の「差し込み位置」は [02_architecture.md](02_architecture.md) §5 の拡張ポイントに対応する。

## 1. 拡張の優先順位（想定）

1. AGENTS.md対応（実装コストが小さく効果が大きい）
2. ストリーミング表示
3. MCPサーバー対応
4. ACP対応
5. Windowsネイティブ対応
6. その他（複数プロバイダ、コンテキスト圧縮、サブエージェント等）

## 2. AGENTS.md対応

[agents.md](https://agents.md/) 標準に準拠し、プロジェクト固有の指示をエージェントに与える。

- **仕様概要**: 作業ディレクトリから上位に向かって `AGENTS.md` を探索し、見つかった内容をシステムプロンプトに「プロジェクト固有指示」として連結する。サブディレクトリに別のAGENTS.mdがある場合は近い方を優先する（標準の規定に従う）。
- **差し込み位置**: `Aiko::SystemPrompt.build` に探索・連結ロジックを追加するのみ。Agent・CLIは変更不要。
- **追加クラス想定**: `Aiko::InstructionLoader`（探索と読み込みを担当し、SystemPromptから呼ぶ）。

## 3. MCPサーバー対応

MCP（Model Context Protocol）クライアント機能を実装し、外部MCPサーバーのツールを利用可能にする。

- **仕様概要**:
  - 設定ファイル（`~/.aiko/config.json` の `mcp_servers` キー、または別ファイル）にサーバー定義（コマンド・引数・環境変数）を記述。
  - 起動時にstdioトランスポートでサーバーを起動し、JSON-RPC 2.0で `initialize` → `tools/list` を行う。
  - 取得した各ツールを `Tools::Base` インターフェースを満たすラッパークラス（`Tools::MCPTool`）で包み、`Tools::Registry` に動的登録する。`call` は `tools/call` RPCに委譲。
- **差し込み位置**: Registryへの登録のみで完結する設計のため、Agent・LLM層は変更不要。名前衝突は `serverName__toolName` 形式のプレフィックスで回避する。
- **追加モジュール想定**: `Aiko::MCP::Client`（JSON-RPC/stdio）、`Aiko::Tools::MCPTool`。
- 初期はstdioトランスポートのみ対応し、HTTP系トランスポートは後続とする。

## 4. ACP対応

ACP（Agent Client Protocol）に対応し、Zed等のエディタからエージェントを利用可能にする。

- **仕様概要**: stdio上のJSON-RPCでクライアント（エディタ）と通信するACPサーバーモードを追加する（例: `aiko --acp` で起動）。
- **差し込み位置**: `Agent` はUIに依存せずコールバック経由で外部とやり取りする設計（[03_agent_loop.md](03_agent_loop.md) §5）のため、CLI/UIの代わりに `Aiko::ACP::Server` がコールバックを実装し、テキスト通知→セッション更新通知、`confirm?`→パーミッション要求RPC に対応付ける。
- **追加モジュール想定**: `Aiko::ACP::Server`、`Aiko::ACP::Session`。
- セッション管理（複数会話の並行）はACP対応時に `Conversation` の生成・保持方法を拡張して対応する。

## 5. Windowsネイティブ対応

- OS依存が局所化されている箇所のみ修正する:
  - `Tools::RunCommand`: シェル起動を `sh -c` から `cmd /c`（またはPowerShell）へ切り替える分岐を追加。
  - `search` は純Ruby実装のため変更不要。パス操作はRuby標準APIを使っているため原則変更不要。
  - Readline/Relineの挙動・ANSIカラーの対応状況をWindows Terminalで確認する。

## 6. その他の候補

| 機能 | 概要・方針 |
|---|---|
| ストリーミング表示 | `OpenAICompatible` に `stream: true`（SSE）対応を追加し、コールバックに `on_assistant_text_delta` を追加する。 |
| 複数プロバイダ | `LLM::Client` 実装クラスの追加（Anthropic Messages API等）。設定に `provider` キーを追加して切り替える。 |
| コンテキスト圧縮 | `Conversation` に履歴要約（古いやり取りをLLMで要約して置換）を追加。トークン使用量は `Response#usage` で既に取得可能。 |
| 会話の保存/再開 | `Conversation` のJSONシリアライズと `--resume` オプション。 |
| サブエージェント | ツールとして `task` を追加し、新しい `Agent` インスタンスを子として起動する。 |
