#!/usr/bin/env python3
"""只组装已有建筑外挂证据与资源，不启动引擎、不改生产文件。"""
import argparse
import hashlib
import html
import json
from pathlib import Path
import re
import shutil
import subprocess
import zipfile
from html.parser import HTMLParser

REPO = Path('/Users/zyq/work/sea')
WORK = Path('/Users/zyq/work/sea-work')
VERIFY = WORK / 'verification'
VIS_RUN = VERIFY / '20261116-052700-attachments-v2-support-r9c-a4e161'
EDITOR_RUN = VERIFY / '20261116-060800-attachments-full-editor-r9j-834039'
CORE_RUN = VERIFY / '20261116-055034-attachments-core-current-r9e-d881c7'
OLD_RUN = VERIFY / '20261116-060845-assembly-current-r9j-616a92'
VIS = VIS_RUN / 'project/outputs/building_attachments_visual'
LIB = REPO / 'godot/scenes/components/facilities/building_attachments/v002'
ART = REPO / 'art_source/scenes/building_attachments/v002'
SOURCE_REPORTS = WORK / 'building_attachments_source/v002'
OUT = REPO / 'outputs/building_attachments_review_20261116'
CATEGORIES = {'signage': '招牌广告', 'hvac': '机电通信', 'water': '水箱管线', 'shelter': '风管棚盖'}
STATES = {'fresh': '全新', 'damaged': '破损', 'ruined': '残破'}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def read_json(path):
    return json.loads(Path(path).read_text())


def json_bytes(value):
    return (json.dumps(value, ensure_ascii=False, indent=2) + '\n').encode()


def write_json(path, value):
    path.write_bytes(json_bytes(value))


def check_parent(path):
    if not path.parent.is_dir():
        raise RuntimeError(f'父目录不存在：{path.parent}')
    if path.is_symlink():
        raise RuntimeError(f'拒绝写入符号链接：{path}')


def protected_snapshot():
    names = subprocess.check_output(['git', '-C', str(REPO), 'ls-files', '-z', '--cached', '--others', '--exclude-standard']).decode().split('\0')
    return {n: sha(REPO / n) for n in names if n and not n.startswith('outputs/') and (REPO / n).is_file()}


