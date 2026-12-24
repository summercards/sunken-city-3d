# web · Three.js 原型

本目录是 sea 的网页版全集：**冻结的历史原型**，用作 Godot 侧的几何烘焙来源与视觉数值对照。当前玩法设计以 [GDD_V1.0.md](../GDD_V1.0.md) 和 `godot/` 为准，不在此新增玩法规则。

## 自洽边界

目录内引用闭合，不读写仓库其他位置：

| 路径 | 内容 |
|---|---|
| `home.html` | 设计中心主页：整合 GDD、系统设定、50 个功能入口、规范与现有网页端 |
| `index.html` | 原型入口；`importmap` 把 `three` 指到 `vendor/` |
| `*.js` | 22 个模块，`gameplay.js` 是主编排 |
| `ui.css` | 全部界面样式 |
| `vendor/` | `three.module.js`、`OrbitControls.js` |
| `refs/` | 原画参考图，运行时由参考图卡片的切换按钮读取 |
| `tests/` | 浏览器/单元回归与静态阅读页检查 |
| `tools/` | CDP 截图、地图打包与设计中心快照生成脚本 |
| `portal/` | 由 `build_portal.py` 生成的设计中心清单、文档快照与图片预览（不手工编辑） |

## 运行

静态服务根必须是本目录，页面 URL 才是 `/index.html` —— Godot 侧的烘焙与抓图工具按这个约定取页面：

```bash
cd web && python3 -m http.server 8765
# 浏览器打开 http://127.0.0.1:8765/index.html
```

服务换成别的根目录会让 `godot/tools/export_from_web.cjs`、`capture_*.cjs` 全部 404。

## 测试

从**仓库根**执行，脚本里的 `outputs/...` 相对当前工作目录写盘：

```bash
node web/tests/water-regression.cjs
node web/tests/zone-travel.cjs
```

`economy-unit.cjs` 用 `import('../economy.js')` 相对自身定位模块，位置变更时不需要改。

## 与 Godot 的关系

单向：`godot/tools/export_from_web.cjs` 通过 CDP 打开本目录页面，把静态几何烘焙成 `godot/assets/baked/*.bin`。Godot 不引用本目录任何文件，本目录也不读取 Godot 产物。

八个 Godot 模块的注释写着「对齐网页版 xxx.js」，说明数值仍以原型为基准；改动这些数值时应同时评估两侧，避免只改一边。

## 设计中心主页

`home.html` 是设计文档与现有网页端的统一入口：首页展示 GDD 框架摘要与最新阶段记录、系统设定卡片、50 个 FeatureID 的功能索引（可按状态/分组/关键词筛选，打开设计条款、实施账本和 GDD 对应行）、设计规范与专题，以及全部 607 份仓库文档的离线阅读器。三张网页卡片分别以相对链接打开 `index.html`、`story.html`、`sea-surface-grid.html`；`story.html` 与图册页眉也增加了返回设计中心的链接。原型的 `index.html` 入口、路由和脚本保持原样。

文档源文件仍是唯一事实来源；网页只是生成后的阅读层，不修改 `GDD_V1.0.md` 或任何 `spec.md` / `ledger.md`。修改文档或新增功能后，从仓库根重新生成快照：

```bash
python3 -B web/tools/build_portal.py
```

从 `web/` 静态服务打开 `http://127.0.0.1:8765/home.html`，或离线直接打开 `web/home.html`。文档正文按需载入 `portal/docs-data.js`，首页只加载较小的 `portal/manifest.js`。静态检查：

```bash
node web/tests/portal.cjs
```

## 主线剧情任务卡

`story.html`、`story.css`、`story.js` 是独立的《第九幅画》剧情结构阅读页，不参与 `index.html` 的游戏运行。从 `web/` 静态服务打开 `http://127.0.0.1:8765/story.html`；无外部依赖，可离线打开。数据整理自 `docs/features/quest/main_story.md` v0.3（8 张生活主线卡、10 张第一卷分章卡与 1 张第二卷草案预告），修改剧情稿时同步更新。

静态校验：`node web/tests/story-cards.cjs`。
