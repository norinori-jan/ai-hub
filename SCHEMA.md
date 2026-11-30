# 共通知識スキーマ案

日付: 2026-11-30

## 共通項目

```json
{
  "id": "qr:a1",
  "source": "quick-ref",
  "title": "見出し",
  "body": "本文",
  "tags": ["タグ"],
  "updatedAt": "2026-11-30",
  "confidential": false,
  "sourceId": "元データのID",
  "sourceUrl": ""
}
```

| 項目 | 型 | 意味 |
|---|---|---|
| `id` | string | リポジトリ名と元IDを結合した一意値 |
| `source` | string | `sample`（手作り見本） / `repository-derived`（リポジトリ資料由来） / `knowledge-dictionary` / `quick-ref`（実エクスポート） |
| `title` | string | 検索と表示に使う見出し |
| `body` | string | 検索対象の本文。秘密行と保護本文を除く |
| `tags` | string[] | 分類用タグ |
| `updatedAt` | ISO文字列または空 | 更新日。元がmsなら変換する |
| `confidential` | boolean | 保護・暗号化・秘密候補を含むか |
| `sourceId` | string | 元リポジトリ内のID |
| `sourceUrl` | string | 元の会話URLなど任意 |

## 除外ルール

- `sensitive: true`、`protected: true`、`encrypted`、暗号化本文は対象外。
- タグ `AI作成`、`まとまり`、`用語`、`スライス` は対象外。
- トークン、パスワード、鍵、認証ヘッダー、秘密らしい長い文字列を含む行は対象外。
- 暗号化ファイルは解読せず対象外。
- 知識辞書の項目は、保護フラグが無くても各項目本文を秘密候補検査する。
- 手作りの見本は `source: "sample"`、リポジトリ資料から今回作った説明データは `source: "repository-derived"`。実エクスポートから取り込んだ項目は `source: "quick-ref"` または `source: "knowledge-dictionary"` とし、`sourceId` に元IDを記録する。
- 今回の入力JSONには `provenance: "repository-derived"` を付けた。実ユーザーのエクスポートではない。実エクスポートにはこの指定を付けず、アプリ名が `source` になる。
- 取り込みは `tools/import-knowledge.js` を使う。既存項目は保持し、同じIDだけ更新する。入力JSONは `tools/import-input/` に置き、このフォルダーは `.gitignore` 対象。
- 現在の `knowledge-index.json` は手作り見本15件とリポジトリ資料由来6件。

## 見本

### knowledge-dictionary（テストデータとデータモデル）

| id | 見出し | 本文 | 出所 | タグ |
|---|---|---|---|---|
| kd:a1 | OAuthとは | OAuthとは何ですか？／認可の仕組みです。アクセストークンを使います。 | tests/qr-export.json | 認証、OAuth |
| kd:a2 | OAuthとは | OAuthのフローは？／認可コードフローが一般的。 | tests/qr-export.json | API |
| kd:entry-design-1 | entries項目 | 項目ID、見出し、一言説明、タグ、関連用語、理解度を持つ。 | docs/DESIGN.md | データモデル |
| kd:entry-design-2 | qas項目 | 質問、回答、判断、出所、更新日を原資料として持つ。 | docs/DESIGN.md | データモデル |
| kd:entry-design-3 | 書き出し形式 | app、version、exportedAt、entries、qasを含むJSON。 | docs/DESIGN.md | 書き出し |

### quick-ref（テストデータ）

| id | 見出し | 本文 | 出所 | タグ |
|---|---|---|---|---|
| qr:a1 | OAuthとは | Q：OAuthとは何ですか？／A：認可の仕組みです。アクセストークンを使います。 | tests export例 | AI Q&A、認証、OAuth |
| qr:a2 | OAuthとは | Q：OAuthのフローは？／A：認可コードフローが一般的。 | tests export例 | AI Q&A、API |
| qr:m1 | 普通のメモ | 本文 | tests export例 | x |
| qr:s1 | 秘密 | 対象外（`sensitive=true`） | tests export例 | - |
| qr:qa-filter | AI Q&Aの取り込み | quick-refでは保護メモと対象外タグを除いて取り込む。 | import規則 | AI Q&A |

### ai-hub（既存の検証データ）

| id | 見出し | 本文 | 出所 | タグ |
|---|---|---|---|---|
| ah:golden-cors | CORSエラーが出る | CORS、オリジン、ブラウザの通信制約に関する項目候補。 | tools/golden.net-prompt-ai.json | ネットワーク |
| ah:golden-dns | 名前が引けているか確認したい | DNS、nslookupを確認する。 | tools/golden.net-prompt-ai.json | ネットワーク、DNS |
| ah:golden-401 | 401が返ってくる | ステータスコード、ベアラートークン、401と403の見分け。 | tools/golden.net-prompt-ai.json | 認証、HTTP |
| ah:golden-prompt | プロンプトに例を入れると良いと聞いた | 例を見せる（few-shot）、目的と背景を先に書く。 | tools/golden.net-prompt-ai.json | AI、プロンプト |
| ah:golden-rag | 自分の資料を根拠にAIに答えさせたい | RAG（検索で材料を渡す）。 | tools/golden.net-prompt-ai.json | AI、RAG |
