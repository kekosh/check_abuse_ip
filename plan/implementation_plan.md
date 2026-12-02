# ローカル完結型 Rails 8.1 Webアプリ化 実装計画書

## Goal Description

現在の CLI スクリプト（[abuse_check.rb](../abuse_check.rb)）が抱える以下の3つの課題を解決するため、リポジトリ直下を **Ruby 4.0 + Rails 8.1 + SQLite3** ベースの**ローカル完結型 Web アプリケーション**へ刷新します。

1. **ホワイトリストの永続管理**: SQLite に保存し、Web 画面から追加・削除・CSV 一括インポートを可能にする（毎回読み込ませる手間を解消）。
2. **ターミナル操作の不要化**: macOS のダブルクリック用ランチャー（`start_app.command`）で利用時のみローカルサーバー（`127.0.0.1`）を起動し、自動でブラウザを開いて操作できるようにする。
3. **判定結果の履歴保存**: チェック実行ごとにサマリと全 IP の判定結果を SQLite に保存し、過去履歴の閲覧・再表示・CSV ダウンロード・削除を可能にする。

既存の判定ロジック・API パラメータ（`maxAgeInDays=90`, `verbose=false`, `sleep 0.2`）・スコア基準・危険度順ソート・CSV 出力フォーマットおよび `config.yml`（権限 `0600`）による API キー管理はそのまま踏襲します。

---

## User Review Required

以下の設計判断についてご確認ください。問題なければこのまま実装へ進みます。

> [!IMPORTANT]
> **1. 既存 CLI スクリプト（`abuse_check.rb`）の扱い**
> 既存ロジックは Rails のサービス層（`app/services/`）へ移植します。リポジトリ直下の `abuse_check.rb` は以下のどちらにしますか？
> - **推奨（本計画のデフォルト）**: 残置して CLI 版としても引き続き利用可能にする（Rails アプリとファイル名は競合しません）。
> - **代替案**: Rails アプリへ完全移行し、`abuse_check.rb` は削除する。

> [!IMPORTANT]
> **2. HTTP 429（レートリミット到達）時の未照会 IP の扱い**
> 既存 CLI では HTTP 429 到達時にループを `break` するため、それ以降の未照会 IP は出力 CSV に含まれませんでした。
> Web 版の履歴管理では「入力した IP が結果から消えてしまう」混乱を防ぐため、**429 到達 IP および後続の未照会 IP すべてに `API Error (Rate Limit)`（スコア空欄）を記録し、実行履歴のステータスを `rate_limited` にする** 仕様を推奨します。

> [!WARNING]
> **3. ローカル Ruby / Rails 環境のセットアップ**
> 実装着手時にローカルの `rbenv` 環境を確認し、Ruby `4.0.10`（最新安定版）が未導入であれば `rbenv install` による導入と `rails 8.1.4.1` のインストールを行います（`.ruby-version` に固定）。環境構築に数分かかる場合があります。

---

## Architecture Overview

外部 DB サーバーや Redis を一切使わず、Rails 8.1 標準の **SQLite3 + Solid Queue（Puma 内蔵 `async` モード）+ Hotwire (Turbo Streams)** により単一プロセス・ローカル完結で動作させます。

```mermaid
flowchart LR
    Launcher["start_app.command (macOSダブルクリック)"] -->|127.0.0.1 起動 & open| Browser["ローカルブラウザ"]
    Browser <-->|HTTP / Turbo Streams| Puma["Rails 8.1 (Puma + Solid Queue async)"]
    Puma <-->|ActiveRecord| SQLite["SQLite3 (storage/*.sqlite3)"]
    Puma -->|APIキー読込| Config["config.yml (0600 / gitignore)"]
    Puma -->|HTTPS GET /api/v2/check| AbuseIPDB["AbuseIPDB API v2"]
```

### データモデル（ER図）

