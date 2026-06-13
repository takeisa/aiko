# Step 02: Config

参照仕様: [07_config.md](../spec/07_config.md)

## 1. 作成するファイル

```
lib/aiko/config.rb
test/test_config.rb
```

`lib/aiko.rb` に `require_relative "aiko/config"` を追記する。

## 2. 実装指示

### `Aiko::Config`

- `Config.load(cli_options = {}) → Config` クラスメソッドで生成する。
- マージ順（後勝ち）: デフォルト値 → 設定ファイル → 環境変数 → `cli_options`。
- 設定項目・環境変数名・デフォルト値は仕様 §2 の表の通り（`AIKO_API_KEY` / `AIKO_BASE_URL` / `AIKO_MODEL`、デフォルトは DeepSeek本家 / `deepseek-v4-flash` / `max_iterations: 20`）。
- `workdir` は `cli_options[:workdir]` または `Dir.pwd`。**絶対パスに正規化**（`File.expand_path`）して保持する。
- リーダー: `api_key` / `base_url` / `model` / `max_iterations` / `workdir`。
- 検証（仕様 §5）はコンストラクタ内で行い、不備は `ConfigError` をraise:
  - api_key必須 / base_urlは `http(s)://` 始まり / max_iterationsは正の整数 / 設定ファイルの不正JSONはエラー（黙って無視しない）

### 設定ファイル読み込み

- パス: `File.join(Dir.home, ".aiko", "config.json")`。
- **テストのためパスを差し替え可能にする**: `Config.load(cli_options, config_path: ...)` のようにキーワード引数で上書きできるようにする（デフォルトは上記パス）。
- ファイルが存在しなければ空Hash扱い。
- 受け付けるキーは `base_url` / `model` / `max_iterations` のみ。未知のキーは無視する。

### 環境変数の扱い

- テスト容易性のため、`ENV` を直接参照せず `Config.load(..., env: ENV)` のように注入可能にする（デフォルトは `ENV`）。

## 3. テスト観点（test_config.rb）

仕様 [08_testing.md](../spec/08_testing.md) §4 の通り:

- デフォルト値が適用される（api_keyのみ与えた場合）
- 優先順位: cli_options > env > 設定ファイル > デフォルト（base_urlとmodelで確認）
- api_key未設定で `ConfigError`
- base_urlが `ftp://...` 等で `ConfigError`
- `max_iterations` が0・負数・非整数で `ConfigError`
- 設定ファイルが不正JSONで `ConfigError`
- 設定ファイルが存在しない場合は正常動作
- 設定ファイルはテスト内で `Dir.mktmpdir` + 一時JSONファイルを作って `config_path:` で渡す

## 4. 完了条件

- [ ] `rake test` 全件成功
- [ ] 実環境の `~/.aiko/config.json` や `ENV` に依存したテストがない（すべて注入で完結）
