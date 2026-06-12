# Step 03: ツール群

参照仕様: [05_tools.md](../spec/05_tools.md)

## 1. 作成するファイル

```
lib/aiko/tools/base.rb
lib/aiko/tools/registry.rb
lib/aiko/tools/read_file.rb
lib/aiko/tools/write_file.rb
lib/aiko/tools/edit_file.rb
lib/aiko/tools/list_files.rb
lib/aiko/tools/run_command.rb
lib/aiko/tools/search.rb
test/fakes/fake_callbacks.rb
test/tools/test_registry.rb
test/tools/test_read_file.rb
test/tools/test_write_file.rb
test/tools/test_edit_file.rb
test/tools/test_list_files.rb
test/tools/test_run_command.rb
test/tools/test_search.rb
```

`lib/aiko.rb` に各requireを追記する。

## 2. 実装指示

### 2.1 `Tools::Base`

仕様 §2.1 のインターフェースを持つ抽象基底クラス。

- `initialize(workdir:)` で作業ディレクトリ（絶対パス）を受け取る。
- `name` / `description` / `input_schema` / `call(arguments)` はサブクラスで実装（基底は `NotImplementedError`）。
- `requires_approval?(arguments)` はデフォルト `false`、`approval_message(arguments)` はデフォルトでツール名と引数の文字列化。
- `call` に渡る `arguments` のキーは**文字列キーのHash**で統一する（LLMレスポンスのJSON由来のため。シンボル変換はしない）。

protectedヘルパー:

- `resolve_path(relative)`:
  - `File.expand_path(relative, workdir)` で解決。
  - 結果が `workdir` 自身または `workdir + File::SEPARATOR` 始まりでなければ `ToolError`（メッセージ例: `"path escapes the working directory: ../etc/passwd"`）。
- `truncate(text, limit = 50_000)`: 超過時は切り詰めて `"\n[出力が長いため切り詰めました]"` を付加。

### 2.2 `Tools::Registry`

仕様 §2.2 の通り。

- `register(tool)` / `schemas` / `dispatch(name, arguments, callbacks:)`。
- `schemas` はOpenAI互換形式（`{type: "function", function: {name:, description:, parameters:}}` の配列）を返す。
- `dispatch` のエラー文字列・承認フローは仕様 §2.2 の3項目の通りに実装する。`call` で捕捉する例外は `ToolError` と `SystemCallError`（Errno系の親）とし、それ以外のバグは握りつぶさない。

### 2.3 各ツール

仕様 §4 の表に従う。実装上の補足のみ記す:

| ツール | 補足 |
|---|---|
| `read_file` | バイナリ判定は先頭8KBに `"\x00"` が含まれるかで行う。行番号は `each_line.with_index(1)` で `"%d: %s"` 形式 |
| `write_file` | `FileUtils.mkdir_p(File.dirname(path))` してから `File.write`。承認メッセージに「新規作成 or 上書き」「バイト数」「内容の先頭5行」を含める |
| `edit_file` | マッチ回数は `content.scan(old_string).size`…ではなく**プレーン文字列として** `content.include?` と置換回数を数える（正規表現メタ文字を含むold_stringで誤動作しないよう `String#index` ベース等で実装）。0件: `"Error: old_string not found"`、2件以上: `"Error: old_string is not unique (N matches)"` |
| `list_files` | 再帰は `Find` または手書き再帰。除外: `.git` `node_modules` `vendor` `tmp` と `.` 始まりのエントリ（再帰時）。出力は1行1エントリ、ソート済み |
| `run_command` | `Open3.popen2e(command, chdir: workdir)` 等でstdout/stderr結合取得。タイムアウトは別スレッド + `Process.kill("KILL", pid)`。シェル経由（文字列渡し）でよい。戻り形式は仕様の `"exit status: N\n--- output ---\n..."` |
| `search` | `Regexp.new(pattern)` が `RegexpError` なら `"Error: invalid regexp: ..."` を返す。走査対象はworkdir配下の全テキストファイル（list_filesと同じ除外規則 + バイナリスキップ）。`glob` 指定時は `File.fnmatch?(glob, File.basename(path))` でフィルタ |

`run_command` と `write_file` / `edit_file` は `requires_approval?` が `true`（仕様 §1 の表）。

### 2.4 `test/fakes/fake_callbacks.rb`

仕様 [08_testing.md](../spec/08_testing.md) §3.2 の通り。

- `FakeCallbacks.new(confirm: true)` で承認応答を固定。
- `on_assistant_text` / `on_tool_start` / `on_tool_result` / `confirm?` を実装し、呼び出し内容を `events` 配列に記録する。

## 3. テスト観点

各ツールのテストは `Dir.mktmpdir` で作業ディレクトリを作り、`setup`/`teardown` で管理する。

- **共通**: パストラバーサル（`../outside.txt`）が拒否されること
- **read_file**: 正常読み（行番号付き）、存在しないファイル、ディレクトリ指定、バイナリファイル
- **write_file**: 新規作成（親ディレクトリ自動作成含む）、上書き、戻り値の形式
- **edit_file**: 一意置換成功、0件エラー、複数件エラー、正規表現メタ文字（`"a.*b"` 等）を含むold_stringがリテラル扱いされること
- **list_files**: 非再帰/再帰、ディレクトリ末尾 `/`、除外ディレクトリがスキップされること
- **run_command**: exit 0、exit 非0、stderr混合出力、タイムアウト
- **search**: マッチ形式 `path:行番号: 内容`、glob絞り込み、不正正規表現、マッチ0件
- **registry**: 登録・重複エラー、schemas形式、dispatch正常、未知ツール、承認拒否（FakeCallbacks(confirm: false) → `"User declined to run this tool."` がそのまま返り、ファイルが変更されていないこと）、ToolError捕捉

## 4. 完了条件

- [ ] `rake test` 全件成功
- [ ] テストがOSのグローバル状態（カレントディレクトリ・ホームディレクトリ）を汚さない
