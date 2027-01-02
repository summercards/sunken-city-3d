// 设计中心主页静态检查：不依赖浏览器，核对清单、全部功能入口、文档快照和页面链接。
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const read = (rel) => fs.readFileSync(path.join(root, rel), 'utf8');
const homeHtml = read('home.html');
const homeJs = read('home.js');
const manifestSrc = read('portal/manifest.js');
const docsSrc = read('portal/docs-data.js');

function loadAssignment(src, name) {
  const prefix = `window.${name} = `;
  const start = src.indexOf(prefix);
  assert.ok(start >= 0, `${name} assignment exists`);
  return JSON.parse(src.slice(start + prefix.length).replace(/;\s*$/, ''));
}

const M = loadAssignment(manifestSrc, 'SEA_PORTAL_DATA');
const D = loadAssignment(docsSrc, 'SEA_PORTAL_DOCS');

for (const file of ['home.css', 'home.js', 'portal/manifest.js']) {
  assert.ok(homeHtml.includes(`./${file}`), `home.html links ${file}`);
}
assert.ok(!/(?:src|href)=["']https?:/i.test(homeHtml), 'home.html stays offline and relative');
assert.ok(homeHtml.includes('<dialog id="doc-reader"'), 'reader dialog present');
for (const anchor of ['pages', 'systems', 'features', 'framework', 'guides', 'docs']) {
  assert.ok(homeHtml.includes(`id="${anchor}"`), `section exists ${anchor}`);
}
for (const anchor of ['pages', 'systems', 'features', 'framework', 'docs']) {
  assert.ok(homeHtml.includes(`href="#${anchor}"`), `nav anchor ${anchor}`);
}
assert.ok(homeHtml.includes('data-open-doc="GDD_V1.0.md"'), 'GDD entry present');

assert.equal(M.stats.features, 50, '50 features indexed');
assert.equal(M.features.length, 50, '50 feature cards');
assert.equal(new Set(M.features.map((f) => f.id)).size, 50, 'feature IDs unique');
assert.equal(M.systems.length, 7, '7 system entries');
assert.equal(M.standards.length, 6, '6 standard entries');
const houseGuide = 'docs/standards/海上整屋制作流程.md';
assert.ok(M.standards.some((item) => item.source === houseGuide), 'house workflow opens from standards');
assert.equal(D.docs[houseGuide], fs.readFileSync(path.join(root, '..', houseGuide), 'utf8'), 'latest house workflow bundled');
assert.equal((D.docs[houseGuide].match(/^## /gm) || []).length, 3, 'three production steps');
assert.ok(M.previews['docs/standards/sea-house/collision.svg'], 'door and stair diagram');
for (const img of ['courtyard', 'atlas', 'assembly']) {
  assert.ok(M.previews[`docs/standards/sea-house/${img}.jpg`], `house workflow image: ${img}`);
}
assert.equal(M.topics.length, 12, '12 topic entries');
assert.equal(M.framework.chapters.length, 12, '12 GDD chapters');
assert.ok(M.framework.coreFantasy && M.framework.loop, 'framework excerpts present');
assert.ok(M.recent.length >= 8 && M.recent[0].date.startsWith('2026-'), 'recent entries present');

for (const f of M.features) {
  assert.ok(f.spec in D.docs && f.ledger in D.docs, `${f.id} spec/ledger bundled`);
  assert.equal(D.featureByDoc[f.spec].kind, 'spec', `${f.id} spec mapping`);
  assert.equal(D.featureByDoc[f.ledger].kind, 'ledger', `${f.id} ledger mapping`);
  assert.ok(f.status in M.stats.status, `${f.id} status counted`);
  assert.ok(f.brief && f.brief.length > 3, `${f.id} has brief`);
}
assert.equal(Object.keys(D.docs).length, M.stats.docs, 'doc count matches bundle');
assert.equal(M.docIndex.length, M.stats.docs, 'doc index covers all bundled docs');
for (const d of M.docIndex) assert.ok(d.path in D.docs, `doc index ${d.path} bundled`);

for (const url of ['./index.html', './story.html', './sea-surface-grid.html', './sea-surface-grid.html#dive']) {
  assert.ok(M.webPages.some((p) => p.href === url || p.extraHref === url), `web page entry ${url}`);
}
assert.ok(homeHtml.includes('href="./index.html"') && homeHtml.includes('href="./story.html"') && homeHtml.includes('href="./sea-surface-grid.html"'), 'static web page links');
for (const page of ['index.html', 'story.html', 'sea-surface-grid.html']) {
  assert.ok(fs.existsSync(path.join(root, page)), `${page} remains present`);
}
const storyHtml = read('story.html');
assert.ok(storyHtml.includes('href="./home.html"'), 'story page links back home');
const mapHtml = read('sea-surface-grid.html');
assert.ok(mapHtml.includes('href="./home.html"'), 'atlas page links back home');

for (const [source, preview] of Object.entries(M.previews)) {
  assert.ok(source in M.previews, 'preview map source');
  assert.ok(preview.startsWith('./portal/images/'), 'preview lives under portal/images');
  assert.ok(fs.existsSync(path.join(root, preview.slice(2))), `preview file ${preview}`);
}
for (const s of M.systems) {
  assert.ok(s.source in D.docs, `system source ${s.source}`);
  for (const q of s.quick || []) assert.ok(q.anchor, `quick link anchor on ${s.source}`);
}
for (const item of [...M.standards, ...M.topics]) assert.ok(item.source in D.docs, `entry source ${item.source}`);
for (const r of M.recent) {
  if (r.doc) assert.ok(r.doc.split('#')[0] in D.docs, `recent doc ${r.doc}`);
}

assert.ok(homeJs.includes('data-open-doc') && homeJs.includes('renderMarkdown') && homeJs.includes('resolveDoc'), 'reader logic present');
assert.ok(homeJs.includes('prefers-reduced-motion') === false, 'reduced-motion lives in css');
assert.ok(read('home.css').includes('@media (max-width: 620px)') && read('home.css').includes('@media (prefers-reduced-motion: reduce)'), 'responsive and reduced-motion styles');

console.log(`portal: ${M.features.length} features, ${M.stats.docs} docs, ${M.systems.length} systems, ${M.standards.length} standards, ${M.topics.length} topics, ${Object.keys(M.previews).length} previews`);