def archive(path, entries):
    check_parent(path)
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for name, data in sorted(entries.items()):
            assert not name.startswith('/') and '..' not in Path(name).parts
            info = zipfile.ZipInfo(name, (2026, 11, 16, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            z.writestr(info, data)
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None
        assert len(z.namelist()) == len(set(z.namelist()))
    return {'path': str(path), 'bytes': path.stat().st_size, 'sha256': sha(path), 'file_count': len(entries)}


class LinkParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []

    def handle_starttag(self, tag, attrs):
        for key, value in attrs:
            if key in ('src', 'href') and value and not value.startswith('#'):
                self.links.append(value)


PAGE = r'''<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>建筑外挂 · v002 可视审阅</title>
<style>
:root{color-scheme:dark;--bg:#101619;--panel:#192329;--line:#34434b;--text:#eef2ee;--muted:#b0c0c4;--mint:#b6e4ca;--amber:#f2ce92}*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:15px/1.65 -apple-system,BlinkMacSystemFont,"PingFang SC","Microsoft YaHei",sans-serif}a{color:var(--mint);text-underline-offset:4px}button,input{font:inherit}button,.pill{border:1px solid var(--line);border-radius:8px;background:#213039;color:var(--text);padding:8px 13px}button{cursor:pointer}button:hover,button:focus-visible{border-color:var(--mint)}button[aria-pressed=true]{background:var(--mint);color:#172821;border-color:var(--mint)}input{background:#10191f;border:1px solid var(--line);border-radius:8px;padding:10px;color:white;min-width:220px}header,main,footer{max-width:1460px;margin:auto;padding:24px 36px}.top{display:flex;gap:18px;justify-content:space-between;align-items:center;border-bottom:1px solid var(--line)}.brand{font-size:12px;letter-spacing:2px;color:var(--mint)}nav{display:flex;gap:18px;flex-wrap:wrap}h1{font-size:clamp(30px,4vw,52px);line-height:1.18;letter-spacing:-1px;margin:15px 0}h2{font-size:26px;margin:0 0 12px}h3{margin:6px 0 10px}p{margin:10px 0}.muted,small,figcaption{color:var(--muted)}.eyebrow{font:12px/1.5 ui-monospace,monospace;letter-spacing:2px;color:var(--mint)}.hero{display:grid;grid-template-columns:1fr 1.12fr;gap:32px;align-items:center;padding:32px 0 24px}.hero figure{margin:0}.hero img{width:100%;max-height:410px;object-fit:contain;background:#f0f3f2;border-radius:12px}.tag{display:inline-block;color:var(--amber);border:1px solid #685844;border-radius:30px;padding:4px 12px;font-size:12px}.metrics{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;margin:20px 0}.metric{border-top:1px solid var(--line);padding-top:10px}.metric strong{display:block;font:32px ui-monospace,monospace;color:var(--mint)}.metric span{font-size:12px;color:var(--muted)}.flow{background:var(--panel);border-left:3px solid var(--mint);padding:18px 22px;border-radius:8px}.flow b{color:var(--mint)}section{padding:36px 0;border-top:1px solid var(--line);scroll-margin-top:16px}.sectionhead{display:flex;justify-content:space-between;gap:20px;align-items:baseline}.controls{display:flex;gap:8px;flex-wrap:wrap;margin:12px 0}.filterbar{display:flex;justify-content:space-between;gap:12px;flex-wrap:wrap}.gallerylayout{display:grid;grid-template-columns:minmax(0,1.7fr) minmax(330px,1fr);gap:22px;align-items:start}.grid{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:10px}.card{padding:0;text-align:left;overflow:hidden;background:var(--panel);border-radius:10px}.card img{display:block;width:100%;aspect-ratio:4/3;object-fit:contain;background:#f1f4f3}.card .caption{display:block;padding:10px}.card b{display:block;font-size:14px}.card small{font-size:11px}.card[aria-pressed=true]{background:#243e35;color:var(--text);outline:1px solid var(--mint)}aside{position:sticky;top:16px;background:var(--panel);border:1px solid var(--line);border-radius:12px;padding:18px}aside img{width:100%;background:#f1f4f3;border-radius:8px}.statrow{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;padding:15px 0}.statrow strong{display:block;font:25px ui-monospace,monospace;color:var(--mint)}.statrow span{font-size:11px;color:var(--muted)}code,pre{font:12px/1.7 ui-monospace,SFMono-Regular,monospace}code{overflow-wrap:anywhere}pre{background:#0d1418;padding:18px;overflow:auto;border-radius:8px}.twocol{display:grid;grid-template-columns:1fr 1fr;gap:22px}.thumbs{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}figure{margin:0}figure img{width:100%;border-radius:8px;background:#f1f4f3}figcaption{font-size:12px;padding:7px 0}.evidence{width:100%;border-collapse:collapse;font-size:13px}.evidence td,.evidence th{padding:12px;text-align:left;border-bottom:1px solid var(--line);vertical-align:top}.good{color:var(--mint)}.pending{color:var(--amber)}.note{background:#2b2921;border:1px solid #65543c;border-radius:9px;padding:14px 18px}details{border:1px solid var(--line);border-radius:8px;padding:12px;margin:14px 0}summary{cursor:pointer}.downloads{display:flex;gap:12px;flex-wrap:wrap}.downloads a{display:block;border:1px solid var(--line);border-radius:9px;padding:14px 18px;text-decoration:none}.empty{grid-column:1/-1;padding:35px;color:var(--muted)}footer{border-top:1px solid var(--line);font-size:12px}.pathline{margin:10px 0;word-break:break-all}button:focus-visible,a:focus-visible{outline:2px solid var(--amber);outline-offset:3px}@media(min-width:1500px){.grid{grid-template-columns:repeat(4,minmax(0,1fr))}}@media(max-width:1100px){.grid{grid-template-columns:repeat(3,minmax(0,1fr))}.gallerylayout{grid-template-columns:1.4fr 1fr}}@media(max-width:760px){header,main,footer{padding:18px}.hero,.twocol,.gallerylayout{grid-template-columns:1fr}.grid{grid-template-columns:repeat(2,minmax(0,1fr))}aside{position:static}.thumbs{grid-template-columns:repeat(2,1fr)}.top{align-items:flex-start;flex-direction:column}.metrics{gap:6px}.metric strong{font-size:27px}.evidence{font-size:11px}.evidence td,.evidence th{padding:8px}}
</style></head><body>
<header><div class="top"><div class="brand">SEA / BUILDING ATTACHMENTS / V002</div><nav><a href="#gallery">组件图库</a><a href="#text">广告文字</a><a href="#workflow">如何使用</a><a href="#evidence">验证边界</a><a href="#delivery">交付文件</a></nav></div>
<div class="hero"><div><span class="tag">候选静态制作库 · 非 Main 自动接入</span><h1>让房屋保留本体，<br>让外挂独立生长。</h1><p class="muted">32 种独立建筑外挂，四个中文分类；每种均有全新、破损、残破。房屋只是只读宿主，不把外挂烘进 basehouse，不向房屋内核追加配方字段。</p><div class="metrics"><div class="metric"><strong>32</strong><span>种类型 · 已登记 32 条</span></div><div class="metric"><strong>96</strong><span>三态静态组件</span></div><div class="metric"><strong>3</strong><span>全新 / 破损 / 残破</span></div><div class="metric"><strong>117</strong><span>挂载用例 · 117/117</span></div></div><a href="#gallery">进入可筛选图库 ↓</a></div><figure><a href="images/assembly_existing_house.png" target="_blank" rel="noopener"><img src="images/assembly_existing_house.png" alt="已有房屋与独立外挂的 Godot 示例，不是生产 Main"></a><figcaption>Godot 真实渲染 / r9c v2_support · 示例总成含房屋共 9,388 tris、101 实测 draw calls，非单件预算，非生产世界。</figcaption></figure></div>
<div class="flow"><b>在工程中使用</b>　锁定宿主 → 拖图库缩略图，或点击真实墙/屋顶贴面 → 检查绿色 ghost（脚底不支承则红色拒绝）→ 原生 gizmo 调整 → 状态按钮 / 文字编辑 → 应用 → Ctrl+S 手动保存。<br><small>编辑器图库单击只选中且不立即隐藏；双击或“编辑组件”才进入编辑，保留拖放源。本页仅浏览证据，不执行 Godot 挂载。</small></div></header>
<main><section id="gallery"><div class="sectionhead"><h2>32 种组件，一眼选中</h2><span class="muted" id="count">32 / 32 类型</span></div><div class="filterbar"><div class="controls" id="categories" aria-label="组件分类">__CATEGORY_BUTTONS__</div><label><span class="muted">搜索 </span><input id="search" type="search" placeholder="中文名称或 type_id" aria-label="搜索组件"></label></div><div class="controls" id="states" aria-label="全局状态">__STATE_BUTTONS__</div><p class="muted">点击卡片在右侧查看大图与实际统计；切换状态即时更新全部卡片和详情。surface 与 draw call 分列，后者来自视口实测。</p><div class="gallerylayout"><div class="grid" id="cards">__CARDS__</div><aside id="detail" aria-live="polite">__INITIAL_DETAIL__</aside></div><noscript><p class="note">JavaScript 已关闭：下方组件清单仍可逐件打开三态原图；筛选与详情联动需启用 JavaScript。</p></noscript><details><summary>完整组件清单与三态原图（无需脚本）</summary>__STATIC_LIST__</details></section>
<section id="text"><h2>广告文字，不是贴图替字</h2><p class="muted">原创粗英文低面实体笔画，编辑期生成后静态烘焙；不是系统字体，不使用运行时 TextMesh。损伤不删用户原字，超预算拒绝并保留输入。</p><div class="twocol">__TEXT_FIGURES__</div><div class="twocol"><div><h3>文字与预算</h3><p>A–Z、0–9、空格、<code>.-!&amp;</code>，最多 24 个 ASCII 字符。未知字符或全空白拒绝，保原输入、不静默截字。</p><p>每 glyph ≤128 tris；默认总预算 ≤1,800，长文本（&gt;8 字符）≤3,500。当前 96 默认态实际 <b>__TRI_RANGE__ tris</b>，总计 <b>45,376 tris</b>。</p><p>按材质角色合批为 2–4 个 mesh/surface，不为每个 glyph 建独立 node；本批单件实测 draw calls 见详情，不能据此推断世界 FPS。</p></div><div><h3>三种制作样式</h3><p><span class="pill">frame · 边框</span> <span class="pill">block · 块式</span> <span class="pill">marquee · 灯饰</span></p><p class="pending">catalog 已声明三种 style；本批图片没有三个 style 的成套对照图，故不编造“已目检样式样张”。上方仅展示实际 SEA MARKET / OLD HARBOR 图。</p><p class="muted">style、文字、颜色与姿态都是实例参数，不增加 type 数；96 是状态项，不是 96 种资产。</p></div></div></section>
<section id="workflow"><h2>独立挂载，房屋换版不重投</h2><div class="twocol"><div><h3>平级层级示意</h3><pre>Placement
├── Asset                 ← 房屋本体（只读消费）
└── Attachments           ← 与 Asset 平级
    ├── sign_fascia       ← 独立实例 / transform
    ├── ac_wall_single
    └── tank_tower_cone</pre><p>宿主换版只替换 Asset；外挂与现有 transform 保持，不自动重投到新表面。用户必须检查，必要时显式“重新贴合”。</p><p class="good">发布静态审计记录：2,488 个锁定房屋核心文件字节无变更；本次构建另做生产文件前后哈希对照，不将旧基线误说成 HEAD 无差异。</p></div><div><h3>编辑与保存</h3><ol><li>选房屋 placement 并锁定宿主，选择墙面 / 屋顶挂载用途。</li><li>保留图库拖放源；拖缩略图或点真实三角面，不是旧水平 Y 平面。</li><li>ghost 绿色才可落位；脚洞、窄梁、穿墙等支承失败红色拒绝。</li><li>使用 Godot 原生 gizmo 调整位置，按钮切换全新 / 破损 / 残破，并编辑文字。</li><li>应用到独立节点；撤销 / 重做由编辑器事务承担。</li><li>Ctrl+S 手动保存场景；另存组件候选为新 revision，不自动保存 Main。</li></ol><p class="pending">原生 gizmo 轴拖动、OS 焦点与人工手感没有完成本轮人工验收；上面是使用流程，不是本页模拟编辑器。</p></div></div><div class="note"><b>碰撞与水下用途</b><p>人物专用显式 <code>collision_layer=256 / collision_mask=0</code>，五类重件默认开碰撞（屋顶上排风机及四水箱），其余默认关；不能从默认值推断人物 mask 或世界阻挡已经实测。不是导航、船阻挡或潜水功能，不参与 WalkArea、岸线、泡沫等派生。</p><p>水下纯观赏 <code>decorative_underwater</code> 必须关闭碰撞，开启则明确拒绝；不悄悄调整为可用，不附带玩法、泊位或空间逻辑。</p></div></section>
<section id="sheets"><h2>三态总览与真实编辑器证据</h2><p class="muted">八张 contact sheet 为 r9c Godot 图集；编辑器截图来自最终 r9j，二者不是同一次重跑。</p><div class="thumbs">__SHEETS__</div><details><summary>最终编辑器布局与重载截图 · 5 张</summary><div class="thumbs">__EDITOR_FIGURES__</div></details><details><summary>Blender 源 CPU 总览与招牌近景 · 不是游戏渲染</summary><p class="muted">Cycles CPU / 16 samples / 4 threads；仅源展示，不能替代 Godot 或完整接缝验收。</p><div class="thumbs">__BLENDER_FIGURES__</div></details></section>
<section id="evidence"><h2>已验证什么，仍未签署什么</h2><p class="muted">以下为读取既有真实报告，不是本次启动 Godot 重测。不同批次分域陈列，不伪装成同工程一次全通过。</p><table class="evidence"><thead><tr><th>证据域</th><th>实际结果 / 退出码</th><th>范围与原报告</th></tr></thead><tbody>__EVIDENCE_ROWS__</tbody></table><p class="note"><b>最新静态库关卡</b>　__GATE_NOTE__<br>__GATE_SUMMARY__</p><p>已知警告：r9e core 的 NaN 负例 JSON 序列化警告；r9c 旧房屋 fixture 纹理 UID 按路径回退。最终两个 Editor 报告无 warning；没有把旧 r9d 的 5 个失败改写成通过。</p><p class="pending">未签署：FPS / 性能、人工操作手感、OS 焦点、四视口、原生 gizmo 轴拖动、生产 Main、世界导航 / 船只 / 潜水、完整 contacts / 穿插 / 全量美术风格终审、全部双面逐字验收及商业授权。零非预期引擎错误只对对应报告有效，不等于这些项目通过。</p><p class="muted">图库 PNG 是真实渲染证据；本次交付只做静态链接、数据、复制哈希与 ZIP 校验，没有浏览器工具，不声称浏览器实测。</p></section>
<section id="delivery"><h2>交付与工程路径</h2><div class="downloads"><a href="__REVIEW_ZIP_HREF__" download>离线审阅 ZIP<br><small>页面 + 图片 + 报告 + catalog + 组件清单</small></a><a href="__ASSET_ZIP_HREF__" download>v002 资源 ZIP<br><small>96 静态场景 + 配方 + native + 32 Blend + 96 GLB</small></a><a href="component_list.json">组件 / 图片 / 统计清单</a><a href="report.json">构建范围报告</a></div><p class="muted">压缩包下载链接指向同级 outputs 文件；从审阅 ZIP 单独解压时不包含 ZIP 自身及资源 ZIP，需将两包放在该目录旁才能使用下载链接。页面其他资源可离线打开。</p><div class="twocol"><div><h3>已就绪的工程内目录</h3><p class="pathline"><code>godot/scenes/components/facilities/building_attachments/v002/&lt;type_id&gt;/{fresh,damaged,ruined}.tscn</code></p><p class="pathline"><code>art_source/scenes/building_attachments/v002/components/&lt;type_id&gt;.blend</code></p><p class="pathline"><code>art_source/scenes/building_attachments/v002/export/&lt;type_id&gt;__&lt;state&gt;.glb</code></p><p>96 个运行组件为静态无脚本场景；GLB 只是视觉交换，不能替代运行场景。Blend 是原生 JSON 衍生快照，不冒称原生手工 Blender 创作。</p></div><div><h3>资源包不是独立工程</h3><p>保持工程相对路径，解压到原 sea 工程使用；不含 project.godot、完整插件 / 全代码、旧 v001 或历史全档案。共享材质 / shader 与一份固定路径运行色板按依赖打包。</p><p>Blend 的原始绝对色板引用仍为工程中的 <code>art_source/shared/palettes/sea_cabin_timber_8x8_512.png</code>；资源 ZIP 不为每个单件复制色板，离开原工程需手动重新定位到包内固定共享 PNG。shader 还依赖项目已有 <code>world_home_lights</code> 全局配置，不能称脱离仓库可独立运行。</p><p class="pending">授权原记录：<code>project_original_code_no_external_mesh</code> / <code>commercial_legal_review: pending</code>。登记 32 条不代表商业权属已签。旧衍生 manifest 的 pending 字段是制作时快照，当前登记以单独快照与审计为准。</p></div></div><details><summary>报告索引、输入哈希与复现入口</summary>__REPORT_LINKS__<p><code>python3 /Users/zyq/work/sea-work/building_attachments_release/build_review.py --verification-run /绝对/验证目录 --gate-note '关卡说明'</code></p><p class="muted">不传 --verification-run 时静态库关卡保持待补；脚本不启动引擎。SHA-256 清单见 <a href="input_inventory.json">input_inventory.json</a> 与 <a href="file_hashes.json">file_hashes.json</a>。构建脚本副本：<a href="build_review.py">build_review.py</a>。</p></details></section></main><footer>SEA · 2026-11-16 · v002_support · 候选制作 / 非世界安装 · 所有图片均取自已存在文件。</footer>
<script id="review-data" type="application/json">__DATA__</script><script>
'use strict';
const items=JSON.parse(document.getElementById('review-data').textContent);
let category='all',state='fresh',selected=items[0].type_id;
const $=id=>document.getElementById(id), labels={fresh:'全新',damaged:'破损',ruined:'残破'};
function detail(){const item=items.find(x=>x.type_id===selected),s=item.states[state];const panel=$('detail');panel.replaceChildren();
const heading=document.createElement('h3');heading.textContent=item.name+' · '+labels[state];panel.append(heading);
const meta=document.createElement('p');meta.className='muted';meta.textContent=item.category_label+' / '+item.type_id;panel.append(meta);
const link=document.createElement('a');link.href=s.image;link.target='_blank';link.rel='noopener';const image=document.createElement('img');image.src=s.image;image.alt=heading.textContent;link.append(image);panel.append(link);
const stats=document.createElement('div');stats.className='statrow';[['triangles','tris'],['surfaces','surfaces'],['viewport_draw_calls','实测 draw calls']].forEach(([k,l])=>{const cell=document.createElement('div'),v=document.createElement('strong'),label=document.createElement('span');v.textContent=s[k];label.textContent=l;cell.append(v,label);stats.append(cell)});panel.append(stats);
const damage=document.createElement('p');damage.textContent=s.damage;panel.append(damage);
const scope=document.createElement('p');scope.className='muted';scope.textContent='640×480 / Forward+ / 单件视口统计，非 FPS；mesh nodes '+s.mesh_nodes+'。挂载：'+item.mount_label+'；默认碰撞'+(item.collision_default?'开':'关')+'。';panel.append(scope);
const path=document.createElement('code');path.textContent=s.runtime;panel.append(path);
const controls=document.createElement('div');controls.className='controls';const copy=document.createElement('button');copy.textContent='复制工程路径';copy.onclick=()=>{if(navigator.clipboard){navigator.clipboard.writeText(s.runtime).then(()=>copy.textContent='已复制').catch(()=>copy.textContent='请手动选择上方路径')}else{copy.textContent='请手动选择上方路径'}};const original=document.createElement('a');original.href=s.image;original.textContent='打开原图';original.target='_blank';original.rel='noopener';controls.append(copy,original);panel.append(controls);
if(s.close_image){const near=document.createElement('a');near.href=s.close_image;near.target='_blank';near.rel='noopener';near.textContent='打开另配近景（文本 / 统计可能不同，以报告为准）';panel.append(near)}}
function render(){let visible=0;const q=$('search').value.trim().toLowerCase();document.querySelectorAll('.card').forEach(card=>{const item=items.find(x=>x.type_id===card.dataset.id);const show=(category==='all'||item.category===category)&&(!q||(item.name+' '+item.type_id+' '+item.category_label).toLowerCase().includes(q));card.hidden=!show;if(show)visible++;card.setAttribute('aria-pressed',String(item.type_id===selected));card.querySelector('img').src=item.states[state].image;card.querySelector('img').alt=item.name+' · '+labels[state];card.querySelector('small').textContent=labels[state]+' · '+item.states[state].triangles+' tris';});$('count').textContent=visible+' / 32 类型';let empty=$('empty');if(!empty){empty=document.createElement('p');empty.id='empty';empty.className='empty';empty.textContent='没有匹配组件；请修改关键词或分类。';$('cards').append(empty)}empty.hidden=visible>0;detail()}
$('categories').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;category=b.dataset.category;document.querySelectorAll('#categories button').forEach(x=>x.setAttribute('aria-pressed',String(x===b)));render()});
$('states').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;state=b.dataset.state;document.querySelectorAll('#states button').forEach(x=>x.setAttribute('aria-pressed',String(x===b)));render()});
$('search').addEventListener('input',render);$('cards').addEventListener('click',e=>{const b=e.target.closest('.card');if(!b)return;selected=b.dataset.id;render();if(matchMedia('(max-width:760px)').matches)$('detail').scrollIntoView({behavior:'smooth',block:'start'})});render();
</script></body></html>'''


def main():
    parser = argparse.ArgumentParser(description='组装建筑外挂离线审阅与资源 ZIP，不运行引擎。')
    parser.add_argument('--verification-run', type=Path, help='最新静态库验证目录或 report.json，必须已存在')
    parser.add_argument('--gate-note', default='生产静态库正式导入 / 最小工程验证由主线程执行，当前交付未收到最终报告，保持待补。')
    args = parser.parse_args()
    for p in (OUT, Path(__file__), OUT.parent / 'building_attachments_review_20261116.zip', OUT.parent / 'building_attachments_assets_v002.zip'):
        check_parent(p)
    before = protected_snapshot()
    if OUT.exists() and not (OUT / 'report.json').is_file():
        raise RuntimeError('交付目录已存在但无本脚本报告，拒绝接管')
    if not OUT.exists():
        OUT.mkdir()
    for name in ('images', 'editor', 'blender', 'reports'):
        child = OUT / name
        check_parent(child)
        if not child.exists():
            child.mkdir()
    inputs = {}
    def consume(path):
        path = Path(path)
        data = path.read_bytes()
        inputs[str(path)] = {'path': str(path), 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
        return data
    def copy(path, relative):
        target = OUT / relative
        check_parent(target)
        data = consume(path)
        target.write_bytes(data)
        assert sha(target) == hashlib.sha256(data).hexdigest()
        return relative
    catalog_path = REPO / 'godot/data/building_attachments/catalog_v1.json'
    catalog = json.loads(consume(catalog_path))
    visual = json.loads(consume(VIS / 'visual_report.json'))
    library = json.loads(consume(LIB / 'library_manifest.json'))
    derived = json.loads(consume(ART / 'source/derived_manifest.json'))
    registry = json.loads(consume(REPO / 'assets/registry/ledgers/scenes.json'))
    registered = [a for a in registry['assets'] if a.get('asset_id', '').startswith('SEA-SCENE-BAT-')]
    assert len(registered) == 32 and {a['type_id'] for a in registered} == {e['type_id'] for e in catalog['entries']}
    copy(catalog_path, 'catalog_v1.json')
    pngs = sorted(VIS.glob('*.png'))
    assert len(pngs) == 131
    for path in pngs:
        copy(path, 'images/' + path.name)
    capture_by_file = {Path(c['path']).name: c for c in visual['captures']}
    data = []
    runtime_map = {(r['type_id'], r['condition']): r for r in library['records']}
    source_map = {p['type_id']: p for p in derived['packages']}
    for entry in catalog['entries']:
        tid = entry['type_id']
        row = dict(entry, category_label=CATEGORIES[entry['category']], mount_label={'wall': '墙面', 'roof': '屋顶', 'any': '墙面 / 屋顶'}[entry['mount_mode']], states={})
        for condition in STATES:
            filename = f'{tid}_{condition}.png'
            assert (VIS / filename).is_file()
            stats = capture_by_file[filename]
            record = runtime_map[(tid, condition)]
            assert stats['triangles'] == record['stats']['triangles']
            state = {k: stats[k] for k in ('triangles', 'surfaces', 'viewport_draw_calls', 'mesh_nodes')}
            state.update(image='images/' + filename, damage=entry['damage'][condition], runtime=f'res://scenes/components/facilities/building_attachments/v002/{tid}/{condition}.tscn')
            near = VIS / f'close_{tid}_{condition}.png'
            if near.is_file():
                state['close_image'] = 'images/' + near.name
            row['states'][condition] = state
        row['source_blend'] = str(Path(source_map[tid]['blend']).relative_to(REPO))
        data.append(row)
    assert len(data) == 32
    triangles = [s['triangles'] for e in data for s in e['states'].values()]
    assert sum(triangles) == 45376
    write_json(OUT / 'component_list.json', data)
    write_json(OUT / 'registration_snapshot.json', {'scope': '只读当前32条登记，不代表世界安装或商业授权', 'assets': registered})
    reports = {
        'visual_report.json': VIS / 'visual_report.json',
        'visual_runner_r9c.json': VIS_RUN / 'report.json',
        'historical_matrix_r9d_failed.json': VIS_RUN / 'full_matrix_report.json',
        'current_core_r9e.json': CORE_RUN / 'report.json',
        'current_core_detail_r9e.json': CORE_RUN / 'project/outputs/building_attachments_report.json',
        'editor_runner_r9j.json': EDITOR_RUN / 'report.json',
        'editor_detail_r9j.json': EDITOR_RUN / 'project/outputs/building_attachments_editor_report.json',
        'all_mounts_r9j.json': EDITOR_RUN / 'project/outputs/building_attachments_all_mounts.json',
        'old_assembly_regression_r9j.json': OLD_RUN / 'report.json',
        'final_matrix_r9j.json': EDITOR_RUN / 'final_matrix_report.json',
        'blender_reopen_validation.json': SOURCE_REPORTS / 'reopen_validation_final.json',
        'blender_delivery_summary.json': SOURCE_REPORTS / 'delivery_summary.json',
        'blender_render_validation.json': SOURCE_REPORTS / 'render_validation.json',
        'registration_static_audit.json': WORK / 'building_attachments_release/audit.json',
        'runtime_library_manifest.json': LIB / 'library_manifest.json',
    }
    for filename, path in reports.items():
        copy(path, 'reports/' + filename)
    core = read_json(reports['current_core_detail_r9e.json'])
    assert core['checks'] == 11122 and not core['failures'] and core['exit_code'] == 0
    assert visual['checks'] == 507 and not visual['failures'] and visual['passed']
    blender_validation = read_json(reports['blender_reopen_validation.json'])
    assert blender_validation['passed'] and blender_validation['packages_reopened'] == 32
    assert len(blender_validation['states']) == 96
    assert sum(s['glb']['triangles'] for s in blender_validation['states']) == 45376
    editor = read_json(reports['editor_detail_r9j.json'])
    assert editor['checks'] == 328 and not editor['failures'] and all(x['passed'] for x in editor['all_mounts']) and len(editor['all_mounts']) == 117
    editor_pngs = sorted((EDITOR_RUN / 'project/outputs').glob('building_attachments_editor_*.png'))
    assert len(editor_pngs) == 5
    for p in editor_pngs:
        copy(p, 'editor/' + p.name)
    blender_pngs = [SOURCE_REPORTS / n for n in ('overview_front.png', 'overview_oblique.png', 'overview_top.png', 'sign_close.png')]
    for p in blender_pngs:
        copy(p, 'blender/' + p.name)
    gate_summary = '未读取最新静态库验证报告；不据此签导入通过。'
    gate = None
    if args.verification_run:
        p = args.verification_run.expanduser().resolve()
        if p.is_dir():
            p = p / 'report.json'
        copy(p, 'reports/latest_verification.json')
        gate = read_json(p)
        reports['latest_verification.json'] = p
        summaries = []
        for filename in ('attachment_library_report.json', 'building_attachments_report.json', 'building_attachments_editor_report.json', 'building_attachments_all_mounts.json', 'scene_assembly_report.json', 'workshop_upgrade_report.json'):
            inner_path = p.parent / 'project/outputs' / filename
            if inner_path.is_file():
                target = 'latest_' + filename
                copy(inner_path, 'reports/' + target)
                reports[target] = inner_path
        for key, result in gate.get('results', {}).items():
            checks, failures = result.get('checks'), result.get('failures')
            if key == 'building-attachments' and 'latest_building_attachments_report.json' in reports:
                detail = read_json(reports['latest_building_attachments_report.json'])
                checks, failures = detail.get('checks'), len(detail.get('failures', []))
            summaries.append(f'{key}: {checks if checks is not None else "未列"} checks / {failures if failures is not None else "未列"} failures / exit {result.get("exit_code", "未列")}')
        imported = gate.get('asset_import', {})
        gate_summary = f'实际导入 exit {imported.get("exit_code", "未列")}，非预期错误 {len(imported.get("unexpected_errors", []))}；' + '；'.join(summaries)
        gate_summary += '。同一隔离最小工程回归，不是生产 Main；r9c 视觉图没有在此重跑。'
        if not gate.get('results'):
            gate_summary = '报告没有 results 字段，仅按原报告提供，不推断通过。'
    def fig(relative, caption):
        return f'<figure><a href="{html.escape(relative)}" target="_blank" rel="noopener"><img loading="lazy" src="{html.escape(relative)}" alt="{html.escape(caption)}"></a><figcaption>{html.escape(caption)}</figcaption></figure>'
    def detail_markup(item):
        s = item['states']['fresh']
        return f'<h3>{html.escape(item["name"])} · 全新</h3><img src="{s["image"]}" alt="{html.escape(item["name"])}"><div class="statrow"><div><strong>{s["triangles"]}</strong><span>tris</span></div><div><strong>{s["surfaces"]}</strong><span>surfaces</span></div><div><strong>{s["viewport_draw_calls"]}</strong><span>实测 draw calls</span></div></div><p>{html.escape(s["damage"])}</p>'
    cards = ''.join(f'<button class="card" data-id="{e["type_id"]}" aria-pressed="{str(i == 0).lower()}"><img loading="lazy" src="{e["states"]["fresh"]["image"]}" alt="{html.escape(e["name"])} · 全新"><span class="caption"><b>{html.escape(e["name"])}</b><small>全新 · {e["states"]["fresh"]["triangles"]} tris</small></span></button>' for i, e in enumerate(data))
    static_list = '<table class="evidence">' + ''.join('<tr><td>' + html.escape(e['name']) + '</td><td>' + ' / '.join(f'<a href="{e["states"][s]["image"]}">{label}</a>' for s, label in STATES.items()) + '</td></tr>' for e in data) + '</table>'
    evidence = [
        ('内核 / r9e 当前 Store', '11,122 checks / 0 failures / exit 0', 'current_core_detail_r9e.json', '纯逻辑与存储断言；产品 core/data 哈希与最终 Editor 一致，不等于当前生产整工程重跑'),
        ('几何 / 库构建 / r9c', '96 variants / exit 0', 'visual_runner_r9c.json', 'native_v2_support 冻结几何来源；Store 后续修复不追认为该库原始来源'),
        ('Godot 视觉 / r9c', '507 checks / 0 failures / exit 0', 'visual_report.json', '131 PNG / 8 contact sheets；真实 Forward+，没有 FPS 结论'),
        ('完整编辑器 / r9j', '328 checks / 0 failures / exit 0', 'editor_runner_r9j.json', '首个 3D 视口真实 Gallery 拖放 / surface click；不是人工测试，也不覆盖原生 gizmo 轴拖动'),
        ('全部挂载 / r9j', '117 / 117 true · 96 默认 + 21 any 额外', 'all_mounts_r9j.json', '实际 profile / installation / insert / delete / undo / redo；不借此签全世界导航'),
        ('旧装配单独回归 / r9j', '78 checks / 0 failures / exit 0', 'old_assembly_regression_r9j.json', '旧 building / plant 拖放回归，不并入外挂 328，也不当作 78 种新外挂'),
        ('Blender 重开 / v002', '32 Blend / 96 GLB / passed true', 'blender_reopen_validation.json', 'UV 与 native 三角/位置/法线比对；GLB 无内嵌图片/碰撞；部分 contacts 不能证明全接缝'),
        ('登记静态审计', '32 source / 32 records / 96 scenes', 'registration_static_audit.json', '2,488 锁定核心文件无差异；该审计未运行 Godot / full contracts'),
    ]
    replacements = {
        '__CATEGORY_BUTTONS__': ''.join(f'<button data-category="{key}" aria-pressed="{str(key == "all").lower()}">{label}</button>' for key, label in {'all': '全部 32', **CATEGORIES}.items()),
        '__STATE_BUTTONS__': ''.join(f'<button data-state="{key}" aria-pressed="{str(key == "fresh").lower()}">{label}</button>' for key, label in STATES.items()),
        '__CARDS__': cards, '__INITIAL_DETAIL__': detail_markup(data[0]), '__STATIC_LIST__': static_list,
        '__TEXT_FIGURES__': ''.join(fig('images/' + name, f'Godot 原创字样 / {text} · {capture_by_file[name]["triangles"]} tris / {capture_by_file[name]["viewport_draw_calls"]} 实测 draw calls') for name, text in [('text_SEA_MARKET.png', 'SEA MARKET'), ('text_OLD_HARBOR.png', 'OLD HARBOR')]),
        '__TRI_RANGE__': f'{min(triangles)}–{max(triangles)}',
        '__SHEETS__': ''.join(fig('images/' + p.name, 'Godot / 三态总览 ' + p.stem[-2:]) for p in sorted(VIS.glob('contact_sheet_*.png'))),
        '__EDITOR_FIGURES__': ''.join(fig('editor/' + p.name, '最终 r9j 编辑器 / ' + p.stem.removeprefix('building_attachments_editor_')) for p in editor_pngs),
        '__BLENDER_FIGURES__': ''.join(fig('blender/' + p.name, 'Blender Cycles CPU · 不是游戏图 / ' + p.stem) for p in blender_pngs),
        '__EVIDENCE_ROWS__': ''.join(f'<tr><td>{html.escape(a)}</td><td class="good">{html.escape(b)}</td><td>{html.escape(d)}<br><a href="reports/{c}">{c}</a></td></tr>' for a, b, c, d in evidence),
        '__GATE_NOTE__': html.escape(args.gate_note), '__GATE_SUMMARY__': html.escape(gate_summary),
        '__REVIEW_ZIP_HREF__': '../building_attachments_review_20261116.zip', '__ASSET_ZIP_HREF__': '../building_attachments_assets_v002.zip',
        '__REPORT_LINKS__': '<ul>' + ''.join(f'<li><a href="reports/{n}">{n}</a></li>' for n in reports) + '</ul>',
        '__DATA__': json.dumps(data, ensure_ascii=False).replace('<', '\\u003c'),
    }
    page = PAGE
    for key, value in replacements.items():
        page = page.replace(key, value)
    assert not re.search(r'__[A-Z_]+__', page)
    (OUT / 'index.html').write_text(page)
    copy(Path(__file__), 'build_review.py')
    asset_entries = {}
    asset_sources = {}
    def add_asset(path):
        path = Path(path)
        relative = str(path.relative_to(REPO))
        asset_entries[relative] = consume(path)
        asset_sources[relative] = inputs[str(path)]
    expected_runtime = []
    for e in data:
        tid = e['type_id']
        blend = ART / 'components' / f'{tid}.blend'
        assert sha(blend) == source_map[tid]['blend_sha256']
        add_asset(blend)
        for condition in STATES:
            rec = runtime_map[(tid, condition)]
            for suffix, hash_key in [('.tscn', 'scene'), ('.native.json', 'native_geometry'), ('.recipe.json', 'recipe')]:
                path = LIB / tid / (condition + suffix)
                assert sha(path) == rec['sha256'][hash_key]
                add_asset(path)
                if suffix == '.tscn':
                    text = path.read_text()
                    assert not re.search(r'\bscript\s*=|type="Script"|TextMesh', text)
                    expected_runtime.append(path)
            glb = ART / 'export' / f'{tid}__{condition}.glb'
            source_state = next(x for x in source_map[tid]['states'] if x['condition'] == condition)
            assert sha(glb) == source_state['glb_sha256']
            add_asset(glb)
        registration = LIB / tid / 'registration_manifest.json'
        add_asset(registration)
    for path in (LIB / 'library_manifest.json', LIB / 'delivery_manifest.json', ART / 'source/derived_manifest.json', catalog_path):
        add_asset(path)
    # 只闭包静态场景实际依赖；不复制整个代码库或 project.godot。
    dependencies = set()
    def add_dependencies(path):
        for uri in re.findall(r'res://[^"\s]+', path.read_text()):
            dependency = REPO / 'godot' / uri.removeprefix('res://')
            if dependency in dependencies:
                continue
            assert dependency.is_file(), uri
            dependencies.add(dependency)
            add_asset(dependency)
            if dependency.suffix in ('.tres', '.gdshader', '.gdshaderinc'):
                add_dependencies(dependency)
    for path in expected_runtime:
        add_dependencies(path)
    palette = REPO / 'godot/assets/textures/shared/sea_cabin_timber_8x8_512.png'
    assert palette in dependencies
    assert sha(palette) == sha(REPO / 'art_source/shared/palettes/sea_cabin_timber_8x8_512.png')
    consume(REPO / 'art_source/shared/palettes/sea_cabin_timber_8x8_512.png')
    if palette.with_suffix('.png.import').exists():
        add_asset(palette.with_suffix('.png.import'))
    asset_entries['package_manifest.json'] = json_bytes({'version': 'v002', 'types': 32, 'states': 96, 'source_blend': 32, 'exchange_glb': 96, 'standalone': False, 'runtime_scriptfree': True, 'files': asset_sources, 'shared_dependencies': [str(p.relative_to(REPO)) for p in sorted(dependencies)], 'palette_physical_copies': 1, 'source_palette_existing_repo_path': 'art_source/shared/palettes/sea_cabin_timber_8x8_512.png', 'notes': ['原 sea 工程相对路径已就绪；不含全代码、project.godot、旧v001或历史档案', 'Blend原始绝对色板引用不改写；脱离原工程需重新定位到包内godot/assets/textures/shared/sea_cabin_timber_8x8_512.png', 'shader的world_home_lights由原工程全局配置提供；不是独立运行工程', 'GLB仅视觉交换，不作运行时替换；原derived/library manifest保留制作时字段，当前登记见registration_snapshot'], 'license_quote': catalog['source'], 'commercial_legal_review': 'pending'})
    asset_entries['component_list.json'] = json_bytes(data)
    asset_entries['registration_snapshot.json'] = (OUT / 'registration_snapshot.json').read_bytes()
    asset_entries['reports/blender_reopen_validation.json'] = consume(SOURCE_REPORTS / 'reopen_validation_final.json')
    assert len([n for n in asset_entries if n.endswith('.blend')]) == 32
    assert len([n for n in asset_entries if n.endswith('.glb')]) == 96
    assert len([n for n in asset_entries if n.endswith('.tscn')]) == 96
    assert len([n for n in asset_entries if n.endswith('.png')]) == 1
    assert not any('/v001/' in n or n.endswith(('.gd', '.key', '.pem')) or '.git/' in n for n in asset_entries)
    asset_zip = archive(OUT.parent / 'building_attachments_assets_v002.zip', asset_entries)
    write_json(OUT / 'input_inventory.json', list(inputs.values()))
    ast_scripts = re.findall(r'<script>(.*?)</script>', page, re.S)
    js_check = subprocess.run(['node', '--check'], input='\n'.join(ast_scripts), text=True, capture_output=True)
    assert js_check.returncode == 0, js_check.stderr
    after = protected_snapshot()
    changed = [n for n in sorted(set(before) | set(after)) if before.get(n) != after.get(n)]
    report = {'schema': 'sea.building_attachments.user_review.v1', 'scope': '只写审阅输出与工程外buildscript；读取既有真实证据，不启动Godot/Blender/浏览器', 'types': len(data), 'states': 96, 'mount_cases': 117, 'registered_asset_types': len(registered), 'sourcefilecount': len(inputs), 'source_blend_count': 32, 'exchange_glb_count': 96, 'runtime_scene_count': 96, 'visual_source_png_count': len(pngs), 'pngcount': 131 + len(editor_pngs) + len(blender_pngs), 'triangles_sum': sum(triangles), 'triangles_range': [min(triangles), max(triangles)], 'script_path': str(Path(__file__).resolve()), 'gate_note': args.gate_note, 'verification_run': str(args.verification_run) if args.verification_run else None, 'gate_summary': gate_summary, 'asset_zip': asset_zip, 'protected_file_count': len(before), 'protected_file_changes_during_build': changed, 'production_files_written_by_script': False, 'browser_tested': False, 'engine_run_by_script': False, 'historical_failed_matrix_retained': True, 'image_copy_hash_mismatches': 0, 'license': '商业权属pending，不由登记或静态校验晋升', 'zip_note': '审阅ZIP不含本身与资源ZIP；delivery_report.json为最终外层字节统计，不放入ZIP以避免自引用', 'evidence_sources': {k: str(v) for k, v in reports.items()}}
    write_json(OUT / 'report.json', report)
    # ZIP 哈希与最终文件数另写外层报告，避免归档自引用。
    review_files = [p for p in sorted(OUT.rglob('*')) if p.is_file() and p.name not in ('delivery_report.json', 'file_hashes.json')]
    write_json(OUT / 'file_hashes.json', [{'path': str(p.relative_to(OUT)), 'bytes': p.stat().st_size, 'sha256': sha(p)} for p in review_files])
    links = LinkParser()
    links.feed(page)
    for link in links.links:
        assert not link.startswith(('http:', 'https:', 'file:', '//')), link
        target = (OUT / link).resolve()
        if link.endswith('.zip'):
            continue
        assert target.is_file(), link
    for e in data:
        for state in e['states'].values():
            assert (OUT / state['image']).is_file()
            if 'close_image' in state:
                assert (OUT / state['close_image']).is_file()
    review_files = [p for p in sorted(OUT.rglob('*')) if p.is_file() and p.name != 'delivery_report.json']
    review_zip = archive(OUT.parent / 'building_attachments_review_20261116.zip', {OUT.name + '/' + str(p.relative_to(OUT)): p.read_bytes() for p in review_files})
    assert review_zip['bytes'] <= 50_000_000
    assert all((OUT / link).resolve().is_file() for link in links.links)
    result = {'sourcefilecount': len(inputs), 'pngcount': report['pngcount'], 'review_file_count_in_zip': len(review_files), 'review_zip': review_zip, 'assets_zip': asset_zip, 'static_link_count': len(links.links), 'static_link_missing': 0, 'image_copy_hash_mismatches': 0, 'runtime_scriptfree_count': 96, 'javascript_syntax_exit_code': js_check.returncode, 'protected_file_count': len(before), 'protected_file_changes_during_build': changed, 'browser_tested': False, 'repeatable_script': str(Path(__file__).resolve()), 'report': str(OUT / 'report.json'), 'outer_report_not_archived': str(OUT / 'delivery_report.json')}
    write_json(OUT / 'delivery_report.json', result)
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
