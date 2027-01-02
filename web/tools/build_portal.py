#!/usr/bin/env python3
"""Build the offline design portal snapshot under web/portal/.

Reads the authoritative design documents and feature ledgers and writes:
  - web/portal/manifest.js   (homepage index, small)
  - web/portal/docs-data.js  (markdown sources + image map, lazy-loaded by reader)
  - web/portal/images/*      (compressed previews of local document images)

The portal is a reading/index layer only. It never edits GDD_V1.0.md, feature
specs, ledgers, the Three.js prototype (index.html), story cards, or the atlas.
"""

import argparse
import io
import json
import re
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[2]
WEB = ROOT / 'web'
OUT = WEB / 'portal'
IMAGE_OUT = OUT / 'images'

STATUS_LABEL = {
    'implemented': '已实现待完整验收',
    'partial': '部分实现',
    'planned': '规划中',
    'verified': '已验收',
    'blocked': '受阻',
}

SYSTEM_ENTRIES = [
    {
        'id': 'systems-overview', 'source': 'docs/systems/README.md',
        'title': '三大系统设计总览', 'kicker': '系统导读',
        'desc': '潜水、家园牧场、建造三个大系统的系统级导读、共同约束与待收口差异。',
        'tags': ['潜水', '家园', '建造'],
    },
    {
        'id': 'ranch', 'source': 'docs/systems/ranch.md',
        'title': '家园系统设计总览', 'kicker': '家园生活',
        'desc': '从第一畦菜到海上乐园：新旅程、成长路径、五封家书、水塔/风车、宠物与四季。',
        'tags': ['SEA-FARM', 'SEA-RANCH', 'SEA-CROP', 'SEA-AQUA'],
    },
    {
        'id': 'building', 'source': 'docs/systems/building.md',
        'title': '家园建造', 'kicker': '自由建造 · 潮汐小筑',
        'desc': '自由搭房、潮汐小筑八期委托与借料、固定木屋升级，以及每件配方的解锁路径总表。',
        'tags': ['SEA-BUILDING', 'SEA-BUILD', 'SEA-HOME-EXPANSION'],
    },
    {
        'id': 'garden-to-home', 'source': 'docs/systems/garden_to_home.md',
        'title': '从第一畦生菜到一扇朝向菜园的窗', 'kicker': '新旅程导读',
        'desc': '六种作物、扩地、旧屋图的两条来路与自建小屋，把开局日常串成一条可读的路线。',
        'tags': ['种植', '旧屋图', '自建'],
    },
    {
        'id': 'diving', 'source': 'docs/systems/diving.md',
        'title': '潜水系统设计', 'kicker': '探海手册',
        'desc': '下潜规则、氧气与装备、收藏品与捕鱼、海图区域规划与四方远海框架。',
        'tags': ['SEA-DIVE', 'SEA-KEEPSAKE', '海图'],
    },
    {
        'id': 'four-seasons', 'source': 'docs/systems/four_seasons.md',
        'title': '海上的四季', 'kicker': '节庆与邻居',
        'desc': '春节、夏夜、秋收、冬夜围炉与冬季引航夜；九位邻居的节日桌席与来年回忆。',
        'tags': ['四季', '邻居', '节庆'],
    },
    {
        'id': 'sea-paradise', 'source': 'docs/systems/sea_paradise.md',
        'title': '海上乐园', 'kicker': '小满与花园',
        'desc': '从补上一块砖开始：修复屋顶、五封求助信、树苗成荫、海鸟筑巢与幼鸟试飞。',
        'tags': ['小满', '屋顶花园', '鸟类'],
    },
]

