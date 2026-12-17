# SEA-ONBOARDING · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-onboarding) · [功能设计](spec.md)

```json
{
  "feature_id": "SEA-ONBOARDING",
  "status": "implemented",
  "owner": "ArrivalFlow / 注入场景端口",
  "code_paths": [
    "godot/src/onboarding"
  ],
  "verification": [
    "onboarding",
    "keyboard-entry",
    "first-days",
    "visual-avatar",
    "visual-formal-surface-handoff"
  ]
}
```

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ONBOARDING-R01 | 真实主泊位安全地面站立，不创建第二玩法人物 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R02 | arriving/editing/leaving独立流程，防重入，镜头推近与恢复 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R03 | 锁世界/镜头输入、HUD、时间、经营与自动保存，水面保留 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R04 | 姓名→外观→旅人证，返回保留，首创Esc不能跳过 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R05 | 首次保存含码头站位与档案，失败保持创建可重试 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R06 | 完成档案冷启动继续、旧缺档案迁移、未完成进入创建 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R07 | 确认重置后创建，旧姓名/形象随归档保存 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R08 | 注入泊位与相机端口；目录不访问Main/Economy全局 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R09 | 结束/取消释放临时界面、镜头，恢复各层显示/处理状态 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-ONBOARDING-R10 | 23项开场专项、37项真实输入与三分辨率，当前回归和未执行项分列 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |

| SEA-ONBOARDING-R11 | 新局安全甲板朝向小屋，肖像镜头以阳光房为背景；完成后平滑回正并显示三句独白。台词首击补全、次击推进，阻止误触世界/镜头，不叠加欢迎通知或视野百分比；三分辨率真实输入与截图验收 | `godot/tests/test_onboarding.gd`、`godot/tools/capture_avatar.gd`；本轮证据见下 |

## 2026-11-04 · 新旅程体验深化

- 首创位置为主泊位内侧开放甲板 `(3.15, landing_y, 11.2)`；角色根朝向小屋 `PI`，不朝船。编辑时仅 BodyPivot 转向肖像镜头，离开用 0.6 秒回正，不改变世界根朝向。
- 标题保留真实场景，新增克制副标题、悬停颜色/提示位移与 0.45 秒淡出；姓名、穿搭、旅人证按步骤呈现，不重复现有玩法系统。
- 肖像采用小屋背景、左人物右档案；全身/面部/旅人证镜头平滑切换；日常跟随机位保留，不强改存量玩家偏好。
- 开场独白依次说明屋顶落脚处、随身种子/瓶盖、屋前培养箱；支持按钮及空格/回车。叙事期间阻止世界点击、镜头和背包键；既有体力见底单句提示保留原非叙事行为。
- 旧标题专项原先默认新存档也能 1.9 秒直接进入玩法，与不可跳过捏人冲突；现明确使用已完成角色夹具验证续玩，首创由 onboarding 和真实输入专项覆盖。
- 最终验收共21个独立入口、5675项断言，接受项全部exit 0、0失败；这不是一次全项目全绿运行，按下列当前证据分组记录，失败/超时保留在原目录。测试始终由隔离入口创建新用户目录，没有改动真实玩家存档。

| 当前证据目录（均位于 `D:/projects/sea-work/verification/`） | 接受入口与断言 |
|---|---|
| `20261104-134436-onboarding-r9-final-879d3b` | avatar-graphic 389、visual-avatar-graphic 458、visual-avatar-shoulders 31、avatar-skinning 80、visual-avatar-skinning 92、avatar-proportions 10、visual-avatar-proportions 13；不接受该目录密集专项124超时作为通过 |
| `20261104-142602-onboarding-r10-dense-2afffc` | avatar-customization 3559；600秒预算完成，exit0；实际身体/六动作/密集获物网格净空 |
| `20261104-142602-onboarding-r10-flow-0dd4f6` | avatar 192、avatar-restart 8、energy 37、character-motor 42、actor-presentation 31、harvest-receive 80；本目录onboarding/title-screen失败已由r11替代，不计为通过 |
| `20261104-151119-onboarding-r11-accepted-c93b3b` | onboarding 38、title-screen 29、visual-avatar 49；新建/续玩、打字机两次输入语义、台词模态、平滑转身、取消朝向；三分辨率真实渲染 |
| `20261104-151730-onboarding-r11-ui-regression-5b28ba` | visual-avatar-customization 368、title-clock-seed（写入标记）、visual-title-screen-day 28、minimum-loop 141；最终源码一致性已核对 |

