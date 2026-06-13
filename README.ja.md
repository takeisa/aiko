# aiko

[English README](README.md)

AI + coding. OpenAI互換LLM API（DeepSeek / OpenRouter等）で動くRuby製CLIコーディングエージェント。
LLMにファイル操作・コマンド実行・検索のツールを与え、エージェントループで自律的にコーディングタスクを実行します。

> 名前の由来は「AI + コーディング」。「コーディング」の「コ」を取って、AI + ko = aiko です。

## インストール

```sh
bundle install
rake install   # gemをビルドしてローカルインストール（aikoコマンドが使えるようになる）
```

## 設定

APIキーは環境変数で設定します（設定ファイルには書けません）。

```sh
# DeepSeek本家（デフォルト。deepseek-v4-flashを使用）
export AIKO_API_KEY=sk-...

# OpenRouterを使う場合（例: より高性能なdeepseek-v4-pro）
export AIKO_API_KEY=sk-or-...
export AIKO_BASE_URL=https://openrouter.ai/api/v1
export AIKO_MODEL=deepseek/deepseek-v4-pro
```

任意で `~/.aiko/config.json` に `base_url` / `model` / `max_iterations` を設定できます。
優先順位は「コマンドラインオプション > 環境変数 > 設定ファイル > デフォルト」です。

## 使い方

```sh
# ワンショット: プロンプトを1回処理して終了
aiko "fizzbuzz.rb を作成し、実行して動作確認してください"

# REPL: 対話モード（/help でコマンド一覧、/exit で終了）
aiko

# 主要オプション
aiko -y "..."             # すべてのツール実行を自動承認
aiko -w DIR "..."         # 作業ディレクトリを指定
aiko -m MODEL "..."       # モデル名を上書き
aiko --max-iterations 30  # エージェントループの上限回数
```

ファイル書き込み・編集・コマンド実行の前にはユーザー承認を求めます。

> **警告**: `-y` / `--yes` はLLMが提案したファイル書き込みやシェルコマンドを確認なしで実行します。
> 内容を確認できない操作が無条件に実行されるため、利用は自己責任で、信頼できる作業ディレクトリでのみ使用してください。

## 開発

```sh
rake test                 # テスト実行（デフォルトタスク）
rake run -- -y "..."      # インストールせずに動作確認
```

仕様は [doc/spec/](doc/spec/01_overview.md)、実装手順は [doc/implementation/](doc/implementation/00_README.md) を参照。

## 作者

Satoshi Takei — [GitHub @takeisa](https://github.com/takeisa) / [X @takeisa](https://x.com/takeisa)

AIコーディングエージェントを利用して開発しています。設計・実装の記録は [doc/](doc/spec/01_overview.md) を参照。
