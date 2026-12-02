#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$APP_DIR"

# Finder からのダブルクリック起動時にも rbenv / Homebrew を確実に読み込む
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.rbenv/shims:$HOME/.rbenv/bin:$PATH"
if command -v rbenv >/dev/null 2>&1; then
  eval "$(rbenv init - bash)"
fi

echo "========================================"
echo "  check_abuse_ip (ローカルWebアプリ)"
echo "========================================"
echo "Ruby: $(ruby -v)"

# 空きポートの決定 (3000 から探索)
PORT="${PORT:-3000}"
while lsof -iTCP:"$PORT" -sTCP:LISTEN -P -n >/dev/null 2>&1; do
  PORT=$((PORT + 1))
done

URL="http://127.0.0.1:${PORT}"

echo "[1/3] データベースを準備しています..."
bundle exec rails db:prepare

if [ ! -f "app/assets/builds/tailwind.css" ]; then
  echo "[2/3] スタイルシートをビルドしています..."
  bundle exec rails tailwindcss:build
else
  echo "[2/3] スタイルシート準備済み"
fi

# サーバー起動完了を待ってデフォルトブラウザを自動で開く
(
  for _ in $(seq 1 60); do
    if curl -fsS "${URL}/up" >/dev/null 2>&1; then
      open "${URL}" >/dev/null 2>&1 || true
      exit 0
    fi
    sleep 0.5
  done
) &

echo "[3/3] ローカルサーバーを起動します: ${URL}"
echo "終了するには Ctrl+C を押すか、このウィンドウを閉じてください。"
echo ""

export SOLID_QUEUE_IN_PUMA=true
exec bundle exec rails server -b 127.0.0.1 -p "${PORT}"
