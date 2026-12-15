# World Ping TUI

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Platform](https://img.shields.io/badge/Platform-Linux-blue)
![Python](https://img.shields.io/badge/Python-3.9%2B-3776AB)
![GitHub Release](https://img.shields.io/github/v/release/SERVER-G/World-Ping-TUI)
[![CI](https://github.com/SERVER-G/World-Ping-TUI/actions/workflows/ci.yml/badge.svg)](https://github.com/SERVER-G/World-Ping-TUI/actions/workflows/ci.yml)

[English](README.en.md) · [利用ガイド](docs/usage.md) · [技術仕様](docs/architecture.md) · [トラブルシューティング](docs/troubleshooting.md)

Meter.net の [World Ping Test](https://www.meter.net/tools/world-ping-test/) を Linux のターミナルから実行する、htop / btop 風の非公式 TUI クライアントです。
ヘッドレス Chromium で公式ページの測定処理を実行し、世界各地の測定先への WebSocket RTT をリアルタイムに表示します。GUI や X Server は不要です。

> Meter.net の公式製品ではありません。測定値は ICMP Ping ではなく、WebSocket メッセージの往復時間です。利用可能な測定先はサイトの状態によって変わります。

## Preview

```text
┌─ WORLD PING TEST / Meter.net ────────────────────────────────────────────┐
│ DONE  |  Run #1                                         72.7s  |  SINGLE │
│ Complete 123/123   OK 123   Fail/Partial 0   Active 0                      │
│ ████████████████████████████████ 1230/1230 samples  100%                   │
│ GRID  |  Sort: site  |  Site finished                                     │
├─────────────────────────────────────┬────────────────────────────────────┤
│  RTT  LOCATION                 N/10 │  RTT  LOCATION                N/10 │
├─────────────────────────────────────┼────────────────────────────────────┤
│    3 >JP: Tokyo               10/10 │  112  JP: Tokyo              10/10 │
│   12  JP: Osaka               10/10 │   36  KR: Seoul              10/10 │
│   47  HK: Kwai Chung          10/10 │   57  HK: Hong Kong          10/10 │
│   …                                 │   …                                │
└─────────────────────────────────────┴────────────────────────────────────┘
┌─ SELECTED  1/123 ─────────────────────────────────────────────────────────┐
│ #1 Japan (JP) / Tokyo | Linode                                            │
│ Host: jp-tk2.metercdn.net:8443  |  Min/Avg/Max: 3/10/18 ms                 │
│ Samples (10/10): 3,11,18,15,11,11,3,12,3,13                               │
└───────────────────────────────────────────────────────────────────────────┘
Tab View | o Sort | r Restart | x Stop | s CSV | q Quit
```

表示例（測定結果の一部を省略）。実際の端末では RTT を色分けし、端末サイズに応じて表示を調整します。

## 特徴

- 公式サイトの WebSocket 測定処理を使用し、測定先一覧を自動取得。
- 10 サンプルの RTT、最小・平均・最大値、測定進捗をリアルタイム表示。
- グリッド / 詳細表示、スクロール、ソート、選択先のホスト名・ポート表示。
- Unicode 罫線、RTT の背景色、ASCII 表示への切り替え。
- 単発測定と自動再測定。測定ごとに独立プロセスを使用し、ドライバー異常時も TUI を維持。
- CSV 保存、診断ログ、オフライン再生。非対話型 CLI も同梱。

## ポータブル版(実行ファイル単体)

Python や venv のセットアップが不要な完全オフライン版を Releases で配布しています。展開して実行するだけです。

```bash
tar xzf world-ping-tui-v3.1.0-linux-x86_64.tar.gz
cd world-ping-tui
./run-tui.sh
```

- 同梱物: Python 3.12、Playwright、Chromium(セットアップにネットワーク不要)
- 動作要件: Linux x86_64、glibc 2.17 以上。最小構成のディストリビューションでは `./run-tui.sh --doctor` で不足ライブラリを診断できます。
- 詳細は[ポータブル版ガイド](build/README-bin.md)を参照してください。

## Quick start

Linux (Ubuntu / Debian 系を想定)、Python 3.9 以上（3.11 以上推奨）、Bash、curses 対応の端末が必要です。Playwright が対応する OS / CPU アーキテクチャを使用してください。

```bash
sudo apt update
sudo apt install -y python3 python3-venv

# リポジトリのルートで実行
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python -m playwright install --with-deps chromium
chmod +x world-ping-tui.sh world-ping-test.sh

./world-ping-tui.sh
```

すでに Playwright と Chromium をセットアップ済みの場合、その仮想環境を利用できます。

```bash
source ~/meter-ping-env/bin/activate
./world-ping-tui.sh --interval 60
```

`--interval 60` は測定終了後 60 秒待って次の測定を開始する設定です。60 秒ごとに必ず開始する固定周期ではありません。
間隔は 0（単発）または 30 秒以上を指定できます。公共の測定設備のため、必要な頻度でのみ使用してください。

## 操作

| キー | 操作 |
| --- | --- |
| 矢印 / PageUp / PageDown | 選択・スクロール |
| Home / End | 先頭・末尾 |
| Tab | グリッド / 詳細 |
| O | サイト順 → Min → Avg → Max → 都市順 |
| R | 再測定（AUTO の再開も兼ねる） |
| X | 中止 / AUTO 一時停止 |
| S | 現在の結果を CSV 保存 |
| Q / Esc | 終了 |

英字キーは大文字・小文字の双方に対応します。右上の `SINGLE` は単発、`AUTO` は自動再測定、`PAUSED` は自動再測定停止を意味します。

## CLI / 自動化

TUI を介さずファイルに結果を保存する場合は、同梱の非対話型 CLI を利用します。

```bash
./world-ping-test.sh --timeout 300 --format csv > results.csv
./world-ping-test.sh --format json --endpoints servers.json > results.json
```

TUI の標準出力は端末描画用です。リダイレクトせず、`S` で保存してください。

## Offline test

```bash
bash tests/smoke.sh
./world-ping-tui.sh --demo-html tests/fixtures/demo.html
```

デモの 6 拠点は架空のテストデータです。デモでは外部測定を行いません。実サイトの保存済み HTML も信頼できる自分のファイルに限って指定できます。
デモ時はサイト内部のサーバー一覧を読み込まないため、ホスト名・ポートは取得できません。

## Documentation

- [インストール・操作・オプション](docs/usage.md)
- [アーキテクチャ・測定仕様・出力形式](docs/architecture.md)
- [トラブルシューティング](docs/troubleshooting.md)
- [開発・検証](docs/development.md)
- [変更履歴](CHANGELOG.md)
- [GitHub 公開手順](docs/publishing.md)

## Notes

サイト内部の DOM / JavaScript 変数に依存するため、Meter.net の仕様変更で動作しなくなることがあります。
測定先の国・都市・座標はサイト提供情報であり、実際の物理位置や IP の経路を独立に検証するものではありません。
アクセス先には測定元の IP アドレスが通知されます。ログ・CSV・診断 HTML は公開前に確認してください。

## ライセンス

本プロジェクトは [MIT License](LICENSE) の下で公開されています。

Copyright (c) 2026 SERVER-G Group

## 免責事項

本プロジェクトは Meter.net World Ping Test の非公式クライアントです。
Meter.net の運営元との提携・承認・スポンサー関係はありません。

MIT License は、本リポジトリのオリジナルのソースコードおよび
ドキュメントに適用されます。
Meter.net のサービス、Webサイトのコンテンツ、商標、
測定サーバーなどには適用されません。

利用者は Meter.net の利用条件を遵守し、
測定サーバーに過度な負荷を与えないようにしてください。
