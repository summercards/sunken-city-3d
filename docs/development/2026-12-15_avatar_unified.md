# 2026-12-15 · SEA-AVATAR-R35 一体身体

上一版仍是分件。本次在 `avatar_limb_skinning.gd` 重建从领口到掌尖、鞋底的表面。肩从胸部两侧的开口续接，腰环贯通衣裤，裆部共边将下缘分成两条腿。只有颈顶、掌尖和鞋底收口；没有封在身体内部的独立四肢。四个肢体查询和 Shirt、Pelvis 现在都是全身索引的局部视图，后两者的旧节点不再有几何。头脸、头发、帽子、衣饰和装备仍独立。

- 实际 ArrayMesh 的单个 surface 为 3,202 顶点、9,600 边、6,400 三角形；连通、闭合、退化面 0。每肩和每髋各用 24 点边界，腕踝在同一条网格带上。校验有向边、整体连通、欧拉数、法线、权重、实际动作中的共点、GPU 单骨变形。衣物净空探针只在测量时封闭上衣边界，用射线奇偶和三角形距离，不生成第二套衣身。
- 沿用 21 骨、四槽权重、手脚控制和道具挂点。体型拟合在静止顶点和逆绑定中完成，root 不再被两臂覆盖。颜色、衣裤和鞋款由顶点区域与同一材质驱动。九项捏人、四种体型、存档格式和玩法胶囊（半径 0.22 m、高 1.30 m）不变。未生成 GLB 或更换头部。按既有 AssetID 登记 AVATAR v010、RIG v010、SHAPE v007；以 R34 和本次隔离快照核对 6 个已有资源条目，不刷新其他哈希。

## 最终证据

均经 `scripts/run_verification.py`，根为 `sea-work/verification/`。下列各入口退出 0，预期故障和非预期脚本错误均为空，除特别标注的失败入口外。保留导航半径取整、相反锚点及无 2D 内容时 MSAA 警告。数字为检查数，居民实拍按图片计。

| 批次 | 入口与结果 |
| --- | --- |
| `20261215-142345-weld-shape-55646d` 逻辑 | avatar-skinning 597、avatar-graphic 389、avatar-proportions 10、avatar-customization 3614 |
| `20261215-142424-body35-play-960406` 逻辑 | rowing-fit 102175、npc-appearance 2469、avatar 185、avatar-restart 8、npc-integration 958、harvest-receive 139、shore-stride 76、dive-control 490、fishing 319。握桨最大误差 1.15 mm、落座最大误差 6.59 mm 内、腿穿座板 0。 |
| `20261215-142424-body35-render-0a2538` 真实渲染 | visual-avatar-shoulders 31、visual-avatar-skinning 611、visual-avatar-graphic 458、visual-avatar-proportions 13、visual-avatar-customization 354、visual-npc-appearance 241 PNG、visual-rowing-fit 102175、visual-shore-stride 83、visual-diver-touch 56。另有 visual-fishing-poses 6/68 失败，退出 1，整批退出 1；见下行修复。 |
| `20261215-142617-body35-grip-764e1e`、`20261215-142640-body35-fishing-d8a394` | 右掌在待机和出手时深入衣身；保持握点与 IK 不变，将两处持竿参考位向前移 25 / 35 mm。visual-fishing-poses 68/0（实拍七个采样时刻、三方向），fishing 319/0（逻辑），各退出 0。 |

实拍批次的 `project/outputs/` 下查看 `avatar-skinning-contract.json`、`avatar-shoulders-fit.png`、`avatar-shoulders-actions.png`、`avatar-skin-palm.png`、`avatar-skin-shoe.png`、`avatar-customization-body-11.png`、`rowing-fit-side.png`、`avatar-skin-action-swimming.png`、`npc-appearance-npc_luo_yan-front.png`；钓鱼采用修复后 grip 批次 `fishing-poses.png`。与 R34 同机位裁图在 `sea-work/body35/body-comparison.png`。

## 失败、修复与未覆盖项

- `unified-body-draft` 至 `draft7` 蒙皮退出 124（runner 1）：类型推断、骨架路径、法线或材质参数故障。`draft8` 和 `unified-body-visual-draft` 分别 84/416、84/430 失败，退出 1；`unified-body-avatar-draft` 退出 0；`unified-body-regression-draft` 捏人和居民退出 0、图形 26/389 与比例 1/10 失败，退出 1。原型仍有独立封口，且共享 root 被单侧覆盖，已废弃。
- `weld-preview` 肩部实拍 0；`weld-check` 蒙皮 1（4 个腋下法线错误），图形、比例 0；过渡区平滑后 `weld-fit` 四专项均 0。`weld-play`、`weld-render` 划船分别退出 1（各 110 项失败），另有离泊 124 和钓鱼实拍 1，其余入口 0。`weld-seat-probe` 临时探针缩进错误，进程 0 但 runner 1，不算通过；`weld-seat-location` 退出 1，定位后髋折弯进入座板。收拢髋后侧后复测，无阈值调整。探针已移除。`body35-fishing-detail` 退出 1，右掌最大深入约 19.8 mm，修复见上。
- **未通过：** `20261215-142649-body35-skiff-e9ddf6` 的 minimal-skiff 在泊位运动提示与离船判断失败，后续航行断言连锁失败，退出 124（runner 1）。工程外 R34 对照首次因缺 Git 元数据未启动；补充仓库元数据后 `20261215-142456-r34-skiff-baseline-239936` 也在相同两处先失败并退出 124。未改航行逻辑，不把专项划船通过等同于完整离泊流程通过。
- 未跑手机真机、手柄、全部外观组合或单独的攀爬全流程；未代替用户美术确认。