STANDARD_ENTRIES = [
    {'source': 'docs/standards/工程管理规范.md', 'title': '主文档驱动的工程管理规范',
     'desc': '唯一事实来源、功能划分、目录职责、生成与手工编辑边界、验收与回滚。'},
    {'source': 'docs/standards/海上建筑与设施交互规范.md', 'title': '海上建筑与设施交互规范',
     'desc': '海上建筑、固定设施和可建组件的新制、改造、替换、泊位与独立热区。'},
    {'source': 'docs/standards/海上整屋制作流程.md', 'title': '海上整屋制作流程',
     'desc': '从海心四合院看三步制作。按图建模与贴图，装配并回看建造动画，制作阻挡并验证通行。'},
    {'source': 'docs/standards/水层分类与空间职责.md', 'title': '海上主场景建筑两类与空间职责',
     'desc': '水上功能建筑负责行走与玩法；水下观赏建筑与基座只负责观赏。'},
    {'source': 'docs/standards/阳光房尺寸与倒角基准.md', 'title': '阳光房尺寸与倒角基准',
     'desc': '正式阳光房 v008 的实测尺度、倒角与制作基准。'},
    {'source': 'docs/standards/植被视效制作规范.md', 'title': '植被视效制作规范 v1',
     'desc': '共享 GPU 风场、圆润叶簇、分段草簇、苔垫与屏幕大小分级。'},
]

SYSTEM_QUICK = {
    'systems-overview': [('两条线怎么读', '两条线怎么读'), ('三个设计视角', '三个设计视角')],
    'ranch': [('成长路径', '家园系统成长路径'), ('现行规则速查', '现行规则速查'), ('边界与并行线', '家园系统的边界与不冲突的并行线')],
    'building': [('现行规则速查', '现行规则速查'), ('解锁路径总表', '建造系统解锁路径与内容总表'), ('潮汐小筑八期', 'B. 潮汐小筑整屋委托'), ('海底见闻（规划）', '海底见闻与新图纸')],
    'garden-to-home': [('两条取图路线', '旧屋图有两条来路'), ('第一间屋子之后', '第一间屋子之后')],
    'diving': [('四部分框架', '一、水下基本操作'), ('四方远海', '四方远海与深潜目标'), ('海底建筑见闻', '海底建筑见闻（规划）')],
    'four-seasons': [('九位邻居怎么过节', '九位邻居怎么过节'), ('和家园的关系', '和家园的关系')],
    'sea-paradise': [('五次寄件', '每封信只请玩家帮一个忙'), ('四季聚会', '楼顶的四季聚会')],
}

TOPIC_ENTRIES = [
    {'source': 'docs/features/quest/main_story.md', 'title': '主线剧情《第九幅画》',
     'desc': '第一卷《外婆的船票》剧情稿 v0.3：生活主线、分章剧本与三种回信。'},
    {'source': 'docs/features/resident/characters.md', 'title': '七名居民与咖啡师阿汐',
     'desc': '八位邻居的稳定 ID、说话风格、关系网与分担的职业端口。'},
    {'source': 'docs/features/dive/far_seas.md', 'title': '从阳光小屋到四方深海',
     'desc': '航行与深潜路线、南馆/北船线索、远海规划与关卡目标。'},
    {'source': 'docs/features/dive/ocean_regions.md', 'title': '总海域分区与鱼类规划',
     'desc': '以阳光小屋为中心 29 区、50° 扇区、深海生态与海底见闻灵感关联。'},
    {'source': 'docs/features/dive/expedition_loadout.md', 'title': '出航整备与成长',
     'desc': '潜具、潜水器、武器、材料与远海成长装备设计。'},
    {'source': 'docs/features/dive/fish_behaviors.md', 'title': '鱼类特性与行为',
     'desc': '鱼种行为、栖息与捕鱼规则的设计说明。'},
    {'source': 'docs/generated/home_assets.md', 'title': '家园资产逐件索引',
     'desc': '由资产域账本生成的 152 条家园主记录，含源文件、运行资源与接入状态。'},
    {'source': 'docs/features/world/placed_positions.md', 'title': '世界摆放位置台账',
     'desc': '主场景手摆 transform 的参考位与实测偏差记录。'},
    {'source': 'assets/registry/BUILDING_CLASSES.md', 'title': '建筑两类账本入口',
     'desc': '水上功能建筑与水下观赏建筑的只读分类入口。'},
    {'source': 'assets/registry/SCENE_COMPONENTS.md', 'title': '场景组件分类',
     'desc': '场景组件清单、分类与接入说明。'},
    {'source': 'assets/registry/HOME.md', 'title': '家园资产规范',
     'desc': '家园相关资产的范围、命名、登记与授权口径。'},
    {'source': 'docs/architecture/module_contracts.md', 'title': '模块与数据接口约定',
     'desc': '唯一状态所有者、命令/查询/事件交接、角色状态与存档协议。'},
]

