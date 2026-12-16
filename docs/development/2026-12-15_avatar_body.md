# SEA-AVATAR-R34 · 肩袖、掌腕和踝足随体型衔接

[角色设计](../features/avatar/spec.md) · [功能账本](../features/avatar/ledger.md)

在 v008 的程序网格上修改。保留 21 骨、四条独立闭合四肢、九个捏人参数、四种轮廓、装备路径、存档与胶囊。不是整身合并成单网格。袖山内侧向颈部延伸，每臂的 Skin 以当前肩点和静息角重新绑定 root，在肩部向上臂渐变。上胸、背带查询用同一肩宽曲线，条纹上衣改为纯色肩部。衣身和裤腰共用封口环面及布料光照。腿根加宽、后侧收薄，保留座板净空。

掌心和鞋楦在各自绑定空间分别承接 68% / 50% 的粗细变化，握点不缩放。鞋底增加落地环，蹬水时 Foot 和脚蹼同转，脚跟转动的位移不再拉伸小腿。每肢 722 顶点、1440 三角、4 权重槽。`art_source/characters/avatar/v002/rig_contract.json` 是早期快照，当前计数见本轮 `avatar-skinning-contract.json`。

## 本轮隔离验证

使用 `GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py`，实拍另加 `--visual`。目录相对 `../sea-work/verification/`；每批有 `report.json` 和分项日志，截图在对应 `project/outputs/`。下表数字为检查数，最终各项均 0 失败、子进程及批次退出码 0，预期故障与非预期错误均为空。

| 批次 | 入口与实测 |
|---|---|
| `20261214-233951-body-before-f47670` | 修前实拍：visual-avatar-skinning 102、visual-avatar-shoulders 31。旧测试通过不代表接缝自然。 |
| `20261215-001641-body-geometry-286ad7` | 无头：avatar-skinning 416、avatar-graphic 389、avatar-proportions 10、avatar-customization 3614。 |
| `20261215-001712-body-integration-8df75b` | 无头：avatar 185、avatar-restart 8、npc-appearance 2469、rowing-fit 102175、harvest-receive 139、shore-stride 76、dive-control 490。 |
| `20261215-001712-body-render-9360dc` | 真实渲染：visual-avatar-skinning 430、visual-avatar-shoulders 31、visual-avatar-customization 354、visual-shore-stride 83、visual-rowing-fit 102175、visual-diver-touch 56。 |

同机位对照 `avatar-shoulders-fat-front.png`、`avatar-shoulders-fit.png`、`avatar-skin-{palm,shoe}.png`；另看 `avatar-shoulders-actions.png`、`avatar-skin-action-swimming.png`、`stride-07-cheer.png`、`rowing-fit-side.png`。前后裁图见 `../sea-work/avatar-body-1214/{before,after}.png`。袖山保留服装缝线，背心与内袖仍为双色。行走样本显式给定非零速度。收获双掌环中心与挂点差均打印为 0.00000 m；划船九组体型最大握点偏差 1.15 mm、座板穿入顶点 0；三档腿长播种和浇水最大鞋底偏差 10.68 mm。

## 中间失败与边界

初次未设 GODOT 退出 2，未执行引擎；body-fit1 因查询残留 chain 引用编译失败后手动停止，无正常退出码，改为读 UV2；body-fit2 退出 0。body-stress 退出 1，划船 960 个检查失败，修薄大腿后侧后 body-seat 退出 0。body-shape、body-views 退出 0，但实拍发现鞋和脚蹼使用不同转轴；共用 Foot 后 body-final 退出 1（28 个脚跟轮廓自交检查失败），改为按腿长而非脚标记 Y 缩放小腿，按上表全量复测本专项。未放宽旧阈值。保留导航体素取整、UI 锚点和空 2D MSAA 警告。未测移动端、手柄、所有服饰排列和全工程运行套件；未获用户美术签收。

## 资产依据

仅按 characters 路由更新下列原 ID；以隔离修前、修后副本核对 5 个改动源。AVATAR 和 SHAPE 的历史清单分别停在 v007、v004，主账本为 v008、v005，按实存版本保留历史；未刷新其他依赖。没有新外部资产。

| 资产 | 当前制作源 SHA-256 |
|---|---|
| SEA-CHAR-AVATAR-001 v009 | `e6988fc89f3b58b75cec6d6539f88ae5a86c0e4afeecf40949a04391523c7d6c` |
| SEA-CHAR-RIG-001 v009 | `d4e3347c39741f33ed523af6bf955addd3b291c45b8e44f5f51025b7ad97caea` |
| SEA-CHAR-SHAPE-001 v006 | `8c7d5c3e4d936260e2e597350e800878c26b517fe58b3fdadaa3e21dddb4988d` |
