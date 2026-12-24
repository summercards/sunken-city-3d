/* 晴空水巷 · 设计中心：索引导航 + 轻量 Markdown 阅读器。数据由 web/tools/build_portal.py 生成。 */
(() => {
  'use strict';

  const M = window.SEA_PORTAL_DATA;
  if (!M) {
    console.error('portal manifest missing: web/portal/manifest.js');
    return;
  }

  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const STATUS_CLASS = { implemented: 'im', partial: 'pa', planned: 'pl', verified: 'im', blocked: 'bl' };
  const STATUS_SHORT = { implemented: '已实现', partial: '部分实现', planned: '规划中', verified: '已验收', blocked: '受阻' };

  function slugify(text) {
    return String(text || '')
      .replace(/!\[([^\]]*)\]\([^)]*\)/g, '$1')
      .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
      .replace(/<[^>]+>/g, '')
      .trim().toLowerCase()
      .replace(/[^\p{L}\p{N} _-]/gu, '')
      .replace(/ /g, '-');
  }

  function resolveDoc(fromPath, target) {
    const clean = String(target || '').split('#')[0].split('?')[0];
    if (!clean) return fromPath;
    try {
      const base = new URL('https://sea.local/' + fromPath);
      const url = new URL(clean, base);
      return decodeURIComponent(url.pathname.replace(/^\//, ''));
    } catch (e) {
      return clean;
    }
  }

  /* ---------------- 主角信息与统计 ---------------- */
  function renderHero() {
    const stats = M.stats || {};
    $('#stat-features').textContent = stats.features ?? M.features.length;
    $('#stat-docs').textContent = stats.docs ?? M.docIndex.length;
    $('#stat-systems').textContent = stats.systems ?? 0;
    $('#stat-specs').textContent = stats.featureSpecs ?? 0;
    $('#hero-synced').textContent = 'SYNC ' + String(M.generatedAt || '—').slice(0, 10);
    const order = ['implemented', 'partial', 'planned', 'verified', 'blocked'];
    const labels = { implemented: '已实现待完整验收', partial: '部分实现', planned: '规划中', verified: '已验收', blocked: '受阻' };
    const boxes = order.filter((k) => (stats.status || {})[k]).map((k) =>
      `<span class="status-chip st-${k}">${labels[k]} ${stats.status[k]}</span>`
    );
    $('#hero-status').innerHTML = boxes.join('');
  }

  /* ---------------- 系统设定卡片 ---------------- */
  function renderSystems() {
    const cards = M.systems.map((s) => {
      const quick = (s.quick || []).map((q) =>
        `<button type="button" class="quick-link" data-open-doc="${esc(s.source)}" data-anchor="${esc(q.anchor)}">${esc(q.label)}</button>`
      ).join('');
      const tags = (s.tags || []).map((t) => `<span class="tag">${esc(t)}</span>`).join('');
      return `<article class="system-card">
        <p class="section-kicker">${esc(s.kicker)}</p>
        <h3>${esc(s.title)}</h3>
        <p>${esc(s.desc)}</p>
        ${quick ? `<div class="quick-row">${quick}</div>` : ''}
        ${tags ? `<div class="tag-row">${tags}</div>` : ''}
        <button type="button" class="system-open" data-open-doc="${esc(s.source)}"><span>阅读全文 · ${esc(s.source)}</span><span aria-hidden="true">→</span></button>
      </article>`;
    }).join('');
    $('#system-grid').innerHTML = cards;
  }

  /* ---------------- 规范与专题 ---------------- */
  function renderGuides() {
    const row = (g) => `<button type="button" class="guide-card" data-open-doc="${esc(g.source)}">
      <span><strong>${esc(g.title)}</strong><small>${esc(g.desc)}</small></span>
      <span class="arrow" aria-hidden="true">→</span></button>`;
    $('#standard-list').innerHTML = M.standards.map(row).join('');
    $('#topic-list').innerHTML = M.topics.map(row).join('');
  }

  /* ---------------- 功能索引 ---------------- */
  const featureState = { status: 'all', group: 'all', query: '' };

  function renderFeatureToolbar() {
    const counts = M.stats.status || {};
    const total = M.features.length;
    const statusOrder = [['all', '全部', total], ['implemented', '已实现', counts.implemented || 0],
      ['partial', '部分实现', counts.partial || 0], ['planned', '规划中', counts.planned || 0]];
    if (counts.verified) statusOrder.push(['verified', '已验收', counts.verified]);
    if (counts.blocked) statusOrder.push(['blocked', '受阻', counts.blocked]);
    $('#status-chips').innerHTML = statusOrder.map(([key, label, n]) =>
      `<button type="button" class="chip${key === 'all' ? ' is-active' : ''}" data-status="${key}" aria-pressed="${key === 'all'}">${label} <span>${n}</span></button>`
    ).join('');
    $('#group-select').innerHTML = '<option value="all">全部系统分组（' + M.features.length + '）</option>' +
      M.groups.map((g) => `<option value="${esc(g)}">${esc(g)}（${M.groupCounts[g]}）</option>`).join('');
  }

  function renderFeatures() {
    const html = M.features.map((f) => {
      const deps = (f.dependencies || []).length
        ? `<div class="feature-meta">前置：${(f.dependencies || []).map(esc).join('、')}</div>`
        : '<div class="feature-meta">前置：无（基础功能）</div>';
      const owner = f.owner ? `<div class="feature-meta">所有者：${esc(f.owner)}</div>` : '';
      return `<article class="feature-card" data-status="${esc(f.status)}" data-group="${esc(f.group)}"
          data-search="${esc([f.id, f.name, f.group, f.brief, f.owner, (f.dependencies || []).join(' ')].join(' ').toLowerCase())}">
        <div class="feature-top">
          <span class="feature-id">${esc(f.id)}</span>
          <span class="pill pill-${esc(f.status)}">${esc(f.statusLabel)}</span>
        </div>
        <h3>${esc(f.name)}</h3>
        <div class="feature-group">${esc(f.group)}</div>
        <p class="feature-brief">${esc(f.brief || '暂无摘要，请打开设计条款阅读。')}</p>
        ${deps}${owner}
        <div class="feature-foot">
          <button type="button" class="doc-btn is-primary" data-open-doc="${esc(f.spec)}">设计条款</button>
          <button type="button" class="doc-btn" data-open-doc="${esc(f.ledger)}">实施账本</button>
          <button type="button" class="doc-btn" data-open-gdd="${esc(f.id.toLowerCase())}">GDD ↗</button>
        </div>
      </article>`;
    }).join('');
    $('#feature-grid').innerHTML = html;
  }

  function applyFeatureFilter() {
    const q = featureState.query.trim().toLowerCase();
    let shown = 0;
    $$('#feature-grid .feature-card').forEach((card) => {
      const okStatus = featureState.status === 'all' || card.dataset.status === featureState.status;
      const okGroup = featureState.group === 'all' || card.dataset.group === featureState.group;
      const okQuery = !q || card.dataset.search.includes(q);
      const visible = okStatus && okGroup && okQuery;
      card.classList.toggle('is-hidden', !visible);
      if (visible) shown += 1;
    });
    $('#feature-count').textContent = `显示 ${shown} / ${M.features.length} 个`;
    $('#feature-empty').hidden = shown > 0;
  }

  /* ---------------- 框架总览 ---------------- */

  function renderInline(text, ctxPath) {
    const codeSpans = [];
    const anchors = [];
    const breaks = [];
    // Protect inline raw HTML anchors and <br> before escaping.
    let s = String(text).replace(/<a\s+id="([^"]+)"\s*><\/a>/g, (_, id) => {
      anchors.push(id);
      return `\u0000A${anchors.length - 1}\u0000`;
    }).replace(/<br\s*\/?>/gi, () => {
      breaks.push('<br>');
      return `\u0000B${breaks.length - 1}\u0000`;
    });
    s = esc(s);
    s = s.replace(/`([^`]+)`/g, (_, c) => {
      codeSpans.push(c);
      return `\u0000C${codeSpans.length - 1}\u0000`;
    });
    s = s.replace(/!\[([^\]]*)\]\(([^)\s]+)(?:\s+&quot;[^&]*&quot;)?\)/g, (m, alt, url) => {
      const raw = url.replace(/&amp;/g, '&');
      const target = resolveDoc(ctxPath, raw.split('#')[0]);
      const mapped = (M.previews || {})[target];
      if (mapped) return `<img class="doc-image" src="${esc(mapped)}" alt="${esc(alt || target)}">`;
      return alt ? `<span class="repo-file" title="${esc(target)}">[图：${alt}]</span>` : '';
    });
    s = s.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (m, label, url) => {
      const raw = url.replace(/&amp;/g, '&');
      if (/^https?:/i.test(raw)) return `<a class="external-link" href="${raw}" target="_blank" rel="noopener">${label}</a>`;
      if (/^mailto:/i.test(raw)) return `<a class="external-link" href="${raw}">${label}</a>`;
      if (raw.startsWith('#')) return `<a class="internal-link" href="#" data-open-anchor="${esc(raw.slice(1))}">${label}</a>`;
      const [file, frag] = raw.split('#');
      if (file && !/\.md$/i.test(file)) {
        const target = resolveDoc(ctxPath, file);
        const mapped = (M.previews || {})[target];
        if (mapped) return `<a class="doc-link" href="${esc(mapped)}" target="_blank" rel="noopener">${label}</a>`;
        if (/^web\/(?:index|story|sea-surface-grid|home)\.html$/i.test(target)) {
          const hash = frag ? '#' + frag : '';
          return `<a class="doc-link" href="./${esc(target.slice(4))}${esc(hash)}" target="_blank" rel="noopener">${label}</a>`;
        }
        return `<span class="repo-file" title="${esc(target)}">${label}</span>`;
      }
      const target = resolveDoc(ctxPath, raw);
      if (window.SEA_PORTAL_DOCS && window.SEA_PORTAL_DOCS.docs && !(target in window.SEA_PORTAL_DOCS.docs)) {
        return `<span class="missing-link" title="未收录：${esc(target)}">${label}</span>`;
      }
      // If it's a feature spec/ledger link, let the doc index handle it at click time.
      return `<a class="doc-link" href="#" data-actual-doc="${esc(file || ctxPath)}" data-frag="${esc(frag || '')}">${label}</a>`;
    });
    s = s.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>');
    s = s.replace(/~~([^~]+)~~/g, '<del>$1</del>');
    s = s.replace(/\u0000C(\d+)\u0000/g, (_, i) => `<code>${codeSpans[Number(i)]}</code>`);
    s = s.replace(/\u0000A(\d+)\u0000/g, (_, i) => `<span id="${esc(anchors[Number(i)])}" class="anchor"></span>`);
    s = s.replace(/\u0000B(\d+)\u0000/g, () => '<br>');
    return s;
  }

  function renderMarkdown(md, ctxPath) {
    const lines = String(md || '').replace(/\r\n?/g, '\n').split('\n');
    const out = [];
    let i = 0;
    let headingSeq = 0;
    const headingId = (text) => slugify(text);
    function inline(t) { return renderInline(t, ctxPath); }

    while (i < lines.length) {
      const line = lines[i];
      // fenced code
      const fm = line.match(/^\s*```(.*)$/);
      if (fm) {
        const lang = fm[1].trim().split(/\s+/)[0] || '';
        const buf = [];
        i += 1;
        while (i < lines.length && !/^\s*```\s*$/.test(lines[i])) { buf.push(lines[i]); i += 1; }
        i += 1;
        out.push(`<div class="code-block">${lang ? `<span class="code-lang">${esc(lang)}</span>` : ''}<pre><code>${esc(buf.join('\n'))}</code></pre></div>`);
        continue;
      }
      // raw <a id="..."></a>
      const am = line.trim().match(/^<a\s+id="([^"]+)"\s*><\/a>$/);
      if (am) {
        out.push(`<a id="${esc(am[1])}" class="anchor"></a>`);
        i += 1;
        continue;
      }
      // commented sections (feature control markers) – skip silently
      if (/^\s*<!--.*-->\s*$/.test(line)) { i += 1; continue; }
      // heading
      const hm = line.match(/^(#{1,6})\s+(.+?)\s*#*\s*$/);
      if (hm) {
        const level = hm[1].length;
        const text = hm[2].trim();
        let id = headingId(text);
        // avoid clashes with explicit anchors handled later
        const hid = id || ('section-' + (++headingSeq));
        out.push(`<h${level} id="${esc(hid)}">${inline(text)}</h${level}>`);
        i += 1;
        continue;
      }
      // hr
      if (/^\s*(?:-{3,}|\*{3,}|_{3,})\s*$/.test(line)) { out.push('<hr>'); i += 1; continue; }
      // table: header line with | and separator next
      if (/^\s*\|.*\|\s*$/.test(line) && i + 1 < lines.length && /^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)+\|?\s*$/.test(lines[i + 1])) {
        const splitRow = (l) => {
          let s = l.trim();
          if (s.startsWith('|')) s = s.slice(1);
          if (s.endsWith('|')) s = s.slice(0, -1);
          return s.split(/(?<!\\)\|/).map((c) => c.replace(/\\\|/g, '|').trim());
        };
        const head = splitRow(line);
        const align = splitRow(lines[i + 1]).map((c) => {
          const left = c.startsWith(':'), right = c.endsWith(':');
          return left && right ? 'center' : right ? 'right' : left ? 'left' : '';
        });
        i += 2;
        const rows = [];
        while (i < lines.length && /^\s*\|.*\|\s*$/.test(lines[i])) { rows.push(splitRow(lines[i])); i += 1; }
        const th = head.map((c, k) => `<th${align[k] ? ` class="align-${align[k]}"` : ''}>${inline(c)}</th>`).join('');
        const tb = rows.map((r) => `<tr>${head.map((_, k) => `<td${align[k] ? ` class="align-${align[k]}"` : ''}>${inline(r[k] ?? '')}</td>`).join('')}</tr>`).join('');
        out.push(`<div class="table-wrap"><table><thead><tr>${th}</tr></thead><tbody>${tb}</tbody></table></div>`);
        continue;
      }
      // blockquote (possibly multi-line, with blank quote lines)
      if (/^\s*>/.test(line)) {
        const buf = [];
        while (i < lines.length && /^\s*>/.test(lines[i])) {
          buf.push(lines[i].replace(/^\s*>\s?/, ''));
          i += 1;
        }
        const text = buf.join('\n');
        const inner = renderMarkdown(text, ctxPath);
        out.push(`<blockquote>${inner}</blockquote>`);
        continue;
      }
      // lists (allow nesting by indentation)
      if (/^\s*(?:[-*+]\s+|\d+\.\s+)/.test(line)) {
        const start = line.match(/^\s*(\d+)\.\s+/);
        const buf = [];
        while (i < lines.length) {
          const l = lines[i];
          if (/^\s*(?:[-*+]\s+|\d+\.\s+)/.test(l) || /^\s{2,}\S/.test(l)) { buf.push(l); i += 1; }
          else if (l.trim() === '' && i + 1 < lines.length && /^\s*(?:[-*+]\s+|\d+\.\s+)/.test(lines[i + 1])) { buf.push(l); i += 1; }
          else break;
        }
        out.push(renderList(buf, ctxPath, start ? Number(start[1]) : null));
        continue;
      }
      // blank
      if (line.trim() === '') { i += 1; continue; }
      // paragraph (collect until blank / special)
      const buf = [line];
      i += 1;
      while (i < lines.length) {
        const l = lines[i];
        if (l.trim() === '' || /^(#{1,6})\s/.test(l) || /^\s*>/.test(l) || /^\s*```/.test(l) ||
            /^\s*(?:-{3,}|\*{3,}|_{3,})\s*$/.test(l) || /^\s*\|.*\|\s*$/.test(l) ||
            /^\s*(?:[-*+]\s+|\d+\.\s+)/.test(l) || /^\s*<a\s+id=/.test(l)) break;
        buf.push(l);
        i += 1;
      }
      out.push(`<p>${inline(buf.join('\n'))}</p>`);
    }
    return out.join('\n');
  }

  function renderList(buf, ctxPath, startNum) {
    // Normalize indentation-based nested lists into nested <ul>/<ol>.
    const items = [];
    let baseIndent = null;
    for (const raw of buf) {
      const m = raw.match(/^(\s*)(?:([-*+])\s+|\d+\.\s+)(.*)$/);
      if (m) {
        const indent = m[1].replace(/\t/g, '    ').length;
        if (baseIndent === null) baseIndent = indent;
        items.push({ indent, text: m[3], ordered: !m[2], children: [] });
      } else if (items.length) {
        items[items.length - 1].text += '\n' + raw.trim();
      }
    }
    // Build tree by indent.
    const roots = [];
    const stack = [];
    for (const it of items) {
      while (stack.length && it.indent <= stack[stack.length - 1].indent) stack.pop();
      if (stack.length) stack[stack.length - 1].children.push(it);
      else roots.push(it);
      stack.push(it);
    }
    const renderItem = (it) => {
      let text = it.text;
      // task list checkbox
      let prefix = '';
      const tm = text.match(/^\[([ xX])\]\s+/);
      if (tm) { prefix = `<span class="task-box" aria-hidden="true">${tm[1].trim() ? '☑' : '☐'}</span>`; text = text.slice(tm[0].length); }
      const kids = it.children.length
        ? `<${it.children[0].ordered ? 'ol' : 'ul'}>${it.children.map(renderItem).join('')}</${it.children[0].ordered ? 'ol' : 'ul'}>`
        : '';
      return `<li>${prefix}${renderInline(text, ctxPath)}${kids}</li>`;
    };
    const ordered = items.length && items[0].ordered;
    const tag = ordered ? 'ol' : 'ul';
    const startAttr = ordered && startNum && startNum !== 1 ? ` start="${startNum}"` : '';
    return `<${tag}${startAttr}>${roots.map(renderItem).join('')}</${tag}>`;
  }

  function renderFramework() {
    const fw = M.framework || {};
    $('#fw-fantasy').innerHTML = renderMarkdown(fw.coreFantasy || '', 'GDD_V1.0.md');
    $('#fw-positioning').innerHTML = renderMarkdown(fw.positioning || '', 'GDD_V1.0.md');
    $('#fw-growth').innerHTML = renderMarkdown(fw.growth || '', 'GDD_V1.0.md');
    $('#fw-loop').innerHTML = renderMarkdown(fw.loop || '', 'GDD_V1.0.md');
    $('#fw-principles').innerHTML = renderMarkdown(fw.principles || '', 'GDD_V1.0.md');
    // Chapters: jump straight to the chapter heading in the framework section.
    const gdd = String(fw.chaptersMd || '');
    const chapterAnchors = (fw.chapters || []).map((ch) => {
      const heading = gdd.split('\n').find((line) => line.startsWith(`## ${ch.num}. `)) || '';
      const text = heading.replace(/^##\s+/, '').trim();
      return { ...ch, anchor: text ? slugify(text) : ch.anchor };
    });
    $('#chapter-grid').innerHTML = chapterAnchors.map((ch) =>
      `<a class="chapter-btn" href="#features" data-jump-chapter="${esc(ch.anchor)}">
        <span class="chapter-no">CH ${esc(ch.num)}</span><strong>${esc(ch.title)}</strong><span>${esc(ch.desc)}</span></a>`
    ).join('');
    // Recent entries
    $('#recent-list').innerHTML = (M.recent || []).map((r) => {
      const action = r.doc ? `data-open-doc="${esc(r.doc.split('#')[0])}" data-anchor="${esc((r.doc.split('#')[1]) || '')}"` : '';
      return `<button type="button" class="recent-item" ${action}>
        <span class="recent-date">${esc(r.date)}</span>
        <span><strong>${esc(r.title)}</strong><small>${esc(plainExcerpt(r.body))}</small></span></button>`;
    }).join('');
  }

  function plainExcerpt(md) {
    const s = String(md || '')
      .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
      .replace(/[`*_~]/g, '')
      .replace(/\s+/g, ' ')
      .trim();
    return s.length > 96 ? s.slice(0, 96) + '…' : s;
  }

  /* ---------------- 文档索引 ---------------- */
  const DOC_PAGE = 40;
  const docState = { query: '', group: 'all', limit: DOC_PAGE };

  function renderDocToolbar() {
    const groups = [];
    const seen = new Set();
    for (const d of M.docIndex) {
      if (!seen.has(d.group)) { seen.add(d.group); groups.push({ key: d.group, label: d.groupLabel }); }
    }
    const counts = {};
    M.docIndex.forEach((d) => { counts[d.group] = (counts[d.group] || 0) + 1; });
    $('#doc-group').innerHTML = `<option value="all">全部分类（${M.docIndex.length}）</option>` +
      groups.map((g) => `<option value="${esc(g.key)}">${esc(g.label)}（${counts[g.key]}）</option>`).join('');
  }

  function filteredDocs() {
    const q = docState.query.trim().toLowerCase();
    return M.docIndex.filter((d) => {
      if (docState.group !== 'all' && d.group !== docState.group) return false;
      if (!q) return true;
      return (d.title + ' ' + d.path + ' ' + d.groupLabel).toLowerCase().includes(q);
    });
  }

  function renderDocList(resetLimit = false) {
    if (resetLimit) docState.limit = DOC_PAGE;
    const all = filteredDocs();
    const shown = all.slice(0, docState.limit);
    $('#doc-list').innerHTML = shown.map((d) => {
      const kind = d.feature;
      const badge = kind ? `<span class="tag">${esc(kind.id)}${kind.kind === 'ledger' ? ' · 账本' : ''}</span>` : '';
      return `<button type="button" class="doc-row" data-open-doc="${esc(d.path)}">
        <strong>${esc(d.title)} ${badge}</strong><span>${esc(d.groupLabel)} · ${esc(d.path)}</span></button>`;
    }).join('');
    $('#doc-count').textContent = `显示 ${shown.length} / ${all.length} 份`;
    $('#doc-empty').hidden = all.length > 0;
    $('#doc-more').hidden = shown.length >= all.length;
  }

  /* ---------------- 文档阅读器 ---------------- */
  const reader = {
    docs: null,
    loading: null,
    stack: [], // history of {path, anchor}
    current: null,
  };

  function loadDocsData() {
    if (window.SEA_PORTAL_DOCS) return Promise.resolve(window.SEA_PORTAL_DOCS);
    if (reader.loading) return reader.loading;
    reader.loading = new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = M.docsData || './portal/docs-data.js';
      script.onload = () => resolve(window.SEA_PORTAL_DOCS);
      script.onerror = () => reject(new Error('无法载入 ' + script.src));
      document.head.appendChild(script);
    });
    return reader.loading;
  }

  const dialog = $('#doc-reader');

  function docExists(path) {
    if (window.SEA_PORTAL_DOCS && window.SEA_PORTAL_DOCS.docs) return Object.prototype.hasOwnProperty.call(window.SEA_PORTAL_DOCS.docs, path);
    return M.docIndex.some((d) => d.path === path);
  }

  function docMeta(path) {
    if (window.SEA_PORTAL_DOCS && window.SEA_PORTAL_DOCS.meta && window.SEA_PORTAL_DOCS.meta[path]) return window.SEA_PORTAL_DOCS.meta[path];
    return M.docIndex.find((d) => d.path === path) || { title: path, group: '', groupLabel: '' };
  }

  function openAnchor(anchor) {
    const body = $('#reader-body');
    if (!anchor) { body.scrollTop = 0; return; }
    let el = document.getElementById(anchor);
    if (!el) {
      // fallback: try our slugifier over rendered headings
      const heading = $$('#reader-body h1, #reader-body h2, #reader-body h3, #reader-body h4, #reader-body h5, #reader-body h6')
        .find((h) => slugify(h.textContent) === anchor || h.textContent.replace(/\s+/g, '-') === anchor);
      el = heading || null;
    }
    if (el) {
      requestAnimationFrame(() => el.scrollIntoView({ block: 'start', behavior: 'instant' }));
    } else {
      // Try prefix-insensitive match (GitHub slug differences with punctuation)
      const key = slugify(anchor);
      const heading = $$('#reader-body h1, #reader-body h2, #reader-body h3, #reader-body h4, #reader-body h5, #reader-body h6')
        .find((h) => { const s = slugify(h.textContent); return s === key || s.startsWith(key) || s.endsWith(key) || key.startsWith(s) || key.endsWith(s); });
      if (heading) requestAnimationFrame(() => heading.scrollIntoView({ block: 'start', behavior: 'instant' }));
    }
  }

  function buildOutline(article) {
    const heads = $$('h1, h2, h3, h4', article).filter((h) => h.id);
    const html = heads.map((h) => {
      const lvl = Number(h.tagName.slice(1));
      return `<a class="lvl-${lvl}" href="#${esc(h.id)}" data-outline="${esc(h.id)}">${esc(h.textContent)}</a>`;
    }).join('');
    $('#reader-outline').innerHTML = html || '<span style="color:var(--muted);font-size:.78em">本篇没有小节标题</span>';
  }

  async function openDoc(path, anchor = '', opts = {}) {
    const data = await loadDocsData();
    if (!data || !data.docs) return;
    let target = path || '';
    if (!(target in data.docs)) {
      // Some callers pass an anchor-only path (e.g. current doc with #frag).
      console.warn('portal: unknown doc', target);
      return;
    }
    if (!dialog.open) {
      if (typeof dialog.showModal === 'function') dialog.showModal(); else dialog.setAttribute('open', '');
      document.body.classList.add('reader-open');
    }
    if (!opts.fromInside && !opts.sameDoc) {
      if (reader.current && reader.current.path !== target) {
        reader.stack.push({ path: reader.current.path, anchor: reader.current.anchor || '' });
      }
    }
    reader.current = { path: target, anchor };
    const meta = data.meta[target] || docMeta(target);
    const feature = data.featureByDoc[target];
    $('#reader-kicker').textContent = meta.groupLabel || 'DOC';
    $('#reader-kind').textContent = feature ? `${feature.id} · ${feature.kind === 'spec' ? '设计条款' : '实施账本'}` : (target === 'GDD_V1.0.md' ? '主文档' : '');
    $('#reader-kind').hidden = !$('#reader-kind').textContent;
    $('#reader-title').textContent = meta.title;
    $('#reader-path').textContent = target;
    // Action buttons: link to spec/ledger when viewing any doc of a feature
    const specBtn = $('#reader-spec'), ledgerBtn = $('#reader-ledger');
    if (feature) {
      specBtn.hidden = false; ledgerBtn.hidden = false;
      specBtn.textContent = feature.kind === 'spec' ? '当前：设计条款' : '设计条款 →';
      ledgerBtn.textContent = feature.kind === 'ledger' ? '当前：实施账本' : '实施账本 →';
      specBtn.dataset.target = feature.spec;
      ledgerBtn.dataset.target = feature.ledger;
    } else {
      specBtn.hidden = true; ledgerBtn.hidden = true;
    }
    $('#reader-back').hidden = reader.stack.length === 0;
    const body = $('#reader-body');
    body.scrollTop = 0;
    let article = $('#reader-article');
    if (!article) {
      article = document.createElement('article');
      article.id = 'reader-article';
      article.className = 'reader-article prose';
      body.replaceChildren(article);
    }
    const md = data.docs[target];
    // Pre-scan explicit <a id> anchors + headings for de-dup: simply render.
    const html = renderMarkdown(md, target);
    article.innerHTML = html;
    const firstH1 = $$('h1', article)[0];
    if (firstH1) firstH1.classList.add('doc-h1');
    // Mark external images / image maps: ensure <img> for local embedded html images
    $$('img', article).forEach((img) => img.classList.add('doc-image'));
    buildOutline(article);
    // Track actual paths for links lacking .md (links to dirs etc. get repo-file style handled in renderInline)
    body.scrollTop = 0;
    if (anchor) openAnchor(anchor);
    // Update hash (also enables reload/deep links)
    if (!opts.noHash) {
      const hash = '#doc=' + encodeURIComponent(target) + (anchor ? '&a=' + encodeURIComponent(anchor) : '');
      try { if (location.hash !== hash) history.replaceState(null, '', hash); } catch (e) { /* file:// in some browsers */ }
    }
    $('#reader-body').focus({ preventScroll: true });
  }

  function closeReader() {
    if (!dialog.open) return;
    if (typeof dialog.close === 'function') dialog.close(); else dialog.removeAttribute('open');
    document.body.classList.remove('reader-open');
    reader.current = null;
    if (location.hash.startsWith('#doc=')) {
      try { history.replaceState(null, '', location.pathname + location.search); } catch (e) { /* ignore */ }
    }
  }

  /* ---------------- 事件绑定 ---------------- */
  document.addEventListener('click', (ev) => {
    const jump = ev.target.closest('[data-jump-chapter]');
    if (jump) {
      ev.preventDefault();
      const anchor = jump.getAttribute('data-jump-chapter');
      reader.stack = [];
      openDoc('GDD_V1.0.md', anchor).catch(showReaderError);
      return;
    }
    const quick = ev.target.closest('[data-open-doc]');
    if (quick) {
      ev.preventDefault();
      const path = quick.getAttribute('data-open-doc');
      const anchor = quick.getAttribute('data-anchor') || '';
      reader.stack = [];
      openDoc(path, anchor).catch(showReaderError);
      return;
    }
    const gdd = ev.target.closest('[data-open-gdd]');
    if (gdd) {
      ev.preventDefault();
      reader.stack = [];
      openDoc('GDD_V1.0.md', gdd.getAttribute('data-open-gdd')).catch(showReaderError);
      return;
    }
    const scrollBtn = ev.target.closest('[data-scroll]');
    if (scrollBtn) {
      const el = document.getElementById(scrollBtn.getAttribute('data-scroll'));
      if (el) el.scrollIntoView({ behavior: 'smooth', block: 'start' });
      return;
    }
    const actual = ev.target.closest('[data-actual-doc]');
    if (actual) {
      const file = actual.getAttribute('data-actual-doc');
      const frag = actual.getAttribute('data-frag');
      // Resolve relative to current doc if not already a repo path.
      const cur = reader.current ? reader.current.path : 'GDD_V1.0.md';
      const target = file ? (file === cur ? cur : resolveDoc(cur, file)) : cur;
      const data = window.SEA_PORTAL_DOCS;
      let finalPath = target;
      if (data && !(finalPath in data.docs)) {
        // try resolving from repo root (GDD-style links)
        const candidate = file.replace(/^\.\//, '');
        if (candidate in data.docs) finalPath = candidate;
      }
      ev.preventDefault();
      if (data && !(finalPath in data.docs)) {
        showReaderNotice('未收录的文档路径：' + target);
        console.warn('portal: link target not bundled', { file, target, frag });
        return;
      }
      openDoc(finalPath, frag || '', { sameDoc: finalPath === cur }).catch(showReaderError);
      return;
    }
    const outlineLink = ev.target.closest('[data-outline]');
    if (outlineLink) {
      ev.preventDefault();
      openAnchor(outlineLink.getAttribute('data-outline'));
      return;
    }
    const anchorLink = ev.target.closest('[data-open-anchor]');
    if (anchorLink) {
      ev.preventDefault();
      openAnchor(anchorLink.getAttribute('data-open-anchor'));
    }
  });

  let noticeTimer = null;
  function showReaderNotice(message) {
    const path = $('#reader-path');
    if (!path) return;
    const original = reader.current ? reader.current.path : path.textContent;
    path.textContent = message;
    clearTimeout(noticeTimer);
    noticeTimer = setTimeout(() => { if (reader.current) path.textContent = reader.current.path; else path.textContent = original; }, 2600);
  }

  function showReaderError(err) {
    console.error(err);
    const body = $('#reader-body');
    if (body) body.innerHTML = `<p class="reader-loading">文档读取失败：${esc(err && err.message ? err.message : err)}</p>`;
  }

  function bindUI() {
    $('#status-chips').addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-status]');
      if (!btn) return;
      featureState.status = btn.dataset.status;
      $$('#status-chips .chip').forEach((b) => {
        const on = b === btn;
        b.classList.toggle('is-active', on);
        b.setAttribute('aria-pressed', on ? 'true' : 'false');
      });
      applyFeatureFilter();
    });
    $('#feature-search').addEventListener('input', (ev) => { featureState.query = ev.target.value; applyFeatureFilter(); });
    $('#group-select').addEventListener('change', (ev) => { featureState.group = ev.target.value; applyFeatureFilter(); });
    $('#feature-clear').addEventListener('click', () => {
      featureState.status = 'all'; featureState.group = 'all'; featureState.query = '';
      $('#feature-search').value = ''; $('#group-select').value = 'all';
      $$('#status-chips .chip').forEach((b) => {
        const on = b.dataset.status === 'all';
        b.classList.toggle('is-active', on);
        b.setAttribute('aria-pressed', on ? 'true' : 'false');
      });
      applyFeatureFilter();
    });
    $('#doc-search').addEventListener('input', (ev) => { docState.query = ev.target.value; renderDocList(true); });
    $('#doc-group').addEventListener('change', (ev) => { docState.group = ev.target.value; renderDocList(true); });
    $('#doc-more').addEventListener('click', () => { docState.limit += DOC_PAGE; renderDocList(false); });

    $('#reader-close').addEventListener('click', closeReader);
    dialog.addEventListener('cancel', (ev) => { ev.preventDefault(); closeReader(); });
    dialog.addEventListener('click', (ev) => { if (ev.target === dialog) closeReader(); });
    $('#reader-back').addEventListener('click', () => {
      const prev = reader.stack.pop();
      if (!prev) return;
      const keepStack = reader.stack;
      openDoc(prev.path, prev.anchor, { fromInside: true, noHash: false }).then(() => {
        reader.stack = keepStack;
        $('#reader-back').hidden = reader.stack.length === 0;
      }).catch(showReaderError);
    });
    $('#reader-spec').addEventListener('click', (ev) => {
      const t = ev.currentTarget.dataset.target;
      if (t) openDoc(t, '', { sameDoc: t === (reader.current && reader.current.path) }).catch(showReaderError);
    });
    $('#reader-ledger').addEventListener('click', (ev) => {
      const t = ev.currentTarget.dataset.target;
      if (t) openDoc(t, '', { sameDoc: t === (reader.current && reader.current.path) }).catch(showReaderError);
    });
    $('#reader-copy').addEventListener('click', async () => {
      const path = reader.current ? reader.current.path : '';
      if (!path) return;
      try {
        await navigator.clipboard.writeText(path);
        const btn = $('#reader-copy'); const old = btn.textContent; btn.textContent = '已复制';
        setTimeout(() => { btn.textContent = old; }, 1200);
      } catch (e) {
        // Fallback for file:// contexts
        const ta = document.createElement('textarea'); ta.value = path; document.body.appendChild(ta); ta.select();
        try { document.execCommand('copy'); } catch (_) {}
        ta.remove();
      }
    });
  }

  function parseHash() {
    if (!location.hash.startsWith('#doc=')) return null;
    const rest = location.hash.slice(5);
    const [p, a] = rest.split('&a=');
    return { path: decodeURIComponent(p), anchor: a ? decodeURIComponent(a) : '' };
  }

  // Small hook for offline smoke tests and video capture; not required by the page itself.
  window.SEA_PORTAL_API = {
    open: (path, anchor = '') => openDoc(path, anchor, { fromInside: true }),
    close: closeReader,
    docsLoaded: () => Boolean(window.SEA_PORTAL_DOCS),
  };

  function boot() {
    renderHero();
    renderSystems();
    renderGuides();
    renderFramework();
    renderFeatureToolbar();
    renderFeatures();
    applyFeatureFilter();
    renderDocToolbar();
    renderDocList(true);
    bindUI();
    window.addEventListener('hashchange', () => {
      const st = parseHash();
      if (st) openDoc(st.path, st.anchor, { noHash: true, fromInside: true }).catch(showReaderError);
    });
    const initial = parseHash();
    if (initial) openDoc(initial.path, initial.anchor, { noHash: true, fromInside: true }).catch(showReaderError);
    // Preload the reading bundle once the page is idle so the first doc open feels instant.
    const idle = window.requestIdleCallback || ((fn) => setTimeout(fn, 1200));
    idle(() => { loadDocsData().catch(() => {}); });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();
