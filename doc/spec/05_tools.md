# 05. ツール仕様

## 1. 概要

ツールはLLMが呼び出せる機能の単位。初期バージョンでは6種類を提供する。

| ツール名 | 機能 | 承認 |
|---|---|---|
| `read_file` | ファイル内容の読み取り | 不要 |
| `write_file` | ファイルの新規作成・全体上書き | **必要** |
| `edit_file` | ファイルの部分置換 | **必要** |
| `list_files` | ディレクトリ一覧 | 不要 |
| `run_command` | シェルコマンド実行 | **必要** |
| `search` | ファイル内容の正規表現検索（grep相当） | 不要 |

## 2. 共通インターフェース

### 2.1 `Tools::Base`

全ツールの基底クラス。サブクラスは以下を実装する。

| メソッド | 内容 |
|---|---|
| `name → String` | ツール名（snake_case） |
| `description → String` | LLMに見せる説明文（英語または日本語。何をするか・いつ使うかを書く） |
| `input_schema → Hash` | 引数のJSONスキーマ（`type: "object"`、`properties`、`required`） |
| `call(arguments) → String` | 実行本体。結果は必ず文字列で返す（LLMへそのまま渡る） |
| `requires_approval?(arguments) → bool` | 実行前にユーザー承認が必要か。デフォルトfalse |
| `approval_message(arguments) → String` | 承認確認時にユーザーへ提示する説明 |

基底クラスは共通ヘルパーとして以下を提供する:

- `resolve_path(relative)`: 作業ディレクトリ起点でパスを解決し、**作業ディレクトリ外への脱出（`../` 等）を検出した場合は `ToolError` をraise**する（パストラバーサル防止）。
- 出力サイズ制限: `call` の戻り値が上限（デフォルト50,000文字）を超える場合は切り詰め、`[出力が長いため切り詰めました]` を付加する。

### 2.2 `Tools::Registry`

| メソッド | 内容 |
|---|---|
| `register(tool)` | ツールを登録。名前重複は `ArgumentError` |
| `schemas → Array<Hash>` | 全ツールをOpenAI互換の `tools` 配列形式で返す |
| `dispatch(name, arguments, callbacks:) → String` | 名前でツールを引き、承認確認（必要時）→ `call` を実行。結果文字列を返す |

`dispatch` の挙動:

1. 名前のツールが未登録 → `"Error: unknown tool 'xxx'"` を返す（例外にしない）
2. `requires_approval?` がtrue → `callbacks.confirm?(approval_message)` で確認。拒否されたら `"User declined to run this tool."` を返す
3. `call` 実行。`ToolError` および想定内の例外（`Errno::ENOENT` 等）は捕捉し `"Error: <メッセージ>"` を返す

**拡張ポイント**: MCP対応時は、MCPサーバーから取得したツール定義をラップするクラス（`Base` と同じインターフェース）を動的に `register` する。Agent側は変更不要（[09_roadmap.md](09_roadmap.md) §3）。

## 3. 承認フロー

- 承認の要否判定はツール自身（`requires_approval?`）が持ち、確認のUIは `callbacks.confirm?`（CLIでは `UI`）が担う。
- ワンショットモードで `--yes` オプション指定時は、CLIが常にtrueを返すコールバックを渡す（[06_cli.md](06_cli.md) §3）。
- 承認メッセージには操作対象（パス・コマンド文字列・書き込み内容の要約）を必ず含める。

## 4. 各ツール仕様

すべてのパス引数は作業ディレクトリ（エージェント起動時のカレントディレクトリ、または `--workdir` 指定）からの相対パスとして解釈する。

### 4.1 `read_file`

| 項目 | 内容 |
|---|---|
| 引数 | `path` (string, required) |
| 動作 | ファイル内容を行番号付き（`1: ...` 形式）で返す。行番号は `edit_file` や会話での位置指定を容易にするため |
| エラー | 存在しない・ディレクトリ・バイナリ判定（NULバイト含む）の場合はエラーメッセージを返す |

### 4.2 `write_file`

| 項目 | 内容 |
|---|---|
| 引数 | `path` (string, required), `content` (string, required) |
| 動作 | 親ディレクトリがなければ作成し、ファイルを書き込む（新規・上書き共通） |
| 承認 | 必要。既存ファイルの上書きか新規作成かを承認メッセージで区別し、書き込むバイト数と内容の先頭数行を提示する |
| 戻り値 | `"Wrote 123 bytes to path/to/file"` 形式 |

### 4.3 `edit_file`

| 項目 | 内容 |
|---|---|
| 引数 | `path` (string, required), `old_string` (string, required), `new_string` (string, required) |
| 動作 | ファイル内の `old_string` を `new_string` に置換する。`old_string` がファイル内で**一意に1箇所**一致する場合のみ実行。0箇所または2箇所以上ならエラーメッセージを返す（誤置換防止） |
| 承認 | 必要。対象パスと置換前後の差分を提示する |

### 4.4 `list_files`

| 項目 | 内容 |
|---|---|
| 引数 | `path` (string, optional。省略時は作業ディレクトリ), `recursive` (boolean, optional, default false) |
| 動作 | エントリ一覧を返す。ディレクトリには末尾 `/` を付ける。`.git/`・`node_modules/` 等の定番除外ディレクトリと隠しファイルは再帰時にスキップ |
| 出力上限 | 最大1,000エントリ。超過時はその旨を付記 |

### 4.5 `run_command`

| 項目 | 内容 |
|---|---|
| 引数 | `command` (string, required), `timeout` (integer, optional, default 60, 最大600) |
| 動作 | 作業ディレクトリでシェル経由実行（Linux: `sh -c`）。stdout/stderrを結合してexit code付きで返す: `"exit status: 0\n--- output ---\n..."` |
| タイムアウト | 超過時はプロセスを終了させ、その旨をエラーとして返す |
| 承認 | 必要。実行するコマンド文字列をそのまま提示する |
| 備考 | OS依存処理は本ツール内に局所化する。Windows対応時はシェル起動部分のみ差し替える |

### 4.6 `search`

| 項目 | 内容 |
|---|---|
| 引数 | `pattern` (string, required, Ruby正規表現), `path` (string, optional, default 作業ディレクトリ), `glob` (string, optional, 例 `*.rb`) |
| 動作 | 対象ファイル群を走査し、マッチ行を `path:行番号: 行内容` 形式で返す。Rubyの `Regexp` + `File.foreach` による純Ruby実装とし、外部grepコマンドに依存しない（Windows対応を容易にするため） |
| 除外 | `.git/` 等の定番除外ディレクトリ・バイナリファイルはスキップ |
| 出力上限 | 最大200マッチ。超過時はその旨を付記 |
| エラー | 正規表現が不正な場合はエラーメッセージを返す |

## 5. セキュリティ上の制約（初期バージョン）

- ファイル操作系ツール（read/write/edit/list/search）は作業ディレクトリ配下のみを対象とする（`resolve_path` で強制）。
- `run_command` はユーザー承認を必須とすることで安全を担保する（サンドボックスは設けない）。
- 自動承認（`--yes`）は利用者の自己責任とし、READMEで注意喚起する。