```mermaid
erDiagram
    check_runs ||--o{ check_results : has_many
    check_runs {
        integer id PK
        string status "pending / running / completed / rate_limited / failed"
        string source_filename "アップロードCSVファイル名"
        integer total_rows "入力総行数"
        integer unique_ip_count "重複排除後IP数"
        integer whitelisted_count "ホワイトリスト除外件数"
        integer private_ip_count "プライベートIP除外件数"
        integer invalid_ip_count "不正IP件数"
        integer api_target_count "外部API照会対象件数"
        integer processed_count "API照会処理済み件数"
        text error_message "エラー時メッセージ"
        datetime started_at
        datetime completed_at
        datetime created_at
        datetime updated_at
    }
    check_results {
        integer id PK
        integer check_run_id FK
        string ip_address "対象IP文字列"
        integer abuse_score "0..100 または NULL"
        string status "判定ステータス"
        datetime created_at
        datetime updated_at
    }
    whitelist_entries {
        integer id PK
        string ip_or_cidr UK "単一IPまたはCIDR"
        string memo "任意メモ"
        datetime created_at
        datetime updated_at
    }
```

---

## Proposed Changes

作業は `main`（`112d6977`）から新規ブランチ `feat/rails-local-web-app` を作成して実施します。

---

### 1. Rails 8.1 基盤セットアップ & 設定

リポジトリ直下を Rails 8.1 アプリケーションとして初期化します。ローカルツールとして不要な機能（Docker/Kamal/ActionMailer/ActionMailbox/ActionText/ActiveStorage/Jbuilder）はスキップし、最小構成にします。

#### [NEW] Rails 8.1 スキャフォールドファイル群
以下のコマンド相当で生成（既存の `config.yml`, `doc/`, `sample/`, `README.md`, `abuse_check.rb` は保護）：
```bash
rails new . --name check_abuse_ip \
  --database=sqlite3 \
  --css=tailwind \
  --asset-pipeline=propshaft \
  --javascript=importmap \
  --skip-kamal --skip-docker \
  --skip-action-mailer --skip-action-mailbox \
  --skip-action-text --skip-active-storage \
  --skip-jbuilder --skip-git
```

#### [MODIFY] [.gitignore](../.gitignore)
既存の `config.yml` / `config.local.yml` の除外設定を維持しつつ、Rails 標準の除外設定（`/storage/*.sqlite3*`, `/log/*`, `/tmp/*`, `/app/assets/builds/*` 等）を統合します。

#### [MODIFY] `config/puma.rb` & `config/environments/development.rb`
単一プロセスでバックグラウンドジョブを実行し、かつ SQLite の書き込みロック競合を避けるため、以下を設定します：
- `config/puma.rb`:
  ```ruby
  plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"]
  solid_queue_mode :async if ENV["SOLID_QUEUE_IN_PUMA"]
  ```
- `config/environments/development.rb`:
  ```ruby
  config.active_job.queue_adapter = :solid_queue
  ```
- `config/cable.yml`: 同一プロセス内配信となる `async` アダプタを使用（Solid Cable の追加 DB ロックを回避）。

---

### 2. データベース & モデル層 (`db/migrate/`, `app/models/`)

#### [NEW] `db/migrate/*_create_whitelist_entries.rb`
- `ip_or_cidr:string` (`null: false`, unique index), `memo:string`

#### [NEW] `db/migrate/*_create_check_runs.rb`
- `status:string` (`null: false`, default: `"pending"`), `source_filename:string`, 各件数カウンタ（`total_rows`, `unique_ip_count`, `whitelisted_count`, `private_ip_count`, `invalid_ip_count`, `api_target_count`, `processed_count`）, `error_message:text`, `started_at:datetime`, `completed_at:datetime`

#### [NEW] `db/migrate/*_create_check_results.rb`
- `check_run` 外部キー（`on_delete: :cascade`）, `ip_address:string` (`null: false`), `abuse_score:integer`, `status:string` (`null: false`)
- インデックス: `[:check_run_id, :abuse_score]`, `[:check_run_id, :status]`

