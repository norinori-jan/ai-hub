#!/usr/bin/env node
/* Evaluate the ten offline-search questions against the current knowledge index. */
'use strict';
const fs = require('fs');
const path = require('path');
const AI = require('../ai-core.js');

const CASES = [
  { q: 'CORSエラーが出る', id: 'ah:cors' },
  { q: 'DNSが引けているか確認したい', id: 'ah:dns' },
  { q: '401が返ってくる', id: 'ah:401' },
  { q: 'ポートがすでに使われている', id: 'ah:port' },
  { q: 'ローカルでサーバーを立てたい', id: 'ah:localhost' },
  { q: '自分のPCのIPアドレスを調べたい', id: 'ah:ip' },
  { q: '相手に届くか確認するコマンド', id: 'ah:ping' },
  { q: '常時つながった通信をしたい', id: 'ah:websocket' },
  { q: '同じオリジンと保存データ', id: 'ah:origin' },
  { q: 'APIをcurlで確認したい', id: 'ah:curl' }
];

function loadDocs(file) {
  const index = JSON.parse(fs.readFileSync(file, 'utf8').replace(/^\uFEFF/, ''));
  if (!index || !Array.isArray(index.items)) throw new Error('knowledge-index.json に items 配列がありません');
  return index.items.filter((item) => item && !item.confidential && item.title && item.body).map((item) => ({
    id: 'idx:' + item.id,
    src: 'idx',
    title: String(item.title),
    text: String(item.body),
    full: String(item.body),
    tags: Array.isArray(item.tags) ? item.tags.map(String) : [],
    kind: 'index',
    updatedAt: item.updatedAt || 0,
    link: []
  }));
}

function evaluate(docs) {
  return CASES.map((test) => {
    const hits = AI.retrieve(docs, test.q, 3, {});
    const rank = hits.findIndex((doc) => doc.id === 'idx:' + test.id);
    const result = rank === 0 ? '1位' : rank > 0 ? '3位以内' : '圏外';
    return { question: test.q, top: hits.map((doc) => doc.title), result };
  });
}

function main() {
  const file = process.argv[2] || path.join(__dirname, '..', 'knowledge-index.json');
  const rows = evaluate(loadDocs(file));
  rows.forEach((row) => {
    console.log('質問: ' + row.question);
    console.log('上位: ' + (row.top.length ? row.top.join(' / ') : '（該当なし）'));
    console.log('期待項目: ' + row.result);
  });
  const counts = rows.reduce((acc, row) => { acc[row.result]++; return acc; }, { '1位': 0, '3位以内': 0, '圏外': 0 });
  console.log('集計: 1位 ' + counts['1位'] + ' / 3位以内 ' + counts['3位以内'] + ' / 圏外 ' + counts['圏外']);
}

module.exports = { CASES, evaluate, loadDocs };
if (require.main === module) {
  try { main(); }
  catch (error) {
    console.error('失敗しました: ' + ((error && error.message) || error));
    process.exit(1);
  }
}
