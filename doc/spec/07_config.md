# 07. 設定仕様

## 1. 概要

`Aiko::Config` が設定の読み込み・検証・保持を担う。設定源は3つ:

1. コマンドラインオプション（[06_cli.md](06_cli.md)）
2. 環境変数
3. 設定ファイル（JSON）

## 2. 設定項目

| 項目 | 環境変数 | 設定ファイルキー | デフォルト | 説明 |
|---|---|---|---|---|
| APIキー | `AIKO_API_KEY` | （ファイルには書かない） | なし（**必須**） | LLM APIの認証キー |
| ベースURL | `AIKO_BASE_URL` | `base_url` | `https://api.deepseek.com` | OpenAI互換APIのエンドポイント |
| モデル名 | `AIKO_MODEL` | `model` | `deepseek-chat` | 使用モデル |
| 最大ループ回数 | — | `max_iterations` | `20` | エージェントループ上限 |
| 作業ディレクトリ | — | — | カレントディレクトリ | CLIオプションのみで指定 |

- APIキーは秘匿情報のため**環境変数でのみ**受け付け、設定ファイルには記載しない方針とする（誤コミット防止）。
- DeepSeek本家とOpenRouterの切り替えは `AIKO_BASE_URL` と `AIKO_MODEL` の変更のみで行える（[04_llm_client.md](04_llm_client.md) §5）。

## 3. 優先順位

同じ項目が複数の源で指定された場合:

```
コマンドラインオプション > 環境変数 > 設定ファイル > デフォルト値
```

## 4. 設定ファイル

- パス: `~/.aiko/config.json`（ユーザーグローバル）
- 存在しなければ無視する（必須ではない）。
- 形式: フラットなJSONオブジェクト。

```json
{
  "base_url": "https://openrouter.ai/api/v1",
  "model": "deepseek/deepseek-chat-v3-0324",
  "max_iterations": 30
}
```

**拡張ポイント**: 将来のMCP対応では、同ディレクトリまたはプロジェクトの `.aiko/` 配下にMCPサーバー定義を追加する想定（[09_roadmap.md](09_roadmap.md) §3）。プロジェクトローカル設定（`./.aiko/config.json`）も将来の拡張とし、初期バージョンではユーザーグローバルのみとする。

## 5. 検証

`Config` は生成時に以下を検証し、不備があれば `ConfigError` をraiseする（CLIが終了コード2で終了。[06_cli.md](06_cli.md) §3）。

- APIキーが設定されていること
- `base_url` が `http(s)://` で始まること
- `max_iterations` が正の整数であること
- 設定ファイルが存在する場合、正しいJSONであること（不正な場合はエラーとして起動を中止する。黙って無視しない）

## 6. Config クラスインターフェース

| メソッド | 内容 |
|---|---|
| `Config.load(cli_options = {}) → Config` | 3つの設定源をマージして生成・検証 |
| `#api_key` / `#base_url` / `#model` / `#max_iterations` / `#workdir` | 各設定値のリーダー |