WEB_PAGES = [
    {
        'id': 'prototype', 'href': './index.html', 'title': 'Three.js 原型',
        'badge': '冻结的历史原型', 'kicker': 'WEB · PROTOTYPE',
        'desc': '水上慢生活的历史网页原型。作为 Godot 侧的几何烘焙来源与视觉对照保留，不再承载当前玩法规则。',
        'note': 'Godot 烘焙工具仍按 /index.html 读取，入口保持原样。',
        'action': '打开原型',
    },
    {
        'id': 'story', 'href': './story.html', 'title': '第九幅画 · 主线任务卡',
        'badge': '独立阅读页', 'kicker': 'STORY · 支线档案',
        'desc': '把剧情稿 v0.3 排成可筛选的任务卡：8 张生活主线卡、10 张第一卷分章卡与 1 张第二卷预告，分开标出实装与草案。',
        'note': '离线可用，无外部依赖。',
        'action': '打开任务卡',
    },
    {
        'id': 'atlas', 'href': './sea-surface-grid.html', 'title': '海面与潜水世界图册',
        'badge': '离线交互图册', 'kicker': 'ATLAS · 世界图册',
        'desc': '从主场景正交俯视快照生成的 50 米网格地图：14 处海面地标、缩放检索，以及 10 张潜水海底图。',
        'note': '海面与潜水海底可一键切换。',
        'action': '打开图册',
        'extraHref': './sea-surface-grid.html#dive', 'extraLabel': '直达潜水海底',
    },
]

FRAMEWORK_CHAPTERS = [
    {'num': '0', 'title': '主文档中控规则', 'desc': '唯一中控、功能拆分规则、位置权威链与建筑分类边界。'},
    {'num': '1', 'title': '核心幻想与产品定位', 'desc': '在被海水覆盖的旧世界上重建温暖家园；三条长期成长线。'},
    {'num': '2', 'title': '核心玩法闭环', 'desc': '发现废墟 → 收集 → 修建 → 生产 → 扩大家园 → 升级船只 → 探索。'},
    {'num': '3', 'title': '首个区域规划', 'desc': '区域尺度、功能区取舍、海面 50 米坐标网格与总平面图。'},
    {'num': '4', 'title': '建筑与场景成长表现', 'desc': '建造升级必须带来可见的场景变化。'},
    {'num': '5', 'title': '资源与数值', 'desc': '资源、瓶盖与数值口径归各功能文档维护。'},
    {'num': '6', 'title': '前 20 分钟体验目标', 'desc': '现行首局《外婆的船票》与旧四段目标对照。'},
    {'num': '7', 'title': '航海成长与探索', 'desc': '船只成长、四方深海规划与远海探索框架。'},
    {'num': '8', 'title': '交互与用户体验', 'desc': '场景入口优先、统一操作点、移动端与反馈要求。'},
    {'num': '9', 'title': '开发优先级', 'desc': 'P0–P3 优先级及历史现状对照。'},
    {'num': '10', 'title': '功能管理与导航', 'desc': '50 个 FeatureID 的职责、前置依赖、文档与账本索引。'},
    {'num': '11', 'title': '跨功能交接与推进顺序', 'desc': '经营主链与工程推进顺序，跨模块只走公开接口。'},
]

IGNORED_DIRS = {'.git', '.claude', '.agents', '.codex', '.workbuddy', 'sea-work',
                'outputs', 'exports', 'promo', 'node_modules', 'build'}
IMAGE_SUFFIXES = {'.png', '.jpg', '.jpeg', '.gif', '.webp', '.svg'}


def plain(text):
    """Strip common inline markdown for card summaries."""
    text = re.sub(r'!\[([^\]]*)\]\([^)]+\)', r'\1', text)
    text = re.sub(r'\[([^\]]+)\]\([^)]+\)', r'\1', text)
    text = re.sub(r'<a[^>]*></a>', '', text)
    text = re.sub(r'<[^>]+>', '', text)
    text = text.replace('**', '').replace('`', '').replace('~~', '')
    text = re.sub(r'\s+', ' ', text).strip()
    return text


