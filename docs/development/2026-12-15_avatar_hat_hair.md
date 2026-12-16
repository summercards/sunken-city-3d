# 2026-12-15 · 戴帽时切换专属发型

[SEA-AVATAR-R36](../features/avatar/spec.md) · [功能账本](../features/avatar/ledger.md)

## 表现和数据

旧逻辑只在帽檐高度裁掉普通头发的上半段，下面的双发髻仍会向两侧伸出。现在 `avatar_hair.gd` 先按帽型选专属造型，不再实例化普通发型或它的发带、发结。`avatar_hair.gdshader` 仅服务普通发型的贴颅和染色，删除高度裁切。七个 GLB、落座和贴颅算法未改。

| 帽型 | 戴帽时显示 | 轮廓 |
| --- | --- | --- |
| fedora | hat_side_part | 侧分短发，斜向发流、短鬓角 |
| bucket | hat_bob | 波波头，较长鬓发与外扩的后发 |
| beanie | hat_crop | 微卷短发，短刘海、短后发 |

三种发型按头部椭球和真实 `Brim` 下缘生成，发根藏进帽檐；针织帽帽身收进翻边。发型与帽子作为一套切换，不把帽子和头发焊成同一个材质。`AvatarHead/Hair` 与 `AvatarHat` 同步头宽和头围，保留居民帽饰挂点。每种帽型缓存一张发网格，发色与帽色分别取当前角色配色。报告 `style` 是屏幕上的发型，`saved_style` 是解析后的普通发型。帽发 ID 不进档案和普通发型目录。编辑器在随身、发型页提示摘帽后显示普通选择。

`Character` 切换潜水时只重建头发，不重建整个人。下潜隐藏帽子并恢复普通头发，水下重新应用外观保持隐藏，上浮恢复帽发。摘帽后仍按原档案读取普通发型、发饰与三项捏发。没有修改普通发型的独立刘海能力、角色碰撞、骨架、场景摆位或存档格式。

## 验证记录

全部由 `scripts/run_verification.py` 在隔离工程执行。目录相对 `sea-work/verification/`，每批保留 `report.json` 和逐项日志。计数为检查数/失败数。

| 批次 | 入口、退出码和处置 |
| --- | --- |
| `20261215-154830-hat36-fit-a5418e` | 真实渲染 visual-avatar-customization 370/0，引擎退出 0 但针织帽漏命名 Brim，空节点访问，runner 退出 1，不算通过。补齐翻边命名，移除帽身重复命名。 |
| `20261215-155655-hat36-knit-bfc91f` | 真实渲染 visual-avatar-customization 370/0，退出 0。核对正侧背及银发俯视。 |
| `20261215-155918-hat36-shapes-3bd7d5` | avatar-customization 3921/0、avatar-graphic 389/0，均退出 0。包含 3 帽 × 7 裸发 × 2 极值，实测顶点一致性、帽檐半径、眼颅净空、双色、摘帽、潜水重建、带帽整档读回、收获净空。 |
| `20261215-155957-hat36-play-a464f7` | avatar 185/0、avatar-restart 8/0、npc-integration 958/0、dive-control 490/0、harvest-receive 139/0，各退出 0。npc-appearance 2476/15 退出 1，整批退出 1：5 位戴帽居民的 3 个普通捏发参数旧断言要求改变戴帽外观。 |
| `20261215-160106-hat36-npc-4fbf8b` | npc-appearance 2491/0，退出 0。上述 15 项分别改验戴帽时真实网格签名不变、摘帽后确实变化；其它参数沿用原断言。 |
| `20261215-160011-hat36-render-4aae81` | 最终真实渲染 visual-avatar-customization 379/0、visual-npc-appearance 241 PNG 零失败、visual-diver-touch 56/0，均退出 0。三档窗口实点礼帽、发型页和摘帽，核对提示及恢复双丸子与发结。 |

最终渲染目录 `project/outputs/`：`avatar-customization-hat-clearance.png`（正侧背）、`avatar-customization-hat-overhead.png`（深色帽与银发，约 50° 俯角）、`avatar-customization-ui-hat-1280.png`、`npc-appearance-group-front.png`、`avatar-customization-dive-mask.png`。对比图 `sea-work/hat36/hat-comparison.png` 左列取自 `20261215-142424-body35-render-0a2538` 同一双丸子极值，右两列为本次实拍。

预期故障：无。上表两次失败均已单列并复验；通过项无非预期错误。仍有导航半径取整等引擎警告。未执行手机真机、手柄、全配色排列、原截图所在场景逐像素对照或全项目回归。

## 资产

按 `ledger_index.json` 维护 SEA-CHAR-HAIR-001 v008（旧分账 v006、清单 v007 主源相同，分别保留历史）、SEA-CHAR-AVATAR-001 v011、SEA-UI-AVATAR-001 v006。SEA-CHAR-RIG-001 只更新 Character 消费脚本指纹，R35 身体主源、版本与证据不变。只登记与改前快照、实测工程逐字节核对过的变更。
