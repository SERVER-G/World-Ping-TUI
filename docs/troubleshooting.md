# トラブルシューティング

[README に戻る](../README.md)

| 症状 | 確認事項・対処 |
| --- | --- |
| `No module named playwright` | 仮想環境を有効化して `python -m pip install -r requirements.txt` |
| `Executable doesn't exist` | `python -m playwright install --with-deps chromium` |
| `Connection closed while reading from the driver` | ログ、OOM、Chromium の依存ライブラリを確認。AUTO では次の測定を再試行する設計 |
| `No server rows obtained` / 一覧が空 | サイトの DOM 変更、DNS、接続制限、測定開始状態を確認 |
| `TUI needs an interactive terminal` | SSH の TTY 割当てなどを確認。出力リダイレクトには CLI 版を利用 |
| 罫線が文字化け | UTF-8 ロケールまたは `--ascii` |
| 画面が小さい | 最小 48 × 18。端末を拡大するか詳細モードを使用 |
| `Permission denied` | `chmod +x`、保存先・ログの権限を確認 |

## ログ確認

```bash
./world-ping-tui.sh --interval 60 --log logs/world-ping.log
# 別の端末から
 tail -f logs/world-ping.log
```

コンテナで Chromium が落ちる場合は、メモリ・PID・共有メモリ等の制限やカーネルログを確認する。

```bash
free -h
df -h /dev/shm
ps -eo pid,ppid,pgid,stat,comm | grep -E 'chromium|chrome|node'
# ホストまたは権限のある環境で
journalctl -k --since '-10 minutes' | grep -Ei 'oom|out of memory|killed process'
```

原因を断定せずログと照合する。セキュリティ設定や TLS 検証を安易に無効化しない。

## ネットワーク確認

```bash
getent ahosts www.meter.net
curl -IL --max-time 15 https://www.meter.net/tools/world-ping-test/
```

HTTP 200 はページ取得の成功であり、外部測定サーバーへの WSS 接続成功を保証しない。選択サーバーの接続先とポートを確認し、ファイアウォールや IPv4/IPv6 の疎通を調べる。サイト提供の測定先は固定ではない。

## 詳細診断（非対話型 CLI）

```bash
./world-ping-test.sh --timeout 300 --debug-dir meter-ping-debug \
  --endpoints servers.json --format csv > result.csv
```

未完了時には取得可能な範囲で `events.log`, `page.html`, `body.txt`, `tables.json`, `endpoints.json`, `page.png` を診断ディレクトリに保存する。ブラウザ起動前の失敗等では生成されないこともある。保存済み結果は以下で復元できる。

```bash
./world-ping-test.sh --from-tables meter-ping-debug/tables.json --format csv
```

GitHub Issue には OS / Python / Playwright のバージョン、実行コマンド、再現手順、関連ログ（機密情報を削除済み）を記載する。取得ページそのものや送信元 IP を含むファイルは不用意に添付しない。