#### [NEW] `app/models/whitelist_entry.rb`
- `normalizes :ip_or_cidr, with: ->(v) { v.strip }`
- `validates :ip_or_cidr, presence: true, uniqueness: true`
- カスタムバリデーション: `IPAddr.new(ip_or_cidr)` で単一 IP / CIDR 形式を検証
- `#to_ipaddr`: `IPAddr.new(ip_or_cidr)` を返却

#### [NEW] `app/models/check_result.rb`
- 定数 `SUMMARY_STATUS_ORDER`:
  `['High Risk', 'Suspicious', 'Low Risk', 'Clean', 'Whitelisted', 'Private IP', 'Invalid IP']`
- スコープ `ordered_by_risk`:
  既存ソート仕様（スコア降順 `100..1` → `0` → `NULL` 末尾）を SQL で厳密再現：
  ```ruby
  scope :ordered_by_risk, -> {
    order(Arel.sql("CASE WHEN abuse_score IS NULL THEN 1 ELSE 0 END ASC, abuse_score DESC, id ASC"))
  }
  ```
- スコープ `by_status(status)`: ステータス絞り込み用

#### [NEW] `app/models/check_run.rb`
- `has_many :check_results, dependent: :destroy`
- ステータス定数: `pending`, `running`, `completed`, `rate_limited`, `failed`
- `#in_progress?`: `status.in?(%w[pending running])`
- `#progress_percentage`: API 照会対象件数に対する進捗率（0〜100%）
- `#status_summary`: 既存サマリ仕様と同一の順序（主要7ステータス常時表示＋エラー系ステータス動的追加）で `{ status => count }` を返却
- `#to_csv`: 既存仕様と同一の `ip_address,abuse_score,status` 形式で危険度順ソート済み CSV 文字列を生成

---

### 3. サービス層 (`app/services/`) — 既存ロジックの移植

既存の [abuse_check.rb](../abuse_check.rb) の責務を単一責任のサービスクラスへ分解・移植します。

#### [NEW] `app/services/api_key_loader.rb`
- `Rails.root.join('config.yml')` を参照
- 未存在時は既存仕様と同一テンプレートを権限 `0o600` で自動生成
- `#configured?`: 有効なキーが設定済みか判定（画面への警告表示用）
- `#load!`: キー取得（未設定・初期値時は専用例外 `MissingApiKeyError` を送出）

#### [NEW] `app/services/ip_input_parser.rb`
- CSV ファイル（`ip_address` ヘッダー必須、不正時は `InvalidInputError`）または改行区切りテキストから IP リストを抽出
- 前後空白除去・空値除外・重複排除（`uniq`）を行い、`{ total_rows:, unique_ips:, source_filename: }` を返却

#### [NEW] `app/services/ip_classifier.rb`
- 既存と完全に同一の優先順位で事前仕分け：
  1. `IPAddr.new` 失敗 → `{ abuse_score: nil, status: 'Invalid IP' }`
  2. `private? || loopback?` → `{ abuse_score: 0, status: 'Private IP' }`
  3. 登録済み `WhitelistEntry` のいずれかの `IPAddr#include?` に合致（IPv4/IPv6 混在ガード付き） → `{ abuse_score: 0, status: 'Whitelisted' }`
  4. 上記以外 → 外部 API 照会対象リストへ格納

#### [NEW] `app/services/abuse_ipdb_client.rb`
- AbuseIPDB API (v2) `GET https://api.abuseipdb.com/api/v2/check` へ照会（`maxAgeInDays: '90'`, `verbose: 'false'`, `open_timeout: 10`, `read_timeout: 10`）
- 戻り値構造体 `Result(score:, status:, rate_limited:)`
  - HTTP `200`: スコア範囲から `High Risk` (80..100) / `Suspicious` (20..79) / `Low Risk` (1..19) / `Clean` (0) / `Unknown` を判定
  - HTTP `429`: `rate_limited: true`, `status: 'API Error (Rate Limit)'`, `score: nil`
  - その他エラー・例外: `status: 'API Error'`, `score: nil`

