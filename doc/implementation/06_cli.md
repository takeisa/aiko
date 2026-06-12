# Step 06: CLI・UI・仕上げ

参照仕様: [06_cli.md](../spec/06_cli.md)

## 1. 作成・更新するファイル

```
lib/aiko/ui.rb
lib/aiko/cli.rb
exe/aiko              # スタブを本実装に置き換え
README.md             # 使い方を記載
test/test_cli.rb      # 引数解析のテスト
test/test_ui.rb
```

`lib/aiko.rb` にrequireを追記する。

## 2. 実装指示

### 2.1 `UI`

[03_agent_loop.md](../spec/03_agent_loop.md) §5 のコールバックインターフェースを実装する。

- `initialize(input: $stdin, output: $stdout, error: $stderr, auto_approve: false)` — テストでIOを差し替えられるようにする。
- 表示仕様は [06_cli.md](../spec/06_cli.md) §6 の表の通り。
- ANSIカラーは `output.tty?` のときのみ有効。色付けは「ツール名: bold」「ツール結果: dim」程度の private メソッド（`bold(s)` / `dim(s)`）に閉じる。
- `confirm?(message)`:
  - `auto_approve` がtrueなら表示なしで `true`。
  - 入力がTTYでなければ `false`（自動拒否。仕様 §3）。
  - それ以外は message を表示し `実行しますか？ [y/N] ` で1行読み、`y`/`Y` のみ `true`。
- `on_tool_start` の引数表示は1行に収め、120文字を超える場合は省略記号で切る。
- `on_tool_result` は先頭5行までをdim表示。

### 2.2 `CLI`

- `CLI.start(argv) → Integer`（終了コード）をエントリポイントとし、`exe/aiko` は `exit Aiko::CLI.start(ARGV)` のみとする。
- `optparse` で仕様 §2 の表のオプションを定義。`-v` はバージョン表示、`-h` はヘルプ表示で即0終了。
- 組み立て手順:
  1. `Config.load(cli_options)`（`ConfigError` → stderrに表示して2）
  2. `UI.new(auto_approve: options[:yes])`
  3. `Registry` を生成し6ツールを登録（workdirは config.workdir）
  4. `LLM::OpenAICompatible` 生成
  5. `Conversation.new(system_prompt: SystemPrompt.build(workdir:))`
  6. `Agent` 生成
  7. 残った位置引数があればワンショット、なければREPL
- ワンショット（仕様 §3）: `agent.run(prompt)`。`LLM::APIError` → stderr表示で1。`Interrupt` → 130。
- REPL（仕様 §4）:
  - バナー表示（バージョン・モデル名・workdir）
  - 入力は `Reline.readline("> ", true)`（履歴有効）。`require "reline"`。
  - nil（Ctrl-D）で終了、`/exit` `/quit` `/clear` `/help` を処理、`/` 始まりの未知コマンドはエラー表示
  - `agent.run` 中の `Interrupt` を捕捉して `"(中断しました)"` を表示しプロンプトへ戻る
  - `LLM::APIError` はREPLでは終了せず、エラー表示してプロンプトへ戻る（ワンショットと挙動が異なる点に注意）

### 2.3 README.md

最低限以下を記載する:

- 概要（1段落）
- インストール: `bundle install` → `rake install`
- 設定: `export AIKO_API_KEY=...`（DeepSeek/OpenRouterの例。[07_config.md](../spec/07_config.md) 参照）
- 使い方: ワンショット / REPL / 主要オプション
- 開発: `rake test` / `rake run`
- `--yes` の危険性についての注意書き（[05_tools.md](../spec/05_tools.md) §5）

## 3. テスト観点

### test_cli.rb

引数解析部分を `CLI.parse(argv) → [options, prompt]` のようにpublicまたはテスト可能な形に分離してテストする。

- `-y` / `--workdir` / `--model` / `--max-iterations` が options に入る
- 位置引数がpromptになる / なければnil
- 不正オプションでエラー（終了コード2相当）

ネットワークを伴う統合テストは書かない（Agent以下はStep 05までで検証済み）。

### test_ui.rb

`StringIO` を注入して検証する。

- `confirm?`: "y" → true、"n" → true以外、空入力 → false、auto_approve → 入力を読まずtrue
- 非TTY（StringIOは `tty?` false）で色制御文字が出力に含まれないこと
- `on_tool_result` が5行までに制限されること

## 4. 完了条件

- [ ] `rake test` 全件成功
- [ ] `rake install` 後、任意のディレクトリで `aiko -v` が動く

## 5. 手動受け入れテスト

仕様 [08_testing.md](../spec/08_testing.md) §5 のシナリオを実施する。

```sh
export AIKO_API_KEY=sk-...
mkdir /tmp/aiko-demo && cd /tmp/aiko-demo

# 1. ワンショット
aiko "fizzbuzz.rb を作成し、実行して動作確認してください"
#    → write_file / run_command の承認確認が出ること
#    → 承認後にファイルが生成され、実行結果を踏まえた最終回答が出ること

# 2. REPL(文脈維持)
aiko
> fizzbuzz.rb を読んで内容を説明して
> 3の倍数のときだけ出力を "Fizz!" に変えて
#    → 直前の文脈を踏まえてedit_fileが提案されること
> /exit

# 3. 拒否フロー
aiko "適当なファイルを1つ作って"
#    → 承認確認で n を入力し、エージェントが拒否を認識した回答をすること
```

3シナリオすべて確認できたら v0.1.0 完成。`git tag v0.1.0`（gitリポジトリ化している場合）。