def first_heading(md, fallback):
    m = re.search(r'^#\s+(.+?)\s*$', md, re.M)
    return plain(m.group(1)) if m else fallback


def collect_docs():
    paths = []
    for name in ('GDD_V1.0.md', 'README.md', 'AGENTS.md'):
        p = ROOT / name
        if p.is_file():
            paths.append(p)
    web_readme = WEB / 'README.md'
    if web_readme.is_file():
        paths.append(web_readme)
    for base in ('docs', 'assets/registry'):
        root = ROOT / base
        if root.is_dir():
            paths.extend(sorted(root.rglob('*.md')))
    result = []
    for p in sorted(set(paths), key=lambda x: x.relative_to(ROOT).as_posix()):
        rel = p.relative_to(ROOT).as_posix()
        parts = p.relative_to(ROOT).parts
        if parts and parts[0] in IGNORED_DIRS:
            continue
        if any(part in {'.git', '.claude', '.agents', '.codex', '.workbuddy', 'node_modules'} for part in parts):
            continue
        result.append((rel, p))
    return result


def doc_group(rel):
    if rel == 'GDD_V1.0.md':
        return ('framework', '主文档 GDD')
    if rel in ('README.md', 'AGENTS.md', 'web/README.md'):
        return ('overview', '项目说明')
    if rel.startswith('docs/systems/'):
        return ('system', '系统设定')
    if rel.startswith('docs/standards/'):
        return ('standard', '设计规范')
    if rel.startswith('docs/architecture/'):
        return ('architecture', '架构接口')
    if rel.startswith('docs/features/'):
        name = Path(rel).name
        if name == 'spec.md':
            return ('feature-spec', '功能设计')
        if name == 'ledger.md':
            return ('feature-ledger', '实施账本')
        return ('feature-topic', '功能专题')
    if rel.startswith('docs/development/'):
        return ('development', '开发记录')
    if rel.startswith('docs/archive/'):
        return ('archive', '历史归档')
    if rel.startswith('assets/registry/') or rel.startswith('docs/generated/'):
        return ('asset', '资产与清单')
    return ('other', '其他文档')


def slugify(text):
    text = re.sub(r'!\[([^\]]*)\]\([^)]*\)', r'\1', text)
    text = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', text)
    text = re.sub(r'<[^>]+>', '', text).strip().lower()
    text = ''.join(ch for ch in text if ch.isalnum() or ch in ' -_')
    return text.replace(' ', '-')


def heading_slugs(md):
    rows = []
    in_fence = False
    for line in md.splitlines():
        if line.strip().startswith('```'):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        m = re.match(r'^#{1,6}\s+(.+?)\s*#*\s*$', line)
        if m:
            rows.append((m.group(1), slugify(m.group(1))))
    return rows


def quick_links_for(entry, docs):
    out = []
    rows = heading_slugs(docs.get(entry['source'], ''))
    for label, needle in SYSTEM_QUICK.get(entry['id'], []):
        for text, slug in rows:
            if needle in text:
                out.append({'label': label, 'anchor': slug})
                break
    return out


def find_section(md, start_heading, stop_patterns):
    lines = md.splitlines()
    start = None
    for i, line in enumerate(lines):
        if line.strip() == start_heading:
            start = i + 1
            break
    if start is None:
        return ''
    out = []
    for line in lines[start:]:
        if any(re.match(p, line) for p in stop_patterns):
            break
        out.append(line)
    return '\n'.join(out).strip()


