# アーキテクチャ・測定仕様

[README に戻る](../README.md)

## 1. 構成

```mermaid
flowchart TD
  A[Bash launcher] --> B[Python curses TUI]
  B --> C[Isolated measurement worker]
  C --> D[Playwright driver]
  D --> E[Headless Chromium]
  E --> F[Meter.net page / official JavaScript]
  F <-->|WSS RTT| G[Worldwide measurement servers]
  C -->|Atomic JSON snapshot| B
  C --> H[Diagnostic log]
  B -->|S key| I[CSV file]
```

Bash のヒアドキュメントで Python を実行する単一ファイル構成。TUI は `/dev/tty` を利用してキー入力を受け取る。Linux の multiprocessing `fork` と `setsid()` により測定ワーカーを分離し、Playwright をワーカー内で起動する。各測定のブラウザは新規起動し、ブラウザの標準出力・標準エラーは指定ログへ追記する。

ワーカーは一時 JSON を作成し `os.replace` によってスナップショットを更新する。TUI は更新時刻を確認して表示に反映する。測定終了時のスナップショットはブラウザ終了前に発行し、終了処理の例外による結果の上書きを防ぐ。停止・異常終了・長時間のハングに対して watchdog とプロセスグループへの終了シグナルを用いる。ただし OS や Chromium の挙動によって子プロセスが完全に回収されない可能性はある。

## 2. 測定の定義

測定処理は本クライアントではなく公式ページ内の JavaScript が実行する。2026 年 12 月の開発時に確認した構成は WSS の `/wsping` への接続と 10 回のメッセージ往復計測。代表的なポートは 443 / 8443 / 8843。接続確立後のメッセージ応答時間であり、TLS ハンドシェイクや TCP 接続確立時間そのものではない。ICMP RTT と同じ値になるとは限らない。

測定先の数・同時実行数・タイムアウト等のサイト内部仕様は変わり得るため、クライアントは固定のサーバー一覧を持たない。開発時のユーザー環境では 123 拠点 × 10 サンプルの測定が確認されているが、現在・将来のサーバー数を保証しない。

## 3. DOM と内部状態

| 参照 | 用途 |
| --- | --- |
| `#ping_test_btn` | 測定開始 |
| `#content-detailed` | 詳細結果テーブル |
| `p_value_<index>_min` | 行のサーバーインデックス |
| `stVars.servers` | 測定先メタデータ |
| `hostname`, `port_https` | 接続先ホスト・ポート |
| `stVars.wpt_inprogress` | 測定中フラグ |
| `stVars.wpt_test_counter` | サイトの測定カウンター |
| `stVars.wpt_counter`, `wpt_simul` | 開始済み数・稼働中数 |
| `stVars.wpt_pingtest` | 個々のテスト状態 |

公式サイトが動的にテーブルのヘッダーを削除するケースに対応するため、固定ヘッダー名ではなくテーブル ID とセル ID の形式で識別する。サイト内部の非公開インターフェースへの依存であり、公式 API ではない。

## 4. ステータス

| TUI 全体 | 意味 |
| --- | --- |
| LOADING | Chromium / ページ読み込み、一覧待ち |
| RUNNING | 測定中 |
| DONE | サイトの測定終了を検出 |
| TIMEOUT | 指定時間内に測定終了を検出できない |
| STOPPED | ユーザーによる中止 |
| ERROR | ワーカー・ドライバー等の異常 |
| DEMO | オフライン再生中 |

行の状態は WAIT / RUN / OK / PART / FAIL / SKIP（未開始、実行中、成功、部分取得、取得失敗、中止による未測定）。サイト完了時に結果不足の行があれば PART または FAIL として扱う。起動やワーカー強制終了などで結果行自体が存在しない場合もある。

## 5. CSV スキーマ

| 列 | 意味 |
| --- | --- |
| id | サイトの行番号（例 `#1`） |
| location | 国・都市 |
| gps | サイト提供座標 |
| distance | サイト提供距離 |
| hosting | 提供事業者 |
| min_ms, avg_ms, max_ms | RTT（ms、取得不能時空欄） |
| values_ms | 個々の RTT のカンマ区切り文字列 |
| status | 行ステータス（TUI と CLI は表記が異なる） |
| host, port | サイト提供の接続先 |
| sample_count | 有効サンプル数 |

TUI は UTF-8 の CSV を `world-ping-YYYYMMDD-HHMMSS-ffffff.csv` として保存する。CLI は `table` / `csv` / `tsv` / `json` を出力し、JSON の場合は実行時のメタデータも付加する。測定先 ID はサイトの並び順に依存するため、長期比較には host / port なども合わせて確認すること。

## 6. 制約とプライバシー

ブラウザは `--no-proxy-server` を指定して起動する。プロキシ経由の利用やアドレスファミリーの強制は未実装。サイト・外部測定先には送信元 IP が見える。CLI 診断 HTML やスクリーンショットには IP、位置の推定情報、その他サイト表示情報が含まれる可能性があるため、公開前に確認・マスキングすること。オフライン再生は信頼できる HTML のみを対象とし、汎用の不正 HTML サンドボックスとして使用しない。