- 本轮自我目视：标题、姓名、发型/面部、旅人证、日常小屋朝向、台词三分辨率、肩部三视图均已检查。`avatar-09-dialogue-*.png` 证明台词可完整阅读，底部不再被视野百分比覆盖。
- r10转身检查曾受角度wrap和headless帧间隔影响；改为实际Tween确定性推进采样后r11通过，不放宽角度插值条件。
- 全局门禁保留7项非本轮来源问题：SEA-WORLD账本缺JSON头、SEA-SCENE-ORF-ASSEMBLY源哈希、其来源索引不一致、zones运行哈希、ocean_sky运行哈希、zones内容ID漂移、派生feature_index陈旧。`--sync`因上述问题拒绝写入，未手改派生索引绕过检查。架构17服务门禁与差异格式检查通过。
- 更早的 r8 手工日志与 r9 密集专项 180 秒超时不作为最终通过证据；原生世界资源仍有既存 Unicode 节点名称/导航体素精度警告，不等同本轮零警告。

## 维护入口

唯一详细规则以本目录spec.md为准。代码通过已登记目录和公开端口接入，新增内容保留稳定ID；变更后执行本页verification入口，再同步主文档。

## 未执行项

设备/触摸/手柄/真实断电与发行包未验；已按用户要求完成自行比例和画面验收。未来DIY绘图不在本次端口预留实现内。未修改用户实际存档。

## 2026-12-13 · 一封不会兑现的继承信

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-ONBOARDING-R12 | `ArrivalFlow` 在首次提交后创建 `Homecoming`。梦境与推门由 `DreamArt` 绘制，门后为真实海面、当前角色与共用对白。船票动机、定制姓名、短暂停顿、欢呼及整句原文已核验。 | `onboarding`、`visual-avatar` |
| SEA-ONBOARDING-R13 | 键鼠推进、重复键拦截、关动效与 Esc 跳过均走同一收尾。标题暂停覆盖演出和对白，模拟读信一分钟不扣日历；第二页起恢复日常构图。 | `keyboard-entry`、`first-days`、`visual-formal-surface-handoff` |
| SEA-ONBOARDING-R14 | 首次保存有 story 检查点；手动加载和启动加载可重播梦境。看完与跳过进入 life，普通换装不触发，完成旧档和重置归档分流。 | `first-days`、`avatar-restart`、`onboarding` |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-14 · 从梦醒到看见海

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-ONBOARDING-R15 | `DreamArt` 分区取样 `last_ferry.png`，避开纸缝，动态排旅人姓名与拆信入口。 | `onboarding` 58/0、`visual-avatar` 75/0；[记录](../../development/2026-12-14_morning.md) |
| SEA-ONBOARDING-R16 | `ArrivalFlow` 注入房间、木屋、鸟群及落脚命令；`Homecoming` 在全白下交接，镜头按 3.65 / 3.50 / 3.35 / 1.35 秒停留，第二页回跟随。少动态静帧；中途不计时、不写入室内过渡态。 | `first-days` 97/0、`keyboard-entry` 44/0、`visual-formal-surface-handoff` 64/0；[记录](../../development/2026-12-14_morning.md) |

## 2026-12-14 · 动态剪纸、逐字来信与背影开镜

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-ONBOARDING-R15 | `DreamPaper` 在 v002 无字母图上叠加 v003 本地拆出的补底和纸片。雨只落在窗内，信封热区随蜡封浮动，纸云分两层、风车绕轴；取景停稳后仍可见五处独立运动。 | `visual-avatar` 138/0；五个局部与两个静止区对照、三档实窗。 |
| SEA-ONBOARDING-R16 | 替代早版白光。床边转身，实走到门前并推门，沿用黑色圆幕。全黑才交接，展开至绕屋 9.65 秒连续取景，随后海面、飞鸟、反应和三页对白。少动态、无路、受阻与 Esc 均能交还控制。 | `first-days` 185/0、`visual-formal-surface-handoff` 67/0。 |
| SEA-ONBOARDING-R17 | `DreamArt` 按字素排时间和心声、署名家书及床边船票，标点换行留停顿。文字未完时点信封、按钮或按回车、空格仅补全文字，不改纸景时钟；全文后再按才推进。忽略长按，少动态即时全文。 | `onboarding` 81/0、`keyboard-entry` 47/0；含组合重音、小键盘、真实鼠标和补字不迈步。 |

