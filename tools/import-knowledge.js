#!/usr/bin/env node
/* Convert quick-ref and knowledge-dictionary exports into knowledge-index.json. */
'use strict';
const fs = require('fs');
const path = require('path');
const os = require('os');
const AI = require('../ai-core.js');

const MARKERS = ['sensitive', 'protected', 'encrypted', 'confidential', 'encBody', 'encryptedBody', 'isSensitive', 'isProtected', 'isEncrypted'];

function parseArgs(argv) {
  const args = { qr: null, kd: null, out: path.join(__dirname, '..', 'knowledge-index.json') };
  for (let i = 2; i < argv.length; i++) {
    const flag = argv[i], value = argv[i + 1];
    if (flag === '--qr') { args.qr = value; i++; }
    else if (flag === '--kd') { args.kd = value; i++; }
    else if (flag === '--out') { args.out = value; i++; }
    else throw new Error('不明な引数: ' + flag);
  }
  if (!args.qr && !args.kd) throw new Error('使い方: node tools/import-knowledge.js [--qr quick-ref.json] [--kd knowledge-dictionary.json] [--out knowledge-index.json]');
  return args;
}

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, 'utf8').replace(/^\uFEFF/, ''));
}

function marked(item) {
  return MARKERS.some((key) => item && item[key]);
}

function secretText(value) {
  return String(value || '').split(/\r?\n/).some((line) => AI.isSecret(line));
}

function excludedTags(tags) {
  return Array.isArray(tags) && tags.some((tag) => AI.EXCLUDE_TAGS.includes(String(tag)));
}

function hasSecretFields(item, fields) {
  return fields.some((field) => secretText(item && item[field]));
}

function timestamp(value) {
  if (!value) return '';
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? '' : date.toISOString();
}

function toIndexItem(doc, source, sourceId) {
  return {
    id: doc.id,
    source,
    title: doc.title,
    body: doc.full || doc.text || '',
    tags: doc.tags || [],
    updatedAt: timestamp(doc.updatedAt),
    confidential: false,
    sourceId: String(sourceId || doc.id),
    sourceUrl: ''
  };
}

function sourceName(data, source) {
  return data.provenance === 'repository-derived' ? 'repository-derived' : source;
}

function importQuickRef(data) {
  if (!data || !Array.isArray(data.items)) throw new Error('quick-ref JSON は items 配列が必要です');
  let excluded = 0;
  const items = [];
  for (const item of data.items) {
    if (!item || marked(item) || excludedTags(item.tags) || hasSecretFields(item, ['title', 'body'])) {
      excluded++;
      continue;
    }
    const clean = Object.assign({}, item);
    if (clean.qa && (marked(clean.qa) || hasSecretFields(clean.qa, ['question', 'answer', 'judgment']))) {
      clean.qa = null;
      excluded++;
    }
    items.push(clean);
  }
  return { items: AI.fromQR({ items }), excluded };
}

function importKnowledgeDictionary(data) {
  if (!data || !Array.isArray(data.entries) || !Array.isArray(data.qas)) throw new Error('knowledge-dictionary JSON は entries と qas 配列が必要です');
  let excluded = 0;
  const entries = data.entries.filter((entry) => {
    const drop = !entry || marked(entry) || excludedTags(entry.tags) || hasSecretFields(entry, ['term', 'oneLine', 'note']);
    if (drop) excluded++;
    return !drop;
  });
  const entryIds = new Set(entries.map((entry) => String(entry.id)));
  const qas = data.qas.filter((qa) => {
    const drop = !qa || marked(qa) || !entryIds.has(String(qa.entryId)) || hasSecretFields(qa, ['question', 'answer', 'judgment']);
    if (drop) excluded++;
    return !drop;
  });
  return { items: AI.fromKD({ entries, qas }), excluded };
}

function convert(args) {
  const items = [], counts = { excluded: 0 };
  if (args.qr) {
    const data = readJson(args.qr);
    const result = importQuickRef(data);
    result.items.forEach((doc) => items.push(toIndexItem(doc, sourceName(data, 'quick-ref'), doc.id.replace(/^qr:/, ''))));
    counts.excluded += result.excluded;
  }
  if (args.kd) {
    const data = readJson(args.kd);
    const result = importKnowledgeDictionary(data);
    result.items.forEach((doc) => items.push(toIndexItem(doc, sourceName(data, 'knowledge-dictionary'), doc.rid)));
    counts.excluded += result.excluded;
  }
  return {
    index: { app: 'ai-hub-knowledge-index', version: 1, builtAt: new Date().toISOString().slice(0, 10), items },
    excluded: counts.excluded
  };
}

function mergeIndex(existing, incoming) {
  const items = existing.items.slice();
  const positions = new Map();
  items.forEach((item, index) => {
    if (item && item.id) positions.set(String(item.id), index);
  });
  incoming.items.forEach((item) => {
    if (!item || !item.id) {
      items.push(item);
      return;
    }
    const id = String(item.id);
    const index = positions.get(id);
    if (index === undefined) {
      positions.set(id, items.length);
      items.push(item);
    } else {
      items[index] = item;
    }
  });
  return Object.assign({}, existing, incoming, { items });
}

function serializeIndex(index) {
  const eol = os.EOL;
  const entries = Object.keys(index).map((key) => {
    if (key !== 'items') return '  ' + JSON.stringify(key) + ': ' + JSON.stringify(index[key]);
    const items = index.items.map((item) => '    ' + JSON.stringify(item));
    return '  "items": [' + (items.length ? eol + items.join(',' + eol) + eol + '  ' : '') + ']';
  });
  return '{' + eol + entries.join(',' + eol) + eol + '}' + eol;
}

function main() {
  const args = parseArgs(process.argv);
  const result = convert(args);
  if (fs.existsSync(args.out)) {
    const existing = readJson(args.out);
    if (!existing || !Array.isArray(existing.items)) throw new Error('既存の出力JSONに items 配列がありません');
    result.index = mergeIndex(existing, result.index);
  }
  fs.mkdirSync(path.dirname(path.resolve(args.out)), { recursive: true });
  fs.writeFileSync(args.out, serializeIndex(result.index), 'utf8');
  console.log('取り込み: ' + result.index.items.length + ' 件');
  console.log('除外: ' + result.excluded + ' 件');
  console.log('出力: ' + path.resolve(args.out));
}

module.exports = { convert, importKnowledgeDictionary, importQuickRef, marked, mergeIndex, secretText, serializeIndex, sourceName };
if (require.main === module) {
  try { main(); }
  catch (error) {
    console.error('失敗しました: ' + ((error && error.message) || error));
    process.exit(1);
  }
}
