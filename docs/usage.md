# 利用ガイド

[README に戻る](../README.md)

## 1. 動作要件

- Linux / Bash / Python 3.9 以上（3.11 以上推奨）。Playwright と Chromium の動作要件も満たすこと。
- Python の標準ライブラリ `curses` と対話型 TTY（最小 48 列 × 18 行）。
- UTF-8 ロケール推奨。ASCII 罫線でも使用可能。
- 測定時は Meter.net およびサイトが選択する外部測定サーバーへの DNS・HTTPS・WSS 接続が必要。

## 2. インストール

リポジトリのルートで以下を実行する。

```bash
sudo apt update
sudo apt install -y python3 python3-venv
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python -m playwright install --with-deps chromium
chmod +x world-ping-tui.sh world-ping-test.sh
```

既存の仮想環境は `source ~/meter-ping-env/bin/activate` で利用できる。`PYTHON` 環境変数で Python の実行ファイルを指定することもできる。

```bash
PYTHON="$HOME/meter-ping-env/bin/python" ./world-ping-tui.sh
```

システムの Chromium を利用する場合（互換性は環境依存）：

```bash
./world-ping-tui.sh --browser-executable /usr/bin/chromium
```

## 3. TUI

```bash
./world-ping-tui.sh
./world-ping-tui.sh --interval 60 --output-dir results --log logs/tui.log
```

起動時に測定開始。終了しても結果は画面に残る。`r` で再測定。`x` で中止 / 自動再測定停止。`s` は表示中の全取得行を CSV に保存する（画面上の可視範囲だけではない）。保存は手動であり、自動再測定だけではファイルは生成されない。

| オプション | 既定値 | 内容 |
| --- | --- | --- |
| `--timeout` | 300 | 測定開始後の制限時間（秒、10 以上） |
| `--refresh` | 0.25 | 測定状態の取得間隔（0.1〜5 秒） |
| `--interval` | 0 | 測定完了から次回開始までの待機（秒、0 または 30 以上） |
| `--output-dir` | `.` | CSV 保存先 |
| `--log` | `world-ping-tui.log` | 診断ログ（追記） |
| `--browser-executable` | 自動 | Chromium 実行ファイル |
| `--ascii` | 無効 | ASCII 罫線を使用 |
| `--demo-html` | なし | 保存済み HTML からオフライン再生 |
| `--self-test` | 無効 | パーサー・色判定の簡易テスト |
| `--help` | — | ヘルプ |

### 表示の意味

`Complete` は OK / PART / FAIL の行数。`OK` は 10 サンプル以上かつ最小・平均・最大値を取得した行数。`Active` はサイトの同時測定数。進捗バーとパーセントは完了行数を基準にし、サンプル数は別表示する。`DONE` はサイトの完了通知を検出したことを示し、必ずしも全行の OK を意味しない。

`SINGLE` は単発、`AUTO` は自動再測定、`PAUSED` は自動再測定を一時停止した状態。`--interval 60` は終了後の待ち時間であり、測定に約 73 秒かかる場合は次回開始まで概ね 133 秒となる。ワーカー終了処理が長引く場合はさらに遅れることがある。

色分け：100 ms 未満は緑、100〜250 ms は黄、250 ms 超は赤。未測定は `--`。これは目安であり、地理的距離やサービス要件とは別に判断する。

操作キーは [README](../README.md#操作) を参照。

## 4. 非対話型 CLI

```bash
./world-ping-test.sh --timeout 300 --format table
./world-ping-test.sh --timeout 300 --format csv --sort site > result.csv
./world-ping-test.sh --format json --endpoints servers.json > result.json
./world-ping-test.sh --from-tables tests/fixtures/tables.json --format csv
```

| オプション | 既定値 | 内容 |
| --- | --- | --- |
| `--format` | table | table / csv / tsv / json |
| `--sort` | min | min / site |
| `--timeout` | 180 | 測定の最大待ち時間（10 秒以上） |
| `--settle` | 25 | サイト状態が取得できない場合の更新停止判定（2 秒以上） |
| `--endpoints FILE` | なし | 観測した WebSocket origin・フレーム数の JSON 出力 |
| `--debug-dir` | meter-ping-debug | 未完了時の診断保存先 |
| `--browser-executable` | 自動 | Chromium パス |
| `--headed` | 無効 | GUI ありの Chromium（ディスプレイが必要） |
| `--from-tables FILE` | なし | 過去の tables.json から復元（ネットワーク不要） |
| `--self-test` | 無効 | オフラインテスト |

終了コードは 0（完了）、1（エラーまたは有効な結果なし）、2（部分結果・未完了、または引数エラー）。標準出力に結果、標準エラー出力に進捗・診断を出力する。`--from-tables` ではホスト名等の列が元データに存在しない場合は空欄になる。

## 5. 運用上の注意

自動測定は必要な頻度に絞る。複数拠点での同時・高頻度測定はサービスに負荷をかけるため避ける。VRF や送信元選択、IPv4 / IPv6 の強制は本ツールには実装されていない。外部の Linux ネットワーク設定で分離する場合は Chromium と DNS の経路も検証すること。
