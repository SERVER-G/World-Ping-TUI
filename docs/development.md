# 開発・検証

[README に戻る](../README.md)

## ファイル構成

```text
world-ping-tui/
├── world-ping-tui.sh     # メイン TUI（v3 ベース）
├── world-ping-test.sh    # 非対話 CLI（v3 ベース）
├── requirements.txt
├── README.md
├── README.en.md
├── CHANGELOG.md
├── docs/
├── tests/
│   ├── smoke.sh
│   └── fixtures/
│       ├── demo.html
│       └── tables.json
├── .github/workflows/ci.yml
├── .gitignore
└── .gitattributes
```

## テスト

```bash
bash tests/smoke.sh
```

ネットワーク接続や Chromium を必要としないチェック：Bash 構文、両スクリプトのセルフテスト、架空の 6 行の復元、JSON 構造、ヘルプ表示。GitHub Actions で Python 3.9 / 3.11 / 3.13 の実行を設定している（GitHub 上の CI 実行は公開後に確認すること）。

実ブラウザを用いたオフライン TUI 確認：

```bash
./world-ping-tui.sh --demo-html tests/fixtures/demo.html --output-dir results
```

1. DONE まで測定結果が更新されることを確認。
2. S で 6 行の CSV を保存する。
3. R で再測定し、再び DONE になることを確認する。
4. S で新しい CSV が保存されることを確認する。
5. Tab、ソート、スクロール、リサイズ、Q などを必要に応じて確認する。

## 公開用パッケージ作成時の実績

- Python 3.13.5 のオフライン smoke test 成功。
- システム Chromium と疑似 TTY で架空の 6 拠点を 2 回再生し、各回の CSV 保存・再測定・正常終了を確認。
- CSV 保存先の変数がワーカーのスナップショットパスを上書きする不具合を修正。
- 今回のパッケージでの新規オンライン測定および AUTO の長時間連続運転は未検証。

テストデータは本プロジェクト用に作った架空のデータで、Meter.net のページソースやユーザーの測定ログを含まない。サイト依存の解析コードを変更した場合は、公開可能な架空 fixture を更新し、必要に応じて実際の測定も少数回実施する。