[实测记录](../../development/2026-12-14_papercut.md)含低云首次失败、修正后连续实拍与正式交接。


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-ONBOARDING-R18 | 按初次进入当日及已有信件去重；已带泥不重复催找，已扩屋不再发扩屋信。 | `first-days`, `tide-post` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-ONBOARDING",
  "from_status": "implemented",
  "status": "implemented",
  "verification": [
    "first-days",
    "tide-post"
  ]
}
```

## 2026-12-17 · 自家卧室醒来

SEA-ONBOARDING-R16 更新。仅在卧室内沿用日常房间机位。按玩家当前床位与朝向仰卧、坐起、下床，再沿可走路径推门。圆幕闭合后恢复原门外分镜及对白。[实录与验证](../../development/2026-12-17_homecoming.md)

<a id="porch-sliding-glass"></a>
## 2026-12-17 · 玄关推拉门开场

承接 SEA-ONBOARDING-R19（取代 R16 中半透明门扇与旧平开门描述）。

| 对应设计条款 | 本版实施与边界 | 验证 |
|---|---|---|
| SEA-ONBOARDING-R19 | `homecoming.gd` 保留床上仰卧、坐起下床与日常室内机位；`room_controller.gd` 选路到玄关前端，`DoorLeaf` 驱动 `room_porch.gd` 两扇玻璃推拉门滑开；`test_onboarding.gd` 改用 `LeftSliding`/`RightSliding` 检测；`test_first_days.gd` 接受 wake→rise/walk 节拍。 | `onboarding` 84/0 exit 0（`porch-final-2`）、`first-days` 193/0 exit 0、`keyboard-entry` 47/0 exit 0、`room` 777/0；实窗 `visual-story-opening-video` 34/0 exit 0（`porch-film-final`）。[实录与验收视频](../../development/2026-12-17_porch.md) |

未另跑 `visual-avatar` 全套换装截图；`b2-bedside` 为既有旧接口超时，不计通过。旧片与旧账保留不改。

## 2026-12-17 · 角色创建独立舞台

| 对应设计条款 | 本版实施与边界 | 验证 |
|---|---|---|
| SEA-ONBOARDING-R20 | 首次创建时由 `avatar_session.gd` 挂载独立 `creation_stage.gd`：珊瑚橙纯色背景平面、金黄手绘图标暗纹平铺缓慢漂移/呼吸（`creation_stage_backdrop.gdshader`），独立环境与灯光；`main.gd` 通过注入端口暂时隐藏实时世界节点并恢复；编辑器首建提示改为登岸留影。既有旅人改衣、存档与真实世界不动。 | `visual-avatar-stage` 15/0 实窗、`onboarding` 84/0、`first-days` 193/0、`keyboard-entry` 47/0、`avatar` 185/0、`visual-formal-surface-handoff` 67/0 均退出 0；旧开场录制另见新版视频。 |

## 2026-12-17 · 进入游戏与完成创建统一黑幕圆幕

| 对应设计条款 | 本版实施与边界 | 验证 |
|---|---|---|
| SEA-ONBOARDING-R21 | `sleep_curtain.gd` 层级升至 120 覆盖标题/对白/编辑界面；`start_screen.gd` 点击不再淡出，立刻触发进入；`main.gd._enter_game` 统一 `cover_blank → 切换标题/创建/开场 → uncover_blank`，新档创建在圆幕全开后 `avatar_flow.reveal_editor()`；`avatar_session.gd` 完成首建先合幕再清舞台、恢复原相机并在全黑中 `finished.emit`，展开期间暂停开场纸页计时；`arrival_flow.gd` 新增 `reveal_editor` 与圆幕期间 story 计时保持。既有旅人改衣取消/保存仍走原保持实时世界的路径，不改既有玩法、存档、任务、地图与场景。 | `iris-final-reg`：onboarding 85/0、first-days 193/0、keyboard-entry 47/0、avatar 185/0、avatar-restart 8/0、title-screen 39/0、sleep-cycle 46/0；`visual-title-screen-day/night/dawn` 各 29/0；`iris-titles-2` title-screen 39/0 + 三档 29/0；`iris-visual` visual-avatar-stage 15/0、visual-formal-surface-handoff 67/0、visual-avatar 141/0；`iris-film` visual-story-opening-video 34/0，全片见 [验收视频](../../development/2026-12-17_iris_transition.md)。 |
