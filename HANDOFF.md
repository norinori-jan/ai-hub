# HANDOFF

## 2026-11-30

### 終わったこと

- 3リポジトリの置き場所、構成、保存形式、既存検索、機密候補を棚卸しし、`INVENTORY.md` と `SCHEMA.md` に記録した。
- `knowledge-index.json` の15項目は手作り見本として `source: "sample"` に設定。実データ取り込みでは `quick-ref` / `knowledge-dictionary` を source に使う。
- `tools/eval-search.js` を追加し、アプリと同じ `ai-core.js` の `retrieve()` で10問を実行できるようにした。
- `node tools/eval-search.js` の結果は、期待項目が10問すべて1位。上位3件と順位を `RESULTS.md` に記録した。HTTPサーバー・ブラウザーでは未確認。
- `tools/import-knowledge.js` を追加。エクスポートJSONを `knowledge-index.json` に変換し、機密・保護・暗号化マークや秘密らしい内容を除外する。
- 入力JSONの置き場 `tools/import-input/` を `.gitignore` に追加した。実データはまだ取り込んでいない。
- 取り込み除外テストとJavaScript構文チェックに成功した。
- 新しい `index.html` の検索対象へ `knowledge-index.json` を追加し、既存の同期データ・育てた答え・利用者辞書パックとの合流を維持した。
- `sw.js` のキャッシュを v7 に上げ、オフライン対象へ `knowledge-index.json` を追加した。
- `INVENTORY.md` に現行検索構成と実務パックの形式・画面上の別経路を記録した。
- `RESULTS.md` に重複候補3件を記録した。重複データの削除・統合はしていない。
- 新構成でも `node tools/eval-search.js` が成功し、10問すべて期待項目が1位。

### 次にやること（最初の一手）

実際のエクスポートJSONを `tools/import-input/` に置き、必要ならインデックスを更新して、ブラウザーでオンライン・オフラインの検索表示を確認する。

```powershell
node tools/import-knowledge.js --qr tools/import-input/quick-ref.json --kd tools/import-input/knowledge-dictionary.json
```

### 迷った点・確認したい点

- 実データJSONがこの作業環境に無いため、実データの内容・件数・除外件数は未検証。
- ローカルHTTPのブラウザーでページ表示とDNS検索を確認した。Service Workerのオフライン動作は未確認。10問の検索採点はNode.jsからページ内と同一の関数で確認済み。
