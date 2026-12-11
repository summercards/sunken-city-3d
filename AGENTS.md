# sea 工程协作约定

1. 开始工作先读 `GDD_V1.0.md`，从功能导航定位本次 FeatureID，再读该功能的 `spec.md` 和 `ledger.md`。主文档是唯一中控。
2. 每个登记功能必须有独立文档和账本，计划中功能也不例外。设计条款有稳定 ID，账本逐条承接；不能用模块目录或资产分账本代替功能账本。
   新增章节只能**追加在原有内容之后**（标题 → 主文档回链 → `## 登记头` JSON → 历次章节 → `## 设计承接与实施条目` 的顺序不可改动）。禁止用"整文件重写"或"取前 N 行替换"的方式保存账本：2026-11-03 与 11-04 各发生过一次，`asset`、`world` 两个账本的标题、回链与登记头被顶层新章节整段覆盖，检查脚本直接崩在解码上。
3. 主文档拥有全局规则、功能范围与关系；功能文档拥有细则；功能账本拥有实施状态和证据。改完运行 `python3 scripts/check_feature_contracts.py --sync` 同步摘要，再运行不带参数的检查。
4. 两套实现各占一个顶层目录，互不引用：正式代码位于 `godot/src/<职责>/`；网页原型的一切（`index.html`、`*.js`、`ui.css`、`vendor/`、`refs/`、`tests/`、`tools/`）位于 `web/`。不得在根目录新增网页文件，也不得让 `godot/` 相对引用 `web/` 之外的位置。`godot/tests/parity` 仅为旧算法对照，不能作为正式实现通过的唯一证据。
5. 网页原型的静态服务根必须是 `web/`（`cd web && python3 -m http.server 8765`）；Godot 侧烘焙与抓图工具按 `http://localhost:8765/index.html` 取页面，移动原型内部文件时须同步更新该约定与 `web/tests` 的产物路径。
6. 状态只有一个写入者，跨功能经命令/查询/事件。种植、订单规则必须保留注入端口，不得重新访问全局 Economy、Main 或 UI。
7. 正式场景与资产路径保持稳定。旧构建器只能在 `scripts/create_generation_candidate.py` 创建的工程外副本运行，审阅差异后逐文件接入；不覆盖手工 TSCN。
8. 所有运行验证使用 `scripts/run_verification.py`，在 Autoload 前隔离用户数据。真实渲染、预期故障、未执行项和退出码分别记录。相关专项通过后再跑必要集成，不以历史结果代替当前实测。
9. 资产从 `assets/registry/ledger_index.json` 解析所属分账本，AssetID 不重复。授权或正式接入未核验时明确 pending，不通过批量更新哈希隐藏未知变更。
10. 输出放工程外 `sea-work/`，可通过 `SEA_WORK_ROOT` 重定向；必要代码和文档留仓库。现有 outputs 含历史工具与源引用，不批量删除。
11. 交付更新本功能账本及 `docs/development/` 记录。用户已授权范围内持续完成，不增加重复审批。
12. **位置以用户手动摆放为准。** 主场景 `godot/scenes/main.tscn` 里用户亲手拖出来的 `transform` 是位置的唯一真值；`zones.json` 的 `origin`、设计文档里写的坐标、交付记录里的锚点，全部是**初期参考位**，不是验收标准。
    - 带入（新建或替换）一个建筑时，先给一个参考位并写进文档，标明「参考位」；用户手动摆完之后，**以他摆的为准**，不改回参考值。
    - 参考位与实测不一致属正常状态，不因此报错；但**必须在台账里留一行**（`docs/features/world/placed_positions.md`），写清参考位、实测位、偏差与时间。没有台账行才报错。
    - 文档不得把参考坐标写成硬规则（如「锚点必须是 (156.15, 1.12, 2.47)」）。取消坐标断言，改为断言「与 TSCN 一致」。
    - 校验：`python3 scripts/check_placed_positions.py`。台账漏行、台账数值与 TSCN 不符、或文档里出现被钉死的绝对坐标，均失败。
13. **收藏品新增、重制或扩能力，先走一张总表与一个制作入口。** 用 `godot/assets/data/collectibles.json` 查物品 ID、用途、造型和版本引用；用 `python3 scripts/collectibles.py` 查单件、创建候选、构建和检查。资产版本／来源按原 AssetID 登记 `items` 分账本，不复制玩法数据。不重跑首批全量生成器，不覆盖正式模型，不为没接通的功能加入口。[制作流程](docs/development/2026-12-06_collectibles.md)。
