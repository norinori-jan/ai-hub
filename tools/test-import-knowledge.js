'use strict';
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const cp = require('child_process');
const { importKnowledgeDictionary, importQuickRef, mergeIndex, sourceName } = require('./import-knowledge.js');

const qr = importQuickRef({
  items: [
    { id: 'public', title: '公開メモ', body: '通常の内容', tags: ['学習'] },
    { id: 'sensitive', title: '保護メモ', body: '内容', sensitive: true },
    { id: 'protected', title: '保護メモ', body: '内容', protected: true },
    { id: 'encrypted', title: '暗号化メモ', body: '内容', encrypted: true },
    { id: 'confidential', title: '機密メモ', body: '内容', confidential: true },
    { id: 'secret-text', title: '通常メモ', body: 'passwordを含む行' },
    { id: 'qa-protected', title: '公開見出し', body: '本文', qa: { question: '質問', answer: '回答', protected: true } }
  ]
});
assert.deepStrictEqual(qr.items.map((item) => item.title), ['公開メモ', '公開見出し']);
assert.strictEqual(qr.excluded, 6);
console.log('PASS quick-ref: 機密マークと秘密らしい内容を除外');

const kd = importKnowledgeDictionary({
  entries: [
    { id: 'entry-1', term: '辞書項目', oneLine: '通常の説明', tags: ['学習'] },
    { id: 'entry-2', term: '保護項目', sensitive: true },
    { id: 'entry-3', term: '暗号化項目', encrypted: true }
  ],
  qas: [
    { id: 'qa-1', entryId: 'entry-1', question: '質問', answer: '回答' },
    { id: 'qa-2', entryId: 'entry-1', question: '保護質問', answer: '回答', protected: true },
    { id: 'qa-3', entryId: 'entry-2', question: '質問', answer: '回答' }
  ]
});
assert.deepStrictEqual(kd.items.map((item) => item.title), ['辞書項目']);
assert.ok(!JSON.stringify(kd.items).includes('保護質問'));
assert.strictEqual(kd.excluded, 4);
console.log('PASS knowledge-dictionary: 項目とQ&Aの機密マークを除外');

const merged = mergeIndex(
  { app: 'ai-hub-knowledge-index', version: 1, items: [{ id: 'keep', source: 'sample', title: '既存項目' }, { title: 'IDなし項目' }, { id: 'replace', title: '旧版' }] },
  { app: 'ai-hub-knowledge-index', version: 1, items: [{ id: 'replace', title: '新版' }, { id: 'add', title: '追加項目' }] }
);
assert.deepStrictEqual(merged.items.map((item) => item.id), ['keep', undefined, 'replace', 'add']);
assert.strictEqual(merged.items[2].title, '新版');
console.log('PASS merge: 既存項目を保持し、同じIDは更新');
assert.strictEqual(sourceName({ provenance: 'repository-derived' }, 'quick-ref'), 'repository-derived');
assert.strictEqual(sourceName({}, 'quick-ref'), 'quick-ref');
console.log('PASS provenance: 実エクスポートとリポジトリ由来データを区別');

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ai-hub-import-'));
try {
  const qrPath = path.join(tmp, 'quick-ref.json');
  const kdPath = path.join(tmp, 'knowledge-dictionary.json');
  const outPath = path.join(tmp, 'knowledge-index.json');
  const qrInput = { provenance: 'repository-derived', items: [{ id: 'qr-1', title: 'quick-ref項目', body: '通常の内容' }, { id: 'qr-secret', title: '伏せる題名', body: '内容', encrypted: true }] };
  const kdInput = { provenance: 'repository-derived', entries: [{ id: 'kd-1', term: '辞書項目', oneLine: '通常の説明' }], qas: [] };
  fs.writeFileSync(qrPath, JSON.stringify(qrInput));
  fs.writeFileSync(kdPath, JSON.stringify(kdInput));
  fs.writeFileSync(outPath, JSON.stringify({ app: 'ai-hub-knowledge-index', version: 1, items: [{ id: 'keep', source: 'sample', title: '既存見本' }] }));
  const result = cp.spawnSync(process.execPath, [path.join(__dirname, 'import-knowledge.js'), '--qr', qrPath, '--kd', kdPath, '--out', outPath], { encoding: 'utf8' });
  assert.strictEqual(result.status, 0, result.stderr);
  assert.ok(result.stdout.includes('除外: 1 件'));
  assert.ok(!result.stdout.includes('伏せる題名'));
  const output = JSON.parse(fs.readFileSync(outPath, 'utf8'));
  assert.deepStrictEqual(output.items.map((item) => item.source), ['sample', 'repository-derived', 'repository-derived']);
  assert.deepStrictEqual(output.items.map((item) => item.sourceId), [undefined, 'qr-1', 'kd-1']);
  assert.deepStrictEqual(JSON.parse(fs.readFileSync(qrPath, 'utf8')), qrInput);
  console.log('PASS CLI: 出所を保持し、マーク項目を除外して元ファイルを変更しない');
} finally {
  fs.rmSync(tmp, { recursive: true, force: true });
}
console.log('ALL PASSED (5)');
