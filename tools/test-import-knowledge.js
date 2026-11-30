'use strict';
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const cp = require('child_process');
const { importKnowledgeDictionary, importQuickRef } = require('./import-knowledge.js');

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

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ai-hub-import-'));
try {
  const qrPath = path.join(tmp, 'quick-ref.json');
  const kdPath = path.join(tmp, 'knowledge-dictionary.json');
  const outPath = path.join(tmp, 'knowledge-index.json');
  const qrInput = { items: [{ id: 'qr-1', title: 'quick-ref項目', body: '通常の内容' }, { id: 'qr-secret', title: '伏せる題名', body: '内容', encrypted: true }] };
  const kdInput = { entries: [{ id: 'kd-1', term: '辞書項目', oneLine: '通常の説明' }], qas: [] };
  fs.writeFileSync(qrPath, JSON.stringify(qrInput));
  fs.writeFileSync(kdPath, JSON.stringify(kdInput));
  const result = cp.spawnSync(process.execPath, [path.join(__dirname, 'import-knowledge.js'), '--qr', qrPath, '--kd', kdPath, '--out', outPath], { encoding: 'utf8' });
  assert.strictEqual(result.status, 0, result.stderr);
  assert.ok(result.stdout.includes('除外: 1 件'));
  assert.ok(!result.stdout.includes('伏せる題名'));
  const output = JSON.parse(fs.readFileSync(outPath, 'utf8'));
  assert.deepStrictEqual(output.items.map((item) => item.source), ['quick-ref', 'knowledge-dictionary']);
  assert.deepStrictEqual(output.items.map((item) => item.sourceId), ['qr-1', 'kd-1']);
  assert.deepStrictEqual(JSON.parse(fs.readFileSync(qrPath, 'utf8')), qrInput);
  console.log('PASS CLI: 出所を保持し、マーク項目を除外して元ファイルを変更しない');
} finally {
  fs.rmSync(tmp, { recursive: true, force: true });
}
console.log('ALL PASSED (3)');