def extract_feature_brief(spec_md, feature_id):
    # Prefer an explicit entry line.
    m = re.search(r'正式(?:或规划)?入口[：:]\s*([^\n]+)', spec_md)
    if m:
        entry = plain(m.group(1))
        entry = entry.split('。')[0][:96]
        if entry:
            return '入口：' + entry
    # Otherwise use the first substantive rule row.
    m = re.search(r'^\|\s*' + re.escape(feature_id) + r'-R\d+\s*\|\s*(.+?)\s*\|', spec_md, re.M)
    if m:
        text = plain(m.group(1))
        return text[:104] + ('…' if len(text) > 104 else '')
    # Fallback: first body paragraph outside navigation and boilerplate.
    body = spec_md.split('\n', 1)[1] if '\n' in spec_md else ''
    for para in re.split(r'\n\s*\n', body):
        t = ' '.join(l.strip() for l in para.strip().splitlines())
        if not t or t.startswith(('#', '|', '[', '```', '>', '- ')):
            continue
        p = plain(t)
        if any(k in p for k in ('本功能以这一玩家行为', '范围来源：主文档保留', '设计修订：r', '主文档中控')):
            continue
        if p:
            return p[:104] + ('…' if len(p) > 104 else '')
    return ''


def extract_framework(gdd):
    core_fantasy = find_section(gdd, '### 1.1 核心幻想', [r'^### 1\.2'])
    positioning = find_section(gdd, '### 1.2 产品定位', [r'^### 1\.3'])
    growth = find_section(gdd, '### 1.3 三条长期成长线', [r'^## 2\.'])
    loop = find_section(gdd, '### 2.1 第一版核心循环', [r'^### 2\.2'])
    principles = find_section(gdd, '### 2.3 三个设计原则', [r'^## 3\.'])
    # Trim principles to the three principle blocks (drop trailing --- noise).
    principles = re.sub(r'\n-{3,}\s*$', '', principles).strip()
    chapters = []
    for ch in FRAMEWORK_CHAPTERS:
        heading_prefix = f"## {ch['num']}. {ch['title']}"
        # GDD headings are "## 1. 核心幻想与产品定位"; match by number instead.
        found = None
        for line in gdd.splitlines():
            if line.startswith(f"## {ch['num']}. "):
                found = line[3:].strip()
                break
        if found:
            anchor = slugify(found)
            chapters.append({**ch, 'anchor': anchor, 'heading': found})
        else:
            chapters.append({**ch, 'anchor': '', 'heading': ch['title']})
    return {
        'coreFantasy': core_fantasy, 'positioning': positioning,
        'growth': growth, 'loop': loop, 'principles': principles,
        'chapters': chapters, 'chaptersMd': gdd,
    }


def extract_recent(gdd, docs):
    entries = []
    seen = set()
    lines = gdd.splitlines()
    # Top update notes + opening entries of "当前可玩版本与阶段记录".
    cut = None
    for i, line in enumerate(lines):
        if line.strip() == '## 当前可玩版本与阶段记录':
            cut = i
            break
    scan = []
    if cut is not None:
        scan.extend(lines[:cut])
        scan.extend(lines[cut + 1:cut + 36])
    else:
        scan.extend(lines[:60])
    for line in scan:
        m = re.match(r'^\*\*(\d{4}-\d{2}-\d{2}[^*]*)\*\*\s*(.*)$', line.strip())
        if not m:
            continue
        head = m.group(1).strip()
        body = m.group(2).strip()
        if head in seen:
            continue
        seen.add(head)
        dm = re.match(r'^(\d{4}-\d{2}-\d{2})\s*(?:·\s*)?(.*)$', head)
        date = dm.group(1) if dm else ''
        title = dm.group(2).strip() if dm and dm.group(2).strip() else head
        if not title:
            title = plain(body[:30])
        # Find first markdown link that resolves to a bundled doc.
        doc_link = None
        for lm in re.finditer(r'\]\(([^)\s]+)\)', body):
            target = lm.group(1)
            if target.startswith(('http', '#')):
                continue
            file_part = target.split('#')[0]
            resolved = None
            for base in (ROOT, ROOT / 'web'):
                cand = (base / file_part).resolve()
                try:
                    rel = cand.relative_to(ROOT.resolve()).as_posix()
                except ValueError:
                    continue
                if rel in docs:
                    resolved = rel + (('#' + target.split('#', 1)[1]) if '#' in target else '')
                    break
            if resolved:
                doc_link = resolved
                break
        entries.append({'date': date, 'title': plain(title).rstrip('。'), 'body': body, 'doc': doc_link})
        if len(entries) >= 10:
            break
    return entries


