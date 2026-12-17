// 《第九幅画》结构网页静态检查：不依赖浏览器，核对章节、资源引用和状态计数。
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.join(__dirname, '..');
const html = fs.readFileSync(path.join(root, 'story.html'), 'utf8');
const js = fs.readFileSync(path.join(root, 'story.js'), 'utf8');
const css = fs.readFileSync(path.join(root, 'story.css'), 'utf8');

for (const file of ['story.css', 'story.js']) assert.ok(html.includes(`./${file}`), `story.html links ${file}`);
assert.ok(!/(?:src|href)=["']https?:/i.test(html), 'page stays offline and relative');
for (const anchor of ['life', 'chapters', 'replies', 'rules']) assert.ok(html.includes(`href="#${anchor}"`) && html.includes(`id="${anchor}"`), `navigation anchor ${anchor}`);
assert.ok(html.includes('<dialog id="card-dialog"'), 'dialog element present');
for (const id of ['life-01','life-02','life-03','life-04','life-05','life-06','life-07','life-08','ms-00','ms-01','ms-02','ms-03','ms-04','ms-05','ms-06','ms-07','ms-08','ms-09','ms-10']) {
  assert.ok(js.includes(`id: '${id}'`), `card data ${id}`);
}
assert.equal((js.match(/id: 'ms-\d+'/g) || []).length, 11, '10 first-volume chapters plus future preview');
assert.equal((js.match(/id: 'life-\d+'/g) || []).length, 8, '8 life cards');
assert.equal((js.match(/status: 'future'/g) || []).length, 1, 'only the second-volume preview is future');
assert.ok(js.includes('第二卷引子') && js.includes('草案') && js.includes('已实装'), 'status labels remain explicit');
assert.ok(css.includes('@media (max-width: 720px)') && css.includes('@media (prefers-reduced-motion: reduce)'), 'responsive and reduced-motion styles');
console.log('story-cards: 3 assets, 8 life cards, 11 chapter cards, 1 future preview');
