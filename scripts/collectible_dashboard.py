"""将总控传入的收藏品记录渲染为离线、只读的单文件总览。"""

import json
from html import escape
from pathlib import Path


# 稳定章节锚点由 SEA-KEEPSAKE 独立设计维护；页面不另存规则主表。
REFERENCES = (
    ('主文档中控', 'GDD_V1.0.md', 'sea-keepsake'),
    ('独立设计规范', 'docs/features/keepsakes/spec.md', 'collectible-reference'),
    ('玩家使用流程', 'docs/features/keepsakes/spec.md', 'collectible-usage'),
    ('数据与能力', 'docs/features/keepsakes/spec.md', 'collectible-fields'),
    ('制作及验收', 'docs/features/keepsakes/spec.md', 'collectible-production'),
    ('实施账本', 'docs/features/keepsakes/ledger.md', ''),
    ('收藏品配置总表', 'godot/assets/data/collectibles.json', ''),
    ('items 资产分账本', 'assets/registry/ledgers/items.json', ''),
    ('制作操作记录', 'docs/development/2026-12-06_collectibles.md', ''),
)


def reference_links(root: Path) -> str:
    links = []
    for title, relative, anchor in REFERENCES:
        path = root / relative
        if not path.is_file():
            raise FileNotFoundError(f'收藏品资料入口不存在：{path}')
        if anchor and f'id="{anchor}"' not in path.read_text(encoding='utf-8'):
            raise ValueError(f'收藏品资料章节不存在：{relative}#{anchor}')
        href = path.resolve().as_uri() + (f'#{anchor}' if anchor else '')
        links.append(f'<li><a href="{escape(href, quote=True)}">{escape(title)}</a>'
                     f'<code>{escape(relative + ("#" + anchor if anchor else ""))}</code></li>')
    return '\n'.join(links)


def write_dashboard(root: Path, rows: list[dict], output: Path) -> None:
    data = json.dumps({"root": str(root), "rows": rows}, ensure_ascii=False, allow_nan=False)
    # JSON 在 HTML 的 script 元素内仍会被识别为结束标签。
    data = data.replace("&", r"\u0026").replace("<", r"\u003c").replace(">", r"\u003e")
    links = reference_links(root)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(_PAGE.replace("@@DASHBOARD_REFERENCES@@", links, 1)
                      .replace("@@DASHBOARD_DATA@@", data, 1), encoding="utf-8")