def collect_markdown_images(docs):
    found = {}
    for rel, md in docs.items():
        cleaned = re.sub(r'```.*?```', '', md, flags=re.S)
        for alt, url in re.findall(r'!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)', cleaned):
            if url.startswith(('http:', 'https:', 'data:')):
                continue
            file_part = unquote(url.split('#')[0])
            if not file_part:
                continue
            target = (ROOT / rel).parent / file_part
            try:
                target = target.resolve().relative_to(ROOT.resolve()).as_posix()
            except ValueError:
                continue
            if target in docs:
                continue
            p = ROOT / target
            if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES:
                found.setdefault(target, []).append(rel)
    return found


def build_image_previews(image_paths):
    if not image_paths:
        return {}
    try:
        from PIL import Image
    except Exception as exc:  # pragma: no cover - Pillow is present in the workspace
        raise SystemExit('Pillow is required to pack portal image previews: ' + str(exc))
    import hashlib
    IMAGE_OUT.mkdir(parents=True, exist_ok=True)
    mapping = {}
    for rel in sorted(image_paths):
        src = ROOT / rel
        raw = src.read_bytes()
        digest = hashlib.sha1(rel.encode('utf-8')).hexdigest()[:10]
        if src.suffix.lower() == '.svg':
            name = f'{digest}.svg'
            (IMAGE_OUT / name).write_bytes(raw)
        else:
            try:
                im = Image.open(io.BytesIO(raw))
                if getattr(im, 'is_animated', False):
                    im.seek(0)
                im = im.convert('RGB')
                im.thumbnail((1600, 1600), Image.Resampling.LANCZOS)
                buf = io.BytesIO()
                im.save(buf, 'JPEG', quality=82, optimize=True, progressive=True)
                name = f'{digest}.jpg'
                (IMAGE_OUT / name).write_bytes(buf.getvalue())
            except Exception:
                name = f'{digest}{src.suffix.lower()}'
                (IMAGE_OUT / name).write_bytes(raw)
        mapping[rel] = f'./portal/images/{name}'
    return mapping


def js_assignment(var_name, payload):
    data = json.dumps(payload, ensure_ascii=False, separators=(',', ':'))
    data = data.replace('</', '<\\/').replace('\u2028', '\\u2028').replace('\u2029', '\\u2029')
    return f'/* Generated by web/tools/build_portal.py — do not edit by hand. */\nwindow.{var_name} = {data};\n'