#### [NEW] `app/services/whitelist_csv_importer.rb`
- 既存 `whitelist.csv`（`ip_or_cidr` ヘッダー）を読み込み、`WhitelistEntry` へ一括登録
- 無効な IP/CIDR や既存重複エントリはスキップし、結果サマリ（`added`, `skipped_duplicate`, `skipped_invalid`）を返却

---

### 4. 非同期ジョブ (`app/jobs/`)

#### [NEW] `app/jobs/ip_check_job.rb`
- 引数: `check_run_id`, `target_ips`
- 処理フロー:
  1. `CheckRun` を `running`（`started_at: Time.current`）に更新し、Turbo Stream で進捗エリアを配信
  2. `target_ips` を順次 `AbuseIpdbClient` で照会（リクエスト間隔 `sleep 0.2`、テスト環境では 0 に設定可能）
  3. 各 IP の `CheckResult` を保存し、`processed_count` をインクリメントして進捗バーを Turbo Stream 配信
  4. `rate_limited: true` を検知したら、当該 IP と残りの未照会 IP に `API Error (Rate Limit)` を保存して `status: 'rate_limited'` で完了
  5. 全件完了したら `status: 'completed'`, `completed_at: Time.current` を保存し、最終結果・サマリエリアを Turbo Stream で更新

---

### 5. コントローラ・ルーティング・ビュー (`app/controllers/`, `app/views/`, `config/routes.rb`)

#### [NEW] `config/routes.rb`
```ruby
Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "check_runs#new"

  resources :check_runs, only: %i[index new create show destroy] do
    member do
      get :export
    end
  end

  resources :whitelist_entries, only: %i[index create destroy] do
    collection do
      post :import
    end
  end
end
```

#### [NEW] `app/controllers/check_runs_controller.rb`
- `new`: 新規チェック画面（CSV アップロード / テキスト貼り付け、登録済みホワイトリスト件数、直近5件の履歴、API キー未設定時の警告表示）
- `create`: `ApiKeyLoader` 確認 → `IpInputParser` パース → `IpClassifier` 仕分け → `CheckRun` と事前仕分け済み `CheckResult` をトランザクションで保存 → API 照会対象が 1 件以上あれば `IpCheckJob.perform_later`（0 件なら即時 `completed`）→ `check_run_path` へリダイレクト
- `index`: 実行履歴一覧（最新順、各件数・ステータス表示）
- `show`: 判定結果詳細（`turbo_stream_from @check_run` によるリアルタイム進捗表示、ステータス別サマリカード、ステータス絞り込みタブ、危険度順ソート済みテーブル）
- `export`: `send_data @check_run.to_csv, filename: "abuse_check_result_#{timestamp}.csv", type: "text/csv; charset=utf-8"`
- `destroy`: 履歴削除

#### [NEW] `app/controllers/whitelist_entries_controller.rb`
- `index`: 登録済みホワイトリスト一覧、単一追加フォーム、`whitelist.csv` 一括インポートフォーム
- `create`: 単一 IP / CIDR 登録
- `destroy`: 削除
- `import`: `WhitelistCsvImporter` 経由で一括インポートし、追加・スキップ件数をフラッシュ通知

#### [NEW] `app/views/` (ERB + Tailwind CSS + Turbo)
- `layouts/application.html.erb`: シンプルなヘッダーナビゲーション（新規チェック / 実行履歴 / ホワイトリスト）、フラッシュメッセージ、API キー未設定バナー
- `check_runs/`: `new.html.erb`, `index.html.erb`, `show.html.erb`, `_progress.html.erb`, `_results_section.html.erb`
- `whitelist_entries/`: `index.html.erb`

---

### 6. macOS ローカル起動ランチャー & ドキュメント

