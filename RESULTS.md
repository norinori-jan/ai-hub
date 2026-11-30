# 通信なし検索の動作確認

日付: 2026-11-30

## 実行した検証

- `node tools/eval-search.js` を実行。
- `ai-core.js` の `retrieve()` を使い、取り込み後の `knowledge-index.json`（21件）から各質問の上位3件を検索。
- ブラウザーやHTTPサーバーでの動作確認は行っていない。

| 質問 | 上位3件 | 期待項目 |
|---|---|---|
| CORSエラーが出る | CORSエラー / 401とベアラートークン / 知識辞書の理解度 | 1位 |
| DNSが引けているか確認したい | DNSとnslookup / ポート番号とnetstat | 1位 |
| 401が返ってくる | 401とベアラートークン | 1位 |
| ポートがすでに使われている | ポート番号とnetstat / 知識辞書のJSONエクスポート形式 / quick-refのJSONエクスポート形式 | 1位 |
| ローカルでサーバーを立てたい | ローカルサーバー | 1位 |
| 自分のPCのIPアドレスを調べたい | IPアドレス | 1位 |
| 相手に届くか確認するコマンド | ping | 1位 |
| 常時つながった通信をしたい | WebSocket | 1位 |
| 同じオリジンと保存データ | オリジン / quick-ref保護メモの保存形式 / 知識辞書のentriesとqas | 1位 |
| APIをcurlで確認したい | curlとREST API / ping | 1位 |

集計: 1位 10件 / 3位以内 0件 / 圏外 0件

## リポジトリ由来データの取り込み

- `tools/import-input/quick-ref.json` と `tools/import-input/knowledge-dictionary.json` は、各リポジトリから確認できたスキーマ・説明を使って作成した。実ユーザーのエクスポートではない。
- `provenance: "repository-derived"` を入力に付け、出力6件の `source` も `repository-derived` にした。手作りの既存見本15件は `source: "sample"` のまま保持した。
- 取り込み後は合計21件、今回の入力からの除外は0件。取り込みツールは既存項目を保持し、同じIDだけ更新する。
- `node tools/test-import-knowledge.js`: 5項目すべて成功。元JSON非変更、既存見本保持、同一ID更新、出所表示、保護項目除外を確認。
- 入力ファイルは `.gitignore` で除外されている。

## knowledge-packsとの重複候補（削除なし）

項目の見出しと説明を照合し、同じ話題を扱う可能性が高いものだけを候補として記録する。

| knowledge-index.json | knowledge-packs/it-operations.json | 重なり |
|---|---|---|
| `ah:dns` DNSとnslookup | `NW-002` DNS | DNSと名前解決の確認 |
| `ah:ip` IPアドレス | `NW-001` IPアドレス | 同じ主題 |
| `ah:port` ポート番号とnetstat | `NW-010` ポート番号 | ポートの確認 |

`NW-016` ポート番号とプロトコルは関連するが、プロトコルの理解が中心のため重複候補には含めない。

候補は記録のみ。どの項目も削除・統合していない。

## 未確認

- 取り込みCLIは生成したリポジトリ由来JSONとテスト用JSONで検証済み。実ユーザーのエクスポートJSONは未提供のため、実データの取り込み結果は未確認。
- ローカルHTTPのブラウザーでページ表示とDNS質問の検索結果を確認した。10問すべてのブラウザー確認、公開環境、Service Workerのオフライン動作は未確認。