def build(out_dir=OUT, quiet=False):
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    global IMAGE_OUT
    IMAGE_OUT = out_dir / 'images'

    gdd = (ROOT / 'GDD_V1.0.md').read_text(encoding='utf-8')
    feature_index = json.loads((ROOT / 'docs/generated/feature_index.json').read_text(encoding='utf-8'))
    raw_features = feature_index['features']
    if len(raw_features) != 50:
        raise SystemExit(f'expected 50 features in docs/generated/feature_index.json, got {len(raw_features)}')

    doc_pairs = collect_docs()
    docs = {}
    doc_meta = {}
    for rel, p in doc_pairs:
        text = p.read_text(encoding='utf-8', errors='replace')
        group, group_label = doc_group(rel)
        title = first_heading(text, Path(rel).stem)
        docs[rel] = text
        doc_meta[rel] = {'title': title, 'group': group, 'groupLabel': group_label}

    features = []
    groups = {}
    for f in raw_features:
        fid = f['feature_id']
        spec = f['spec']
        ledger = f['ledger']
        if spec not in docs or ledger not in docs:
            raise SystemExit(f'{fid}: spec/ledger missing from bundled docs ({spec}, {ledger})')
        status = f.get('status', 'planned')
        brief = extract_feature_brief(docs[spec], fid)
        item = {
            'id': fid, 'name': f['name'], 'group': f['group'],
            'dependencies': f.get('dependencies', []),
            'status': status, 'statusLabel': STATUS_LABEL.get(status, status),
            'owner': f.get('owner', ''), 'brief': brief,
            'spec': spec, 'ledger': ledger,
            'codePaths': f.get('code_paths', []),
            'verification': f.get('verification', []),
        }
        features.append(item)
        groups.setdefault(f['group'], 0)
        groups[f['group']] += 1

    status_counts = {}
    for f in features:
        status_counts[f['status']] = status_counts.get(f['status'], 0) + 1

    # Validate curated entries point at bundled documents.
    for item in SYSTEM_ENTRIES + STANDARD_ENTRIES + TOPIC_ENTRIES:
        if item['source'] not in docs:
            raise SystemExit('curated portal entry missing doc: ' + item['source'])

    images = collect_markdown_images(docs)
    image_map = build_image_previews(images.keys())

    # Feature lookup by source path.
    feature_by_doc = {}
    for f in features:
        feature_by_doc[f['spec']] = {
            'id': f['id'], 'name': f['name'], 'kind': 'spec',
            'spec': f['spec'], 'ledger': f['ledger']}
        feature_by_doc[f['ledger']] = {
            'id': f['id'], 'name': f['name'], 'kind': 'ledger',
            'spec': f['spec'], 'ledger': f['ledger']}

    # Document index for reader search/sidebar (small, no markdown bodies).
    group_order = ['framework', 'overview', 'system', 'standard', 'architecture',
                   'feature-spec', 'feature-ledger', 'feature-topic', 'asset',
                   'development', 'archive', 'other']
    doc_index = []
    for rel in sorted(docs, key=lambda x: (group_order.index(doc_meta[x]['group']), x)):
        m = doc_meta[rel]
        entry = {'path': rel, 'title': m['title'], 'group': m['group'], 'groupLabel': m['groupLabel']}
        if rel in feature_by_doc:
            entry['feature'] = {'id': feature_by_doc[rel]['id'], 'kind': feature_by_doc[rel]['kind']}
        doc_index.append(entry)

    for item in SYSTEM_ENTRIES:
        item['quick'] = quick_links_for(item, docs)

    manifest = {
        'version': 1,
        'generatedAt': datetime.now(timezone.utc).astimezone().strftime('%Y-%m-%d %H:%M'),
        'sources': ['GDD_V1.0.md', 'docs/generated/feature_index.json', 'docs/**/*.md'],
        'stats': {
            'features': len(features),
            'status': status_counts,
            'groups': len(groups),
            'docs': len(docs),
            'systems': len(SYSTEM_ENTRIES),
            'standards': len(STANDARD_ENTRIES),
            'featureSpecs': sum(1 for f in features if f['spec'] in docs),
            'ledgers': sum(1 for f in features if f['ledger'] in docs),
            'images': len(image_map),
        },
        'framework': extract_framework(gdd),
        'systems': SYSTEM_ENTRIES,
        'standards': STANDARD_ENTRIES,
        'topics': TOPIC_ENTRIES,
        'webPages': WEB_PAGES,
        'recent': extract_recent(gdd, docs),
        'features': features,
        'groups': list(groups.keys()),
        'groupCounts': groups,
        'docIndex': doc_index,
        'previews': image_map,
        'docsData': './portal/docs-data.js',
    }
    manifest['framework'].pop('chaptersMd', None)
    docs_payload = {
        'version': 1,
        'docs': docs,
        'meta': doc_meta,
        'images': image_map,
        'featureByDoc': feature_by_doc,
    }
    (out_dir / 'manifest.js').write_text(js_assignment('SEA_PORTAL_DATA', manifest), encoding='utf-8')
    (out_dir / 'docs-data.js').write_text(js_assignment('SEA_PORTAL_DOCS', docs_payload), encoding='utf-8')
    if not quiet:
        print(f"portal: {len(features)} features, {len(docs)} docs, {len(image_map)} images -> {out_dir}")
        print(f"  manifest.js {((out_dir / 'manifest.js').stat().st_size / 1024):.0f} KB; "
              f"docs-data.js {((out_dir / 'docs-data.js').stat().st_size / 1048576):.2f} MB")
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=OUT, help='portal data output directory')
    parser.add_argument('--quiet', action='store_true')
    args = parser.parse_args()
    build(args.output, args.quiet)


if __name__ == '__main__':
    main()
