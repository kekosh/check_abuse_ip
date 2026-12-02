# check_abuse_ip

AbuseIPDB API (v2) を活用して、IPアドレス一覧の悪意スコア（`abuseConfidenceScore`）を自動照会・判定し、危険度順に表示・保存・CSV出力できる **ローカル完結型 Rails Web アプリケーション**（および既存 CLI スクリプト）です。

外部サーバーや外部DBは一切不要で、`127.0.0.1`（自分のPC内のみ）とローカルの **SQLite3** で完結して動作します。

---

## 主な機能・特徴

* **ホワイトリストの永続管理（SQLite）**
  * 自社固定IPやVPNのCIDR範囲（`/24` 等）をWeb画面から追加・削除・メモ管理・CSV一括インポートできます。
  * 一度登録しておけば、次回以降のチェック時に自動でAPI照会対象から除外されます。
* **ワンクリック起動（macOS）**
  * `start_app.command` をダブルクリックするだけでローカルサーバーが起動し、自動でブラウザが開きます。利用終了時はウィンドウを閉じるだけで停止します。
* **実行履歴の自動保存 & CSVダウンロード**
  * 実行ごとの日時・ステータス別サマリ・全IPの判定結果を SQLite に保存。過去履歴の再閲覧、ステータス絞り込み、危険度順ソート済み CSV の再ダウンロードが可能です。
* **APIクォータ保護 & 非同期進捗表示**
  * 重複排除・プライベート/ループバックIP除外・ホワイトリスト除外を自動実施。
  * Solid Queue + Turbo Streams により、バックグラウンド照会中の進捗バーをリアルタイム表示します。
* **安全なAPIキー管理**
  * 設定ファイル `config.yml` は `.gitignore` によりGit管理外となります（権限 `0600`）。

---

## 必要要件

* **Ruby 4.0**（`.ruby-version`: `4.0.9`）
* **Rails 8.1** / **SQLite3**（外部DBサーバー・Redis 不要）
* [AbuseIPDB](https://www.abuseipdb.com/) のアカウントおよびAPIキー

---

## セットアップ & 利用方法（ローカルWebアプリ）

### 1. 初期セットアップ（初回のみ）

```bash
bundle install
bin/rails db:prepare
bin/rails tailwindcss:build
```

### 2. APIキーの設定

プロジェクト直下に `config.yml` を配置し、AbuseIPDB の APIキーを設定します（権限 `0600` 推奨）。

```yaml
# config.yml
api_key: "YOUR_ABUSEIPDB_API_KEY_HERE"
```

### 3. アプリの起動（利用時のみ）

#### 方法A: macOS ダブルクリック起動（推奨）
Finder から **`start_app.command`** をダブルクリックします。
ローカルサーバー（`http://127.0.0.1:3000`）が起動し、自動でブラウザが開きます。

#### 方法B: コマンドライン起動
```bash
./start_app.command
```
または開発モード（Tailwind 自動監視付き）:
```bash
bin/dev
```

### 4. 基本操作

1. **ホワイトリスト登録（初回・変更時）**
   * 上部メニューの「ホワイトリスト」から単一IP / CIDR を登録、または `sample/whitelist.csv` 形式の CSV を一括インポートします。
2. **IPチェックの実行**
   * 「新規チェック」画面で `target_ips.csv`（`ip_address` カラム必須）をアップロード、またはテキストエリアにIPを改行区切りで貼り付けて「チェックを実行する」をクリックします。
3. **結果確認・履歴閲覧・CSV出力**
   * リアルタイムに進捗が更新され、完了後にステータス別サマリと危険度順の判定結果が表示されます。
   * 過去の結果は「実行履歴」からいつでも再確認・CSVダウンロード（`ip_address,abuse_score,status` 形式）ができます。

---

## ステータス（`status`）一覧

| ステータス (`status`) | スコア範囲 (`abuse_score`) | 内容 |
| :--- | :--- | :--- |
| **`High Risk`** | 80% 〜 100% | 極めて危険（即時ブロック推奨） |
| **`Suspicious`** | 20% 〜 79% | 要警戒・不審なアクティビティあり |
| **`Low Risk`** | 1% 〜 19% | 低リスク（軽微な過去報告など） |
| **`Clean`** | 0% | 悪意報告なし（正常） |
| **`Whitelisted`** | 0% | ホワイトリストに合致（API消費なし） |
| **`Private IP`** | 0% | プライベート/ループバックIP（API消費なし） |
| **`Invalid IP`** | *(空欄)* | IPアドレス形式エラー（API消費なし） |
| **`API Error`** | *(空欄)* | 通信エラーまたはHTTPエラー |
| **`API Error (Rate Limit)`** | *(空欄)* | AbuseIPDB API レートリミット到達により中断 |

---

## テストの実行

```bash
bin/rails test
```

---

## 既存 CLI 版（`abuse_check.rb`）について

従来のスタンドアロン CLI スクリプト [abuse_check.rb](abuse_check.rb) もそのまま残置しているため、ターミナルからの単発実行も引き続き利用できます。

```bash
ruby abuse_check.rb
```
