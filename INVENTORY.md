# リポジトリ棚卸し

日付: 2026-11-30

## ai-hub

- 置き場所: `C:\Users\norin\ai-hub`
- 構成: `index.html` に検索用AICoreと画面処理を内包し、`sw.js`、PWA設定、アイコン、検証用 `tools/` がある。Node検証向けの `ai-core.js` はページ内AICoreと同じ検索採点関数を持つ。
- データ: IndexedDB `ai-hub` の `kv`。保存名は学習メモ、フィード、同期設定、辞書パックなど。
- 形式: JSON、JSONL。ai-core が `knowledge-dictionary` と `quick-ref` を共通文書へ変換する。
- 検索: `scoreAll()` は見出し語・タグ・本文の文字bigramを重み付けし、`retrieve()` / `quickAnswer()` が候補を返す。質問側には `qx()` の語形aliasを加える。検索対象は同期 `FEED.docs`、学習済み `MEM`、利用者の辞書パック `PKD` に、`knowledge-index.json` の `STATIC` を加えたもの。静的項目は `src: "idx"`（画面表示「知識インデックス」）。
- 同期: sync-worker の `/sync/knowledge-dictionary`、`/sync/quick-ref`、`/sync/ai-hub` を利用。
- 機密候補: トークン、秘密語対応表、保護メモ、AI作成・まとまり・用語・スライスタグ、秘密らしい行。

## knowledge-packs/it-operations.json

- ルートは `schemaVersion`、`packId`、`title`、`description`、`lang`、`builtAt`、`entries`。確認時は `entries` が133件。
- 項目は `id`、`term`、`lang`、`kind`、`tags`、`summary`、`form`、`parts`、`example`、`mistakes`、`related`、`sources`、`updatedAt` を持つ。
- `A.fromPack()` は `term` を見出し語に、説明・形・例・注意点などを本文に整形し、`pk:` IDとカテゴリタグを付けて検索文書にする。
- 現在のページでは `prLoad()` がこのパックを「実務マスター」の専用検索・教材表示に読み込み、主検索の `allDocs()` には自動合流させていない。`knowledge-index.json` を加える変更では、この分離を維持する。

## knowledge-dictionary

- 置き場所: `C:\Users\norin\knowledge-dictionary`
- 構成: 単一の `index.html`、`sw.js`、PWA設定、アイコン、テスト群。
- データ: IndexedDB `knowledge-dictionary` v2。ストアは `entries`、`qas`、`pack`。
- 形式: 書き出しJSON `{ app, version, entries, qas }`。暗号化版もある。学習進捗は `kd_study` などのlocalStorage。
- 検索: 項目は空白区切りのAND検索。項目名・別名・本文・タグ・Q&Aからスコアする。
- 機密候補: `sensitive`/`protected`/`encrypted`、Q&A本文、ノート、鍵・トークンらしい行、暗号化バックアップ。
- テストデータ: `tests/qr-export.json` に OAuth のサンプルと保護フラグ付き項目がある。

## quick-ref

- 置き場所: `C:\Users\norin\quick-ref`
- 構成: 単一の `index.html` を中心に、`main.js`、クラスタリング、同期、PWA、アイコン、共有部品がある。
- データ: IndexedDB が中心。保護メモは復号後にだけ内容を保持し、`sensitive` が分離フラグになる。学習・設定はlocalStorage。
- 形式: JSONエクスポートの `items` 配列。AI Q&Aは `type: ai_qa`、`qa.question/answer/judgment` を持つ。
- 検索: クラスタリングとタグ絞り込み、全文のAND検索、除外タグ、保護メモ除外を実装。
- 機密候補: `sensitive`、暗号化本文、APIキー設定、パスワード項目、秘密らしい行。
- 重複候補: 知識辞書へ取り込む際は、見出し語と `qr_<id>` の重複防止がある。

## 名前と形式の違い

- ai-hub の共通文書は `{id, src, title, text, tags, kind, updatedAt, link}`。
- knowledge-dictionary は項目 `entries` と原資料 `qas` の分離。
- quick-ref はメモ `items` を中心とし、AI Q&Aは `items[].qa` に入る。
- 検索と除外の共通ルールはあるが、実データの統合はエクスポート・同期経由が必要。
- エクスポートJSONからの静的インデックス生成は `tools/import-knowledge.js`。個人用入力は `tools/import-input/` に置き、Git管理対象外にする。
- 静的インデックスの `source` は見本なら `sample`、取り込んだ実データなら `quick-ref` または `knowledge-dictionary`。

## 機密として除外する対象

- `sensitive`、`protected`、`encrypted`、暗号化本文
- 保護メモとパスワード項目
- トークン、パスワード、鍵、認証ヘッダー、秘密らしい長い文字列
- タグ `AI作成`、`まとまり`、`用語`、`スライス`