#### [NEW] `start_app.command`（実行権限 `chmod +x` 付与）
Finder からのダブルクリックで利用時のみ起動できるよう、以下を実行するシェルスクリプトを作成します：
1. スクリプト配置ディレクトリへ `cd`
2. Homebrew / `rbenv` の PATH と初期化（`eval "$(rbenv init -)"`）を明示ロード
3. 初回・更新時の安全策として `bin/rails db:prepare` および `bin/rails tailwindcss:build`（ビルド済みファイル未存在時）を実行
4. `127.0.0.1` の空きポート（デフォルト `3000`、使用中なら `3001` 以降）を選択
5. バックグラウンドで `/up` 応答を待機し、起動完了後に `open "http://127.0.0.1:${PORT}"` でブラウザを自動オープン
6. `SOLID_QUEUE_IN_PUMA=true bundle exec rails server -b 127.0.0.1 -p "${PORT}"` を起動（終了はウィンドウを閉じるか `Ctrl+C`）

#### [MODIFY] [README.md](../README.md) & [abuseipdb_ip_check_specification.md](../doc/abuseipdb_ip_check_specification.md)
- Rails ローカル Web アプリ版のセットアップ手順、起動方法（`start_app.command` / `bin/dev`）、画面機能、DB 仕様を追記・更新します。

---

## Verification Plan

### Automated Tests
Rails 標準の Minitest（`bin/rails test`）で全レイヤーを自動検証します。

```bash
bin/rails test
```

テスト対象と確認観点：
- **Model tests**:
  - `WhitelistEntryTest`: IPv4 / IPv6 / CIDR の登録可否、重複エラー、不正形式エラー、前後空白の正規化
  - `CheckResultTest`: `ordered_by_risk` が `100 → 1 → 0 → NULL` 順で返ること
  - `CheckRunTest`: `status_summary` の出力順と0件常時表示・エラー動的追加、`to_csv` が既存 `ip_address,abuse_score,status` 仕様と完全一致すること
- **Service tests**:
  - `ApiKeyLoaderTest`: 未存在時のテンプレート自動生成＆権限 `0600`、初期値／空値のエラー、正常キー読み込み
  - `IpInputParserTest`: `sample/target_ips.csv` 読み込み、ヘッダー欠損エラー、空白除去・重複排除・総行数カウント、テキスト入力対応
  - `IpClassifierTest`: `Invalid IP` > `Private IP` > `Whitelisted` > API照会対象の優先順位、IPv4/IPv6 混在時の安全性
  - `AbuseIpdbClientTest`: HTTP スタブを用いて `200`（High Risk / Suspicious / Low Risk / Clean）、`429`（Rate Limit）、`500`（API Error）、ネットワーク例外を検証
  - `WhitelistCsvImporterTest`: `sample/whitelist.csv` インポート、重複・不正行のスキップ件数検証
- **Job tests**:
  - `IpCheckJobTest`: 正常完了時のステータス・件数更新、HTTP 429 到達時の `rate_limited` 遷移と未照会 IP の記録
- **Integration (Controller) tests**:
  - `WhitelistEntriesControllerTest`: 一覧・追加・削除・CSV インポート
  - `CheckRunsControllerTest`: `sample/target_ips.csv` アップロードによる実行作成、詳細表示・ステータス絞り込み、CSV ダウンロード内容検証、実行履歴一覧・削除

### Manual Verification
1. **ワンクリック起動 & セキュリティ確認**:
   - `start_app.command` を実行し、`127.0.0.1` にバインドされてブラウザが自動で開くことを確認（外部インターフェースへ露出していないことも確認）。
2. **ホワイトリスト永続化確認**:
   - 画面から `sample/whitelist.csv` をインポートし、さらに単一 IP/CIDR の追加・削除を行い、サーバー再起動後も SQLite に保持されていることを確認。
3. **チェック実行・リアルタイム進捗・履歴確認**:
   - `sample/target_ips.csv` をアップロードしてチェック実行し、進捗表示 → サマリ表示 → 危険度順ソート → ステータス絞り込み → CSV ダウンロードを確認。
   - サーバーを再起動した後も「実行履歴」一覧から過去の結果を再表示・CSV ダウンロードできることを確認。
