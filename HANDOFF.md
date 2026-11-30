# HANDOFF

## 2026-11-30

### 終わったこと

- 3リポジトリの置き場所、構成、保存形式、既存検索、機密候補を棚卸しし、`INVENTORY.md` と `SCHEMA.md` に記録した。
- `knowledge-index.json` は手作り見本15件を `source: "sample"`、今回作ったリポジトリ調査由来6件を `source: "repository-derived"` に設定。実エクスポートは `quick-ref` / `knowledge-dictionary` が source になる。
- `tools/eval-search.js` を追加し、アプリと同じ `ai-core.js` の `retrieve()` で10問を実行できるようにした。
- `node tools/eval-search.js` の結果は、期待項目が10問すべて1位。上位3件と順位を `RESULTS.md` に記録した。HTTPサーバー・ブラウザーでは未確認。
- `tools/import-knowledge.js` はエクスポートJSONを `knowledge-index.json` に追加する。既存項目を保持し、同じIDだけ更新する。機密・保護・暗号化マークや秘密らしい内容を除外する。
- `tools/import-input/quick-ref.json` と `tools/import-input/knowledge-dictionary.json` を、各リポジトリで確認できた形式・説明から作成した。実ユーザーデータではなく、`provenance: "repository-derived"` であることを記録。入力フォルダーは `.gitignore` 対象。
- 生成した6件を取り込み、15件の見本を保持した。除外0件。インデックスは合計21件。
- `node tools/test-import-knowledge.js` は5項目すべて成功。`node tools/eval-search.js` は期待項目10問すべて1位。
- 新しい `index.html` の検索対象へ `knowledge-index.json` を追加し、既存の同期データ・育てた答え・利用者辞書パックとの合流を維持した。
- `sw.js` のキャッシュを v7 に上げ、オフライン対象へ `knowledge-index.json` を追加した。
- `INVENTORY.md` に現行検索構成と実務パックの形式・画面上の別経路を記録した。
- `RESULTS.md` に重複候補3件を記録した。重複データの削除・統合はしていない。
- 新構成でも `node tools/eval-search.js` が成功し、10問すべて期待項目が1位。

### 次にやること（最初の一手）

実際のエクスポートJSONを入手したら、`tools/import-input/` のリポジトリ由来ファイルと置き換えて再取り込みする。現在の6件は実ユーザーデータではなく、既存項目を保持するため、必要ならリポジトリ由来項目を個別に除く。ブラウザーでオンライン・オフラインの検索表示も確認する。

```powershell
node tools/import-knowledge.js --qr tools/import-input/quick-ref.json --kd tools/import-input/knowledge-dictionary.json
```

### 迷った点・確認したい点

- 実ユーザーのエクスポートJSONは未提供。今回の入力はリポジトリ資料から作った説明データのみであり、実データの内容・除外件数は未検証。
- ローカルHTTPのブラウザーでページ表示とDNS検索を確認した。Service Workerのオフライン動作は未確認。10問の検索採点はNode.jsからページ内と同一の関数で確認済み。