_PAGE = r"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="dark">
<title>收藏品总表 / 制作总控 · SEA</title>
<style>
:root {--bg:#0e131b;--surface:#141c26;--raised:#192430;--hover:#1d2b3b;--line:#2a3949;--text:#ecf2f8;--muted:#a8b8c9;--accent:#82e1d2;--blue:#a9cbff;--amber:#f4d394;--mono:ui-monospace,SFMono-Regular,Consolas,monospace;color-scheme:dark}
* {box-sizing:border-box}
body {margin:0;background:var(--bg);color:var(--text);font:14px/1.55 system-ui,-apple-system,"PingFang SC","Microsoft YaHei",sans-serif}
a {color:var(--accent);text-underline-offset:4px}
button,input {font:inherit;color:inherit}
button {cursor:pointer}
:focus-visible {outline:2px solid var(--accent);outline-offset:3px}
::selection {background:#29635d;color:white}
[hidden] {display:none!important}
h1,h2,h3,p,dl,dd {margin:0}
code,.mono {font-family:var(--mono);font-variant-numeric:tabular-nums}
code {overflow-wrap:anywhere;color:var(--blue)}
.frame {max-width:1540px;margin:auto;padding:0 32px}
.skip {position:absolute;left:16px;top:-100px;z-index:3;background:var(--surface);padding:9px 13px}
.skip:focus {top:8px}
.top {background:#111822;border-bottom:1px solid var(--line)}
.top .frame {min-height:55px;display:flex;align-items:center;justify-content:space-between;gap:16px;flex-wrap:wrap;padding-block:8px}
.brand {display:flex;align-items:center;gap:11px;font-weight:650}
.brand-mark {padding:2px 7px;background:#203740;color:var(--accent);border:1px solid #34545c;border-radius:5px;letter-spacing:.12em}
.top nav {display:flex;gap:22px}
.top nav a {color:var(--muted);text-decoration:none}
.top nav a:hover {color:var(--accent);text-decoration:underline}
.hero {padding:26px 0 19px;display:flex;align-items:end;justify-content:space-between;gap:16px;flex-wrap:wrap}
.eyebrow {color:var(--accent);font-size:12px;letter-spacing:.12em;font-weight:650}
h1 {margin:4px 0 6px;font-size:clamp(24px,3vw,35px);line-height:1.2;letter-spacing:-.035em}
.subtitle,.muted,.hint {color:var(--muted)}
.hint {font-size:12px}
.badge {display:inline-block;border:1px solid #3a5e5d;background:#172d32;color:var(--accent);padding:4px 10px;border-radius:5px;font-size:12px}
.metrics {display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:10px;margin-bottom:18px}
.metric {padding:10px 14px;display:flex;align-items:baseline;gap:9px;flex-wrap:wrap;background:var(--surface);border:1px solid var(--line);border-radius:7px}
.metric dt {color:var(--muted);font-size:12px}
.metric dd {order:-1;font:650 20px/1.2 var(--mono);color:var(--accent)}
.workspace {display:grid;grid-template-columns:minmax(0,1.41fr) minmax(0,1fr);gap:14px;align-items:start}
.panel {background:var(--surface);border:1px solid var(--line);border-radius:8px;min-width:0}
.panel-head {min-height:49px;display:flex;align-items:center;justify-content:space-between;gap:12px;padding:10px 14px;border-bottom:1px solid var(--line)}
h2 {font-size:15px;font-weight:670}
h3 {font-size:14px;font-weight:670}
.result {font-size:12px;color:var(--accent);white-space:nowrap}
.toolbar {padding:12px 14px 11px;border-bottom:1px solid var(--line)}
.search {display:flex;align-items:center;gap:8px;margin-bottom:9px}
.search label {font-weight:610;white-space:nowrap}
input[type=search] {width:100%;min-width:0;background:#0e1621;border:1px solid #384c60;padding:7px 9px;border-radius:5px}
input[type=search]::placeholder {color:#8fa3b8}
.simple {background:var(--raised);border:1px solid #3e5062;border-radius:5px;padding:5px 9px;white-space:nowrap;font-size:12px}
.simple:hover {border-color:var(--accent);background:var(--hover)}
fieldset {padding:0;margin:0;border:0;min-width:0}
legend {padding:0;margin-bottom:5px}
.filters {display:flex;flex-wrap:wrap;gap:5px}
.filter {display:inline-flex;align-items:center;gap:5px;border:1px solid var(--line);border-radius:5px;padding:3px 7px;font-size:12px;white-space:nowrap;cursor:pointer}
.filter:hover {background:var(--hover)}
.filter input {margin:0;accent-color:#66cfbf}
.filter:has(input:checked) {color:var(--accent);background:#172d32;border-color:#3a5e5d}
.columns,.item {display:grid;grid-template-columns:minmax(0,1.4fr) minmax(3.4em,.42fr) minmax(158px,1.02fr) minmax(0,.89fr);align-items:center;gap:10px}
.columns {padding:6px 13px 6px 16px;color:var(--muted);font-size:12px;background:#111a25;border-bottom:1px solid var(--line)}
.size-heading small {display:block;font-size:10px}
.item-size {font-size:12px;line-height:1.5;overflow-wrap:anywhere}
.item-size > span {display:block}
.home-size {color:var(--accent)}
.sr-only {position:absolute;width:1px;height:1px;padding:0;margin:-1px;overflow:hidden;clip-path:inset(50%);white-space:nowrap;border:0}
#items {list-style:none;margin:0;padding:0}
#items li+li {border-top:1px solid #253341}
.item {width:100%;text-align:left;background:none;border:0;border-left:3px solid transparent;padding:7px 13px;min-height:51px}
.item:hover {background:var(--hover)}
.item[aria-pressed=true] {background:#1b333d;border-color:var(--accent)}
.item:focus-visible {outline-offset:-3px}
.item-main {display:flex;gap:9px;align-items:center;min-width:0}
.item-name,.item-id {display:block;overflow-wrap:anywhere}
.item-name {font-size:14px;font-weight:630}
.item-id {font-size:11px;color:var(--muted)}
.icon {display:inline-grid;place-items:center;flex:none;width:31px;height:31px;border-radius:6px;color:var(--icon,#b3d5dc);background:#24313d;border:1px solid #425162;font-weight:650}
.family {color:var(--muted);font-size:12px;overflow-wrap:anywhere}
.inline-family {display:none}
.tags {display:flex;flex-wrap:wrap;gap:4px}
.tag {display:inline-block;padding:1px 5px;border:1px solid #364758;background:#1a2734;border-radius:4px;color:#bdd0e3;font-size:11px;white-space:nowrap}
.tag-room {color:var(--accent);border-color:#3a5e5d;background:#172e33}
.tag-held {color:#d9caff;border-color:#5c4d7b;background:#27243b}
.tag-electronic {color:var(--amber);border-color:#665639;background:#2e2a23}
.empty {padding:24px 14px;color:var(--muted)}
.inspector {position:sticky;top:10px}
#detail {max-height:max(430px,calc(100dvh - 72px));overflow:auto;scrollbar-color:#40566b var(--surface)}
.detail-title {display:flex;align-items:center;gap:11px}
.detail-title .icon {width:42px;height:42px;font-size:20px}
.detail-title h3 {font-size:21px;line-height:1.2;overflow-wrap:anywhere}
.detail-meta {margin-top:4px;color:var(--muted);font-size:12px;overflow-wrap:anywhere}
.detail-hero {padding:14px}
.detail-hero .tags {margin-top:10px}
.brief {margin-top:8px;color:#c4d0dc}
.section {padding:11px 14px;border-top:1px solid var(--line)}
.section h3 {margin-bottom:6px;color:#dbe6f2}
.facts {display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);column-gap:12px;row-gap:3px}
.fact {min-width:0;padding:4px 0;border-top:1px solid #253341}
.fact dt {font-size:12px;color:var(--muted)}
.fact dd {overflow-wrap:anywhere}
.wide {grid-column:1/-1}
.conditions,.maps {width:100%;border-collapse:collapse;text-align:left;margin-top:7px;font-size:12px}
th,td {border-bottom:1px solid var(--line);padding:5px 7px;vertical-align:top;overflow-wrap:anywhere}
th {color:var(--muted);font-weight:600}
.detail-note {margin:5px 0;color:var(--muted);font-size:12px}
.media-grid {display:grid;grid-template-columns:minmax(0,1fr);gap:8px;margin-top:8px}
.media-card {margin:0;border:1px solid var(--line);border-radius:6px;background:#0e1621;overflow:hidden}
.media-card img {display:block;width:100%;max-height:240px;object-fit:contain;background:#dfeef2}
.media-card figcaption {padding:6px 8px;color:var(--muted);font-size:11px;overflow-wrap:anywhere}
.media-card a {display:block}
.location-list {display:grid;gap:7px}
.location-row {padding:7px 8px;background:#111a25;border:1px solid var(--line);border-radius:5px}
.location-row strong {display:block;color:var(--text)}
.location-row code {display:block;font-size:11px;color:var(--muted);margin-top:2px}
.price-table {width:100%;border-collapse:collapse;text-align:left;font-size:12px;margin-top:7px}
.price-table td,.price-table th {padding:5px 7px;border-bottom:1px solid var(--line)}
.price-table td:last-child,.price-table th:last-child {text-align:right;color:var(--amber);font-family:var(--mono)}
details {margin-top:7px}
summary {color:var(--blue);cursor:pointer}
.maps td:last-child,.maps th:last-child {text-align:right}
.references {margin-bottom:16px}
.reference-list {display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:8px 16px;list-style:none;padding:0 14px 14px;margin:0}
.reference-list li {min-width:0;padding:7px 0;border-top:1px solid var(--line)}
.reference-list a {font-weight:630;display:block}
.reference-list code {display:block;font-size:11px;color:var(--muted);overflow-wrap:anywhere}
.flow {margin-top:16px}
.flow-intro {padding:10px 14px;color:var(--muted)}
.steps {display:grid;grid-template-columns:repeat(4,minmax(0,1fr));list-style:none;padding:0;margin:0;border-top:1px solid var(--line)}
.step {min-width:0;padding:13px 14px}
.step+.step {border-left:1px solid var(--line)}
.step-index {color:var(--accent);font-size:12px;display:block;margin-bottom:4px}
.step p {margin-top:5px;color:var(--muted);font-size:13px}
.command {margin:8px 0 5px;white-space:pre-wrap;overflow-wrap:anywhere;padding:7px 8px;background:#0e1621;border:1px solid var(--line);border-radius:5px;line-height:1.45;font-size:12px}
.copy-status {margin:7px 14px 10px;color:var(--accent);min-height:1.4em;font-size:12px}
footer {padding:13px 0 24px;color:var(--muted);font-size:12px}
@media(max-width:1100px) {.frame {padding-inline:18px}.steps {grid-template-columns:repeat(2,minmax(0,1fr))}.step:nth-child(3) {border-left:0}.step:nth-child(n+3) {border-top:1px solid var(--line)}}
@media(max-width:1000px) {.workspace {grid-template-columns:minmax(0,1fr)}.inspector {position:static}#detail {max-height:none}#items {max-height:420px;overflow:auto}.hero {padding-top:18px}}
@media(max-width:620px) {.columns,.item {grid-template-columns:minmax(0,1fr) minmax(158px,.85fr)}.columns > :is(.family-heading,.tags-heading),.item > .family {display:none}.item .tags {grid-column:1/-1}.inline-family {display:block}}
@media(max-width:520px) {.frame {padding-inline:10px}.metrics {grid-template-columns:repeat(2,minmax(0,1fr))}.steps {grid-template-columns:minmax(0,1fr)}.step+.step {border-left:0;border-top:1px solid var(--line)}.facts {column-gap:8px}}
</style>
</head>
<body>
<a class="skip" href="#catalog">跳到收藏品目录</a>
<header class="top"><div class="frame">
  <div class="brand"><span class="brand-mark mono">SEA</span><span>资产工作台</span></div>
  <nav aria-label="页面导航"><a href="#references">设计资料</a><a href="#catalog">收藏目录</a><a href="#detail-panel">单件检查</a><a href="#workflow">制作流程</a></nav>
</div></header>
<main class="frame">
  <div class="hero">
    <div><p class="eyebrow mono">SEA-KEEPSAKE / 收藏品工作区</p><h1>收藏品总表 <span class="muted">/</span> 制作总控</h1>
    <p class="subtitle">逐件查尺寸、品相与能力，核对来源和运行包装，再到终端执行制作命令。</p></div>
    <span class="badge">离线快照 · 只读</span>
  </div>
  <section class="panel references" id="references" aria-labelledby="references-title">
    <div class="panel-head"><h2 id="references-title">设计资料 · SEA-KEEPSAKE</h2><span class="mono hint">正式规范 / 权威来源</span></div>
    <p class="flow-intro">设计规则以独立 spec 为准，实施证据看 ledger；本页是总表与资产记录的只读快照。链接打开本机项目文件；若预览器限制本地链接，可在编辑器打开下方所列项目相对路径。</p>
    <ul class="reference-list">@@DASHBOARD_REFERENCES@@</ul>
  </section>
  <dl class="metrics" aria-label="总表统计">
    <div class="metric"><dt>基础收藏品</dt><dd id="total">—</dd></div>
    <div class="metric"><dt>房间内使用</dt><dd id="room-total">—</dd></div>
    <div class="metric"><dt>随身使用</dt><dd id="held-total">—</dd></div>
    <div class="metric"><dt>电子件</dt><dd id="electronic-total">—</dd></div>
  </dl>
  <div class="workspace">
    <section class="panel" id="catalog" aria-labelledby="catalog-title">
      <div class="panel-head"><h2 id="catalog-title">01 / 收藏目录</h2><span class="mono result" id="count" role="status" aria-atomic="true"></span></div>
      <div class="toolbar">
        <div class="search"><label for="query">搜索</label><input id="query" type="search" placeholder="名称、物品 ID、资产 ID、族" autocomplete="off"><button type="button" class="simple" id="reset">清空筛选</button></div>
        <fieldset><legend class="hint">能力筛选 · 可多选，满足全部选中项</legend><div class="filters" id="filters"></div></fieldset>
      </div>
      <div class="columns" aria-hidden="true"><span>物件 / 基础 ID</span><span class="family-heading">族</span><span class="size-heading">宽 × 高 × 深<small>原模型 cm / 海底与房间 m</small></span><span class="tags-heading">能力 / 标记</span></div>
      <ul id="items" aria-label="收藏品搜索结果"></ul>
      <p class="empty" id="no-results" hidden>没有符合条件的收藏品。可清空搜索或取消部分筛选。</p>
      <noscript><p class="empty">请启用 JavaScript 以显示此离线文件内的目录和详情。</p></noscript>
    </section>
    <section class="panel inspector" id="detail-panel" aria-labelledby="detail-label">
      <div class="panel-head"><h2 id="detail-label">02 / 单件检查</h2><span id="selected-model" class="mono hint"></span></div>
      <div id="detail" role="region" aria-label="选中收藏品的详情" tabindex="0"></div>
    </section>
  </div>
  <section class="panel flow" id="workflow" aria-labelledby="workflow-title">
    <div class="panel-head"><h2 id="workflow-title">03 / 制作流程</h2><span class="mono hint">CLI · 4 步</span></div>
    <p class="flow-intro">在项目根目录 <code id="root"></code> 执行。示例使用当前登记版本的下一版；若目标已占用，改用更高的空闲版本。浏览器只显示和拷贝文本，不执行命令，不改仓库。</p>
    <ol class="steps">
      <li class="step"><span class="step-index mono">STEP 01</span><h3>立项 · 生成升级方案</h3><p>先核对 ID、原模型尺寸、造型、能力和获取约束。已登记件用 plan 生成升级方案；新增件先确定独立模型键和版本。</p><pre class="command"><code id="plan"></code></pre><button type="button" class="simple" data-copy="plan">复制 plan 命令</button></li>
      <li class="step"><span class="step-index mono">STEP 02</span><h3>准备 · 工程外制作</h3><p>prepare 创建候选目录并打印路径；新增件用新模型键并提供 <code>--name</code>、<code>--family</code>。编辑工作单和 Blender 源，再以候选路径运行 <code>build</code> 导出 GLB、导入设置及包装，不覆盖现行资产。</p><pre class="command"><code id="prepare"></code></pre><button type="button" class="simple" data-copy="prepare">复制 prepare 命令</button></li>
      <li class="step"><span class="step-index mono">STEP 03</span><h3>检查 · 验证候选</h3><p>inspect 查询正式登记件；候选用 <code>verify</code> 加候选路径校验产物与哈希，再导入试装，验证手持、碰撞和适用品相的交互。</p><pre class="command"><code id="inspect"></code></pre><button type="button" class="simple" data-copy="inspect">复制 inspect 命令</button></li>
      <li class="step"><span class="step-index mono">STEP 04</span><h3>人工审阅 · 手动晋升</h3><p>评审通过后再把候选按版本手动接入物品配置、运行包装和 items 分账本，复跑专项验证，重新生成总表。本页面不会晋升资产。</p></li>
    </ol>
    <p class="copy-status" id="copy-status" role="status"></p>
  </section>
  <footer>SEA-KEEPSAKE · 来自生成时的物品数据、资产分账本与 manifest；不代表浏览器重新测量或验证。</footer>
</main>
<script type="application/json" id="dashboard-data">@@DASHBOARD_DATA@@</script>
<script>
'use strict';
const $ = (id) => document.getElementById(id);
const {root, rows} = JSON.parse($('dashboard-data').textContent);
const number = new Intl.NumberFormat('zh-CN', {maximumFractionDigits: 3});
const conditions = [['intact', '完好', ''], ['worn', '老旧', '_worn'], ['broken', '破损', '_broken'], ['repaired', '已修复', '_repaired']];
const stageLabels = {runtime_asset_verified: '运行资产已验证'};
const capDefs = [
  ['place_room', '房间陈设', '陈设'], ['supports_place', '可作底座', '底座', 'tag-room'], ['mount', '手持展示', '手持展示'], ['throw', '可抛出', '抛出'],
  ['room_use', '房间使用', '房间使用', 'tag-room'], ['held_use', '随身使用', '随身使用', 'tag-held'],
  ['display_only', '纯陈设', '纯陈设'], ['electronic', '电子件', '电子件', 'tag-electronic'],
];
function has(row, key) {
  const cap = row.capabilities ?? {};
  if (key === 'display_only') return Boolean(cap.place_room && !cap.supports_place && !cap.room_use && !cap.held_use);
  if (key === 'electronic') return row.electronic === true;
  return Boolean(cap[key]);
}
function node(tag, text, cls) {
  const el = document.createElement(tag);
  if (text != null) el.textContent = text;
  if (cls) el.className = cls;
  return el;
}
function value(x) { return x == null || x === '' ? '—' : typeof x === 'number' ? number.format(x) : String(x); }
function metres(x) { return typeof x === 'number' ? `${x} m` : '—'; }
function vector(x) { return Array.isArray(x) && x.length ? `[${x.join(', ')}] m` : '—'; }
function dimensions(size, unit) {
  if (!Array.isArray(size) || size.length !== 3) return '—';
  const cm = unit === 'cm';
  return `${size.map((edge) => (edge * (cm ? 100 : 1)).toFixed(cm ? 1 : 2)).join(' × ')} ${unit}`;
}
function itemSizes(row) {
  const sizes = node('span', null, 'item-size mono');
  const base = node('span');
  const home = node('span', null, 'home-size');
  base.append(node('span', '原模型宽高深：', 'sr-only'), dimensions(row.dimensions.model_size_m, 'cm'));
  home.append(node('span', '海底与房间宽高深：', 'sr-only'), row.dimensions.home_size_m ? dimensions(row.dimensions.home_size_m, 'm') : '无家园展示');
  sizes.append(base, home);
  return sizes;
}
function symbol(row) {
  const el = node('span', row.icon || '物', 'icon');
  el.setAttribute('aria-hidden', 'true');
  if (/^#[0-9a-f]{6}$/i.test(row.color)) el.style.setProperty('--icon', row.color);
  return el;
}
function tags(row, compact = false) {
  const el = node('span', null, 'tags');
  for (const [key, , label, cls] of capDefs) {
    if (compact && key === 'display_only') continue;
    if (has(row, key)) el.append(node('span', label, cls ? `tag ${cls}` : 'tag'));
  }
  if (!el.childElementCount) el.append(node('span', '—', 'muted'));
  return el;
}
function section(title) {
  const el = node('section', null, 'section');
  el.append(node('h3', title));
  return el;
}
function facts(entries) {
  const el = node('dl', null, 'facts');
  for (const [label, contents, wide = false, asCode = false] of entries) {
    const cell = node('div', null, wide ? 'fact wide' : 'fact');
    const dd = node('dd');
    dd.append(asCode ? node('code', value(contents)) : document.createTextNode(value(contents)));
    cell.append(node('dt', label), dd);
    el.append(cell);
  }
  return el;
}
function table(headers, bodyRows, cls) {
  const el = node('table', null, cls);
  const head = el.createTHead().insertRow();
  for (const header of headers) {
    const th = node('th', header);
    th.scope = 'col';
    head.append(th);
  }
  const body = el.createTBody();
  for (const fields of bodyRows) {
    const tr = body.insertRow();
    fields.forEach((field) => tr.insertCell().append(field));
  }
  return el;
}
function shellArg(x) {
  const text = String(x);
  return /^[a-z0-9_./-]+$/i.test(text) && !text.startsWith('-') ? text : "'" + text.replaceAll("'", "'\\''") + "'";
}
function setCommands(row) {
  const key = row ? shellArg(row.id) : null;
  const registered = /^v(\d{3})$/.exec(row?.asset?.version ?? '');
  const next = registered ? Number(registered[1]) + 1 : 0;
  const version = next > 1 && next <= 999 ? `v${String(next).padStart(3, '0')}` : null;
  const cli = 'python3 scripts/collectibles.py';
  const empty = '选择一件收藏品后显示命令';
  const unavailable = '未能从登记版本推导有效的下一版，请先核对 items 分账本。';
  $('plan').textContent = key ? (version ? `${cli} plan ${key} --version ${version}` : unavailable) : empty;
  $('prepare').textContent = key ? (version ? `${cli} prepare ${key} --version ${version}` : unavailable) : empty;
  $('inspect').textContent = key ? `${cli} inspect ${key}` : empty;
  $('copy-status').textContent = '';
  for (const button of document.querySelectorAll('[data-copy]')) {
    button.hidden = !key || (!version && button.dataset.copy !== 'inspect');
  }
}
function useFor(use, key) {
  if (!use) return '未配置';
  if (!Array.isArray(use.conditions)) return '未注明适用品相';
  return use.conditions.includes(key === 'repaired' ? 'intact' : key) ? '可用' : '不可用';
}
function useLabel(use) {
  if (!use) return '未配置';
  return use.label && use.id ? `${use.label}（${use.id}）` : value(use.label || use.id);
}
function renderDetail(row) {
  const target = $('detail');
  target.replaceChildren();
  target.scrollTop = 0;
  $('selected-model').textContent = row?.model ?? '';
  setCommands(row);
  if (!row) {
    target.append(node('p', rows.length ? '没有匹配项可查看。' : '本次快照没有收藏品记录。', 'empty'));
    return;
  }
  const cap = row.capabilities ?? {}, asset = row.asset ?? {}, m = row.manifest ?? {}, dive = row.dive ?? {};
  const detailHead = node('div', null, 'detail-hero');
  const title = node('div', null, 'detail-title');
  const names = node('div');
  names.append(node('h3', row.label || row.id), node('p', `${value(row.family)} · ${value(row.asset_id)}`, 'detail-meta mono'));
  title.append(symbol(row), names);
  detailHead.append(title, tags(row));
  if (row.brief) detailHead.append(node('p', row.brief, 'brief'));

  const media = row.media ?? {};
  const gallery = section('截图与位置');
  const mediaGrid = node('div', null, 'media-grid');
  if (media.model_image) {
    const figure = node('figure', null, 'media-card');
    const link = node('a'); link.href = media.model_image; link.target = '_blank';
    const image = node('img'); image.src = media.model_image; image.alt = `${row.label || row.id} 正式模型截图`; image.loading = 'lazy';
    link.append(image); figure.append(link, node('figcaption', `正式包装模型 · ${row.asset?.version || '当前登记版本'}`)); mediaGrid.append(figure);
  }
  if (Array.isArray(media.location_images)) {
    for (const imagePath of media.location_images) {
      const figure = node('figure', null, 'media-card');
      const link = node('a'); link.href = imagePath; link.target = '_blank';
      const image = node('img'); image.src = imagePath; image.alt = `${row.label || row.id} 家园海底收集位置实拍`; image.loading = 'lazy';
      link.append(image); figure.append(link, node('figcaption', '家园海底分组位置实拍（同组固定点）')); mediaGrid.append(figure);
    }
  }
  if (!mediaGrid.childElementCount) mediaGrid.append(node('p', '暂无本批截图；可按制作记录重新生成。', 'detail-note'));
  gallery.append(mediaGrid);
  const fixedRows = Array.isArray(media.fixed) ? media.fixed : [];
  if (fixedRows.length) {
    const fixed = node('div', null, 'location-list');
    fixedRows.forEach((location) => {
      const item = node('div', null, 'location-row');
      item.append(node('strong', `固定点 · ${location.group_label} · ${location.condition === 'intact' ? '完好' : location.condition === 'worn' ? '老旧' : '破损'}`),
        node('code', `${location.marker} · ${location.grid} · XYZ ${location.position_m.map((x) => Number(x).toFixed(2)).join(', ')} m`));
      fixed.append(item);
    });
    gallery.append(fixed);
  }

  const modelSize = row.dimensions.model_size_m, homeSize = row.dimensions.home_size_m;
  const sizing = section('尺寸 · 宽 × 高 × 深');
  sizing.append(facts([
    ['原模型（手持、其他海域）', dimensions(modelSize, 'cm')],
    ['家园海底与房间陈设', homeSize ? dimensions(homeSize, 'm') : '无家园展示'],
    ...(homeSize ? [['海底与房间最长边', `${Math.max(...homeSize).toFixed(2)} m`]] : []),
  ]));
  sizing.append(node('p', '按模型局部 X/Y/Z 的可见外形测量，不含碰撞形状。家园海底的定点物、自然刷新物与房间陈设按同一尺寸等比放大；手持、岸上和水下丢出物仍用原尺寸；室内落物使用房间展示尺寸。', 'detail-note'));

  const behavior = section('能力、售价与品相');
  const mount = cap.mount === 'right_hand' ? '右手（right_hand）' : value(cap.mount);
  const prices = Array.isArray(row.prices) ? row.prices : [];
  behavior.append(facts([
    ['物品基 ID', row.id, false, true], ['基础估价（仅数据层）', row.sell],
    ['单件质量', typeof row.mass === 'number' ? `${value(row.mass)} kg` : '—'], ['叠加上限', row.stack],
    ['陈设 / 抛出', `${cap.place_room ? '可陈设' : '不可陈设'} / ${cap.throw ? '可抛出' : '不可抛出'}`],
    ['可作底座', cap.supports_place === true ? '是 · 顶面须通过承托检查' : '否'],
    ['手持展示挂点', mount], ['房间内使用', useLabel(cap.room_use)], ['随身使用', useLabel(cap.held_use)],
  ]));
  const weights = Object.entries(dive.weights ?? {});
  const mapCount = weights.filter(([, weight]) => typeof weight === 'number' && weight > 0).length;
  behavior.append(table(['品相 / 物品 ID', '潜水自然刷新', '房间使用', '随身使用'], conditions.map(([key, label]) => [
    `${label} · `, key === 'repaired' ? '仅阿海修理' : !mapCount ? '未配置' : (row.electronic === true && key === 'intact' ? '不抽取' : '可抽取'),
    useFor(cap.room_use, key), useFor(cap.held_use, key),
  ]), 'conditions'));
  const conditionRows = behavior.querySelector('tbody').rows;
  conditions.forEach(([, , suffix], i) => conditionRows[i].cells[0].append(node('code', `${row.id}${suffix}`)));
  behavior.append(node('p', '手持展示只是装配外观，不等于随身使用；四种品相共用模型。刷新限制不改变玩家物品原有品相。', 'detail-note'));
  if (row.repair) {
    const materials = grade => Object.entries(row.repair[grade]).map(([id, n]) => `${id} × ${n}`).join('、');
    behavior.append(facts([['阿海检查', row.repair.inspect], ['老旧用料', materials('worn')],
      ['破损用料', materials('broken')], ['修好后', row.repair.reply]]));
  }
  if (prices.length) {
    behavior.append(table(['品相 / 出货 ID', '出售价格'], prices.map((price) => [
      `${price.label} · ${price.id}`,
      `¥${value(price.price)} 瓶盖`,
    ]), 'price-table'));
    behavior.append(node('p', '出售规则：从背包显式放入出货箱，07:00 结算；不同品相不合并，价格直接取对应品相 ID。已摆放陈设须先收回背包。', 'detail-note'));
  }

  const acquisition = section('潜水获取');
  acquisition.append(facts([
    ['有抽取权重的地图数', weights.length ? `${mapCount} / ${weights.length} 张` : '—'],
    ['获取排序值', dive.rank],
  ]));
  if (weights.length) {
    const fold = node('details');
    fold.append(node('summary', '查看各地图抽取权重'), table(['地图 ID', '权重'], weights.map(([map, weight]) => [node('code', map), value(weight)]), 'maps'));
    acquisition.append(fold, node('p', '权重是自然刷新池配置，不等于掉率；固定点与自然刷新位置是两套来源，不相互重置。', 'detail-note'));
  }
  const natural = Array.isArray(media.natural) ? media.natural : [];
  if (natural.length) {
    acquisition.append(node('h3', '自然刷新位置'));
    acquisition.append(table(['地图 / 开放范围', '权重', '地图截图'], natural.map((place) => {
      const label = `${place.map_label} · ${place.scope === 'default_source' ? '正式来源' : '目录来源'}`;
      const image = place.atlas_image ? (() => { const link = node('a', '查看地图'); link.href = place.atlas_image; link.target = '_blank'; return link; })() : node('span', '—');
      return [node('span', label), value(place.weight), image];
    }), 'maps'));
  }

  const paths = section('资产来源与运行包装');
  const stage = stageLabels[asset.stage] ? `${stageLabels[asset.stage]}（${asset.stage}）` : asset.stage;
  paths.append(facts([
    ['登记版本', asset.version, false, true], ['登记阶段', stage],
    ['Blender 源', asset.source ?? m.source, true, true], ['运行模型 GLB', asset.runtime_path ?? m.runtime_path, true, true],
    ['PackedScene（仓库路径）', asset.prefab ?? m.prefab, true, true], ['PackedScene（运行引用）', row.prefab ?? m.godot_scene, true, true],
    ['Manifest', asset.manifest ?? m.manifest, true, true], ['授权', asset.license ?? m.license, true, true],
  ]));
  const geometry = section('实测几何 · manifest');
  const collision = m.collision ?? {};
  geometry.append(facts([
    ['实测三角面', m.triangles], ['碰撞形状', collision.type, false, true],
    ['手持锚点 XYZ', vector(m.hold_position_m), true], ['碰撞中心 XYZ', vector(collision.position_m), true],
    ...(Array.isArray(collision.size_m) ? [['碰撞尺寸 XYZ', vector(collision.size_m), true]] : []),
    ...(typeof collision.radius_m === 'number' ? [['碰撞半径', metres(collision.radius_m)]] : []),
    ...(typeof collision.height_m === 'number' ? [['碰撞高度', metres(collision.height_m)]] : []),
    ['Godot 边界最小 XYZ', vector(m.godot_bounds?.[0]), true], ['Godot 边界最大 XYZ', vector(m.godot_bounds?.[1]), true],
  ]));
  if (m.rotor) {
    geometry.append(facts([
      ['独立旋转网格', m.rotor.node, true, true],
      ['旋转中心 XYZ', vector(m.rotor.center_m), true],
      ['旋转轴 XYZ（单位向量）', Array.isArray(m.rotor.axis_m) ? `[${m.rotor.axis_m.map(value).join(', ')}]` : '—', true],
    ]));
  }
  target.append(detailHead, gallery, sizing, behavior, acquisition, paths, geometry);
}

let selected = null;
const filterChecks = new Map();
for (const [key, label] of capDefs) {
  const input = node('input');
  input.type = 'checkbox';
  input.addEventListener('change', renderList);
  filterChecks.set(key, input);
  const wrapper = node('label', null, 'filter');
  wrapper.append(input, document.createTextNode(label));
  $('filters').append(wrapper);
}
function updateSelection(row) {
  if (row === selected) return;
  selected = row;
  renderDetail(row);
  for (const button of $('items').querySelectorAll('button')) {
    button.setAttribute('aria-pressed', String(button.dataset.id === selected?.id));
  }
}
function renderList() {
  const query = $('query').value.normalize('NFKC').trim().toLowerCase().split(/\s+/).filter(Boolean);
  const required = [...filterChecks].filter(([, input]) => input.checked).map(([key]) => key);
  const matches = rows.filter((row) => {
    const haystack = [row.label, row.id, row.asset_id, row.family, row.model].join(' ').normalize('NFKC').toLowerCase();
    return query.every((token) => haystack.includes(token)) && required.every((key) => has(row, key));
  });
  const list = $('items');
  list.replaceChildren();
  if (!matches.includes(selected)) updateSelection(matches[0] ?? null);
  $('count').textContent = `显示 ${matches.length} / ${rows.length} 件`;
  $('no-results').hidden = matches.length !== 0 || rows.length === 0;
  for (const row of matches) {
    const item = node('li');
    const button = node('button', null, 'item');
    button.type = 'button';
    button.dataset.id = row.id;
    button.setAttribute('aria-controls', 'detail');
    button.setAttribute('aria-pressed', String(row === selected));
    const main = node('span', null, 'item-main');
    const names = node('span');
    names.append(node('span', row.label || row.id, 'item-name'), node('span', row.id, 'item-id mono'),
      node('span', value(row.family), 'family inline-family'));
    main.append(symbol(row), names);
    button.append(main, node('span', value(row.family), 'family'), itemSizes(row), tags(row, true));
    button.addEventListener('click', () => updateSelection(row));
    item.append(button);
    list.append(item);
  }
}
$('query').addEventListener('input', renderList);
$('reset').addEventListener('click', () => {
  $('query').value = '';
  for (const input of filterChecks.values()) input.checked = false;
  renderList();
  $('query').focus();
});
for (const button of document.querySelectorAll('[data-copy]')) {
  button.addEventListener('click', async () => {
    const code = $(button.dataset.copy);
    try {
      await navigator.clipboard.writeText(code.textContent);
      $('copy-status').textContent = '命令已复制。';
    } catch {
      const range = document.createRange();
      range.selectNodeContents(code);
      const selection = window.getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      $('copy-status').textContent = '浏览器未授予剪贴板权限，已选中命令，可用键盘复制。';
    }
  });
}
$('root').textContent = root;
$('total').textContent = rows.length;
$('room-total').textContent = rows.filter((row) => has(row, 'room_use')).length;
$('held-total').textContent = rows.filter((row) => has(row, 'held_use')).length;
$('electronic-total').textContent = rows.filter((row) => has(row, 'electronic')).length;
renderDetail(null);
renderList();
</script>
</body>
</html>
"""
