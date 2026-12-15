# Changelog

## 3.1.0 (Portable offline bundle)

- Releases に Linux x86_64 向けの完全オフライン tarball を追加。Python 3.12(python-build-standalone)、Playwright、Chromium(本体と headless shell)を同梱し、venv や Playwright のインストールなしで実行可能。
- `run-tui.sh` / `run-cli.sh` ランチャーと `--doctor` 環境診断コマンドを同梱。
- Chromium の BSD-3 LICENSE(同梱バージョンと一致)、headless shell のライセンス、Python(PSF)、Playwright(Apache-2.0)など全同梱ライブラリのライセンス表記を `THIRD-PARTY-NOTICES/` に収録。Chromium の全サードパーティ表記は同梱ブラウザ内蔵の chrome://credits で確認可能。
- タグ push でビルド・オフライン検証・リリース公開を自動化する GitHub Actions ワークフローを追加。

## 3.0.1 (GitHub packaging)

- TUI v3 を公開用 `world-ping-tui.sh` として整理。
- CSV 保存後に状態スナップショットのパスが上書きされる不具合を修正。
- 非対話型 CLI v3、日英 README、利用・設計・障害対応・公開手順を追加。
- 架空のオフライン fixture、smoke test、GitHub Actions 設定を追加。
- 実サイトの保存 HTML と実測ログは配布対象から除外。

## 3.0 (TUI)

- 測定プロセスの分離、診断ログ、watchdog、自動測定失敗時の再試行。
- 測定結果をドライバー終了時の例外から保護。

## 2.0 (TUI)

- Unicode / ASCII 罫線、RTT 背景色、グリッド、詳細枠、コンパクトなレイアウト。

## 1.0 (TUI)

- 公式ページ測定のリアルタイム表示、操作キー、CSV 保存、自動再測定。

バージョン番号は今回の公開用パッケージで整理したもので、過去の GitHub リリースが存在することを示すものではない。
