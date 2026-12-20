# 梦境细拆图层、剪纸横向挪入与猫台词

SEA-ONBOARDING-R22、R23、R24。两格剪纸梦境由 Nano Banana 3 各拆一次（共 2 次任务、不额外派发），每格 6 个对齐透明图层；`dream_paper.gd` 改为剪纸横向挪入、仅可动物件持续运动与关键剧情脉冲；`dream_art.gd` / `homecoming.gd` 把狗改为猫并新增醒来两句台词。

## 拆图与素材

- 模型 `gemini-nano-banana-3`，`--layer-decomposition true --layer-max-images 6 --thinking-level high --aspect-ratio 16:9 --image-size 2K`。工程外输入 `sea-work/dream-cut-1217/panel-office.png`、`panel-farm.png`（取自 `last_ferry.png` 两格），输出 `office-nb/`、`farm-nb/`（2720×1530，6 层）。
- usage：办公室 totalTokenCount 16632（thoughts 5024），农场 totalTokenCount 22408（thoughts 10830）。
- 办公室 6 层：底景墙+窗景+搁板 / 雨丝 / 木桌面与纸堆杯电脑书 / 熟睡旅人+椅背 / 橙色台灯与纸云暖光 / 带红蜡封信封。
- 农场 6 层：天空+太阳云 / 草坡农田农舍风车塔身栅栏树奶牛 / 风车四叶轮 / 前景生菜草雏菊 / 蜷睡橘猫（替换原睡狗）/ 带红蜡封信封。
- 运行时缩放到 2048×1152，透明层按 alpha>6 裁边（pad 2 px）并记录面板偏移，保存为 `godot/assets/textures/onboarding/last_ferry_{office,farm}_*.png` 12 张；`.import` 与导入缓存经隔离 `--import-assets` 批次生成。旧 `last_ferry.png`、`last_ferry_layers.png` 保留不删。
- 资产 manifest：`assets/registry/manifests/sea-ui-homecoming-001.json` 升 v004，列 12 层 sha256/bytes/size_px；UI 分账本 `SEA-UI-HOMECOMING-001` 同步 v004、验证文档指向本文；商业授权仍未核验（pending）。

### 运行时图层指纹

| 文件 | 尺寸 | 偏移 | 面板用途 |
|---|---|---|---|
| `last_ferry_office_bg.png` | 2048×1152 | (0,0) | 底景墙+窗+搁板 |
| `last_ferry_office_rain.png` | 1020×579 | (32,0) | 雨丝 |
| `last_ferry_office_desk.png` | 2048×562 | (0,590) | 桌面与杂物 |
| `last_ferry_office_sleeper.png` | 1232×637 | (367,268) | 熟睡旅人 |
| `last_ferry_office_lamp.png` | 975×759 | (935,106) | 台灯与暖光 |
| `last_ferry_office_envelope.png` | 615×314 | (1162,739) | 办公室信封 |
| `last_ferry_farm_bg.png` | 2048×1152 | (0,0) | 天空与太阳云 |
| `last_ferry_farm_land.png` | 2048×832 | (0,320) | 草坡/农舍/塔身 |
| `last_ferry_farm_windmill.png` | 248×230 | (482,232) | 风车叶轮 |
| `last_ferry_farm_foreground.png` | 2048×445 | (0,707) | 前景花草 |
| `last_ferry_farm_cat.png` | 246×148 | (1236,697) | 蜷睡橘猫 |
| `last_ferry_farm_envelope.png` | 538×334 | (564,777) | 农场信封 |

## 运行时表现

- `dream_paper.gd`：`_layer_offset` 让第 1–5 层从左右交替方向横向缓出挪入（宽层 360 px、窄层 190 px、信封 150 px；单层 0.58 s、层间 0.11 s），全程 alpha=1、无渐隐、无纵向位移；背景与桌子/地面/塔身等锚点静止。持续运动只保留可动物件：办公室雨层+窗内细雨、旅人呼吸、台灯暖光/灯罩微摆、信封轻浮；农场云层轻移、太阳光束、风车叶旋转、前景微风、橘猫呼吸/尾巴/zzz、信封轻浮。桌子下沿与农场左侧锚点像素不动。
- 关键剧情脉冲：`dream_art.gd` 的 `LINE_PULSES` 在对应行开始显示时写入 `_pulses`（开头时间→clock、家书正文→letter_body、睡猫→cat_notice、挤牛奶→milk、辞职→quit、点信→letter/open_letter/reveal、惊醒→cat_notice），驱动人物惊动、台灯亮闪、信封弹起、风车加速、橘猫跳起、光束变化。
- 信封命中：`dream_paper.hits_letter` 用办公室信封 alpha>0.35 判定并反向应用信封浮动/脉冲变换，`dream_art.letter_point()` 返回蜡封实时屏幕坐标；测试与录制均按该点点击。
- 台词：`dream_art.gd` 醒来页只显示「我有农场啦！」；家书改「良田八十亩，果树一百棵，另附睡猫一只。」，全文无「狗」；`homecoming.gd` 在 `wake` 点击后只躺床说话，起身走到 `walk`（下床迈步）时复用游戏内通用头顶气泡 `src/ui/speech_bubble.gd` 显示「我的猫呢？」2.2 s，随角色头顶走，进门口/合幕/恢复/跳过隐藏。
- 下床朝向：`wake` 进入时把角色朝向设为远离床体方向（朝床外侧坐起落地），不再面向床头背对镜头；站定后行走逻辑按路线自然转向（R25）。

## 验证

- 逻辑：`onboarding` 110/0，exit 0（`20261217-180646-dream-bubble-2-9413e0`）——含 12 图层加载、横向错峰偏移无渐隐、关键脉冲、信封 alpha 热区、醒来「我有农场啦！」/「我的猫呢？」与通用气泡文本。
- 实窗：`visual-avatar --visual` 146/0，exit 0（`20261217-180746-dream-final-visual-36d92e`，1600×900 真实渲染）——实拍办公室/农场局部运动区域（雨、旅人、台灯暖光、信封蜡封；云、光束、风车叶、猫、前景、信封）与静止锚点零变化，逐层滑入、信封点击与起床气泡；回看帧确认通用气泡带小尾巴、下床面向出口路线。
- 回归：`keyboard-entry` 47/0、`first-days` 193/0，exit 0（`20261217-180750-dream-reg-2-04b2ac`）。
- 录制：`visual-story-opening-video --visual` 34/0，exit 0（`20261217-181122-dream-film-cf3fbe`，Metal 实窗 1600×900，1581 帧，24 fps）；成片 `sea-work/dream-layers-1217/opening-dream-layers-20261217.mp4`（H.264 yuv420p 1280×720 24 fps，65.83 s，SHA-256 `ffc51ad785ad361e96927f29bab7f0ff2973954b24d7dbfabbbeaea668a17779`），完整解码通过，抽帧回看横向滑入、关键脉冲、猫台词与下床气泡。
- 中途修复：早期渐隐/上移入场按用户要求改为剪纸横向挪入，恢复背景静止；专用 PanelContainer 气泡按用户询问改为复用 `speech_bubble.gd`；醒来下床由背对床头改为面向出口路线。失败批次均留证在 `sea-work/verification/`。

## 2026-12-17 追加：整幅拼合慢移、信封画外进入与呼吸（R26）

按最新要求收束动画范围：不再逐层滑入、不再做雨/风车/台灯/光束/前景/猫跳等独立运动与关键行脉冲。

- 两格均用 6 层完整拼合（`VIEW_ZOOM 0.94`，无推近镜头）；各层按 `OFFICE_DEPTH = [0.55, 0.68, 0.86, 0.95, 1.05, 1.16]`、`FARM_DEPTH = [0.52, 0.78, 0.86, 1.12, 0.95, 1.16]` 随 24 秒周期水平慢移 ±52 px、轻微纵向漂移 ±10 px，前层位移大于后层形成层次感，画面不露面板边缘。
- 两格信封在画面开始后延迟 0.35 秒从画外滑入（1.6 秒平滑缓入缓出，附带少量倾角回正），落位后只随整幅平移；`envelope_progress` / `envelope_landed` / `envelope_on_stage` 与 `hits_letter`、`envelope_point` 共用同一变换。
- 熟睡旅人与橘猫只保留呼吸：以接触边为锚点的轻微纵向缩放（`SLEEPER_BREATH 0.016` / 周期 3.7 s；`CAT_BREATH 0.020` / 周期 3.0 s），并随本层平移。
- `dream_art.gd` 删除 `_pulses`、`PULSE_MAP`、`LINE_PULSES`、`pulse`、`pulse_age`；`capture_avatar.gd` 将静止锚点断言改为整幅慢移覆盖检查。少动态模式保持一次静态显示完整拼合与已落位信封。

## 2026-12-17 修正：办公室按原画重拼（R27）

用户反馈第一张（办公室）与原画不一致、台灯错位。原因：办公室六层来自 Nano Banana 重绘，构图与 v002 原画有偏差（人物放大、台灯与桌面位置改变）。

- 改为直接使用 v002 原画坐标拆分：`last_ferry_office_bg.png`（原画去信封、去熟睡旅人，信封区用 v003 本地修复补丁 `papercut-motion-1214/clean.png` 裁补），`last_ferry_office_sleeper.png`（原画旅人剪影，canvas 原点放置），`last_ferry_office_envelope.png`（v003 图集原画信封蜡封剪片，落点 1112,704）；脚本见 `sea-work/dream-fix-1217/make_office_layers.py` 与 `install_office.py`。
- `dream_paper.gd` 办公室只绘三层：底景（深度 0.62）、旅人（0.96 + 慢呼吸）、信封（1.14 + 从画外滑入）；蜡封 `SEAL` 改为 (1457,885)，`ENVELOPE_CENTER` 改为 (1467,893)，`OFFICE_DEPTH = [0.62,0.96,1.14]`。旧重绘 `last_ferry_office_{rain,desk,lamp}.png` 不再引用。
- 叠合对照原画：整体平均差 <0.5/255，信封区平均差约 2/255，台灯、桌面、书本、窗景与原画位置完全一致。未新增 Nano Banana 调用（仍为 2 次）。
- 农场维持 6 层 Nano Banana 分层（与原画构图一致，猫为蜷睡橘猫替换）。
- 复验（R27）：`onboarding` 105/0，exit 0（`20261217-205514-dream-rebuild-3-59c481`）；`visual-avatar --visual` 146/0，exit 0（`20261217-205550-dream-rebuild-visual-2ae320`，实拍 `avatar-read-office.png` 与原画对照一致）；`visual-story-opening-video --visual` 34/0，exit 0（`20261217-205919-dream-rebuild-film-b767c6`），成片 `sea-work/dream-rebuild-1217/opening-dream-layers-rebuild-20261217.mp4`（SHA-256 `396e0bb6a68bbfcfa12636da496ec1aed9caea2f775cb620e044ce70a7ec7d33`），解码通过并抽帧回看。

## 2026-12-17 追加：第一页/第二页动画细化（R28）

- 第一页办公室：底图只做 ±18/±3 px 极轻微漂移；旅人拆为身体（固定）与头（绕颈肩 ±0.8° 轻微点头 + 1.6 px 起伏，周期 3.7 s）；台灯暖光与灯泡亮度周期忽明忽暗（约 0.45–1.0）；程序生成 30 条窗内细雨持续下落；左右两株绿植绕根 ±2° 轻摆（周期 4.6 s）；两扇原熄灭远窗在约 0.7 s、1.9 s 依次亮起暖光。新增 `last_ferry_office_{body,head,leaf_left,leaf_right}.png`（原画本地提取）。
- 第二页农场：六层按 `FARM_PHASE` 错峰慢移；云层从天空层拆出 (`last_ferry_farm_clouds.png`)，以 0.30 速度循环横向漂移，明显快于其它层；风车叶轮 `seconds*0.62` 持续旋转；橘猫呼吸；信封从画外滑入。
- 验证：`onboarding` 115/0，`visual-avatar --visual` 146/0 exit 0，`keyboard-entry` 47/0、`first-days` 193/0，`visual-story-opening-video --visual` 34/0；成片 `sea-work/dream-r28-1217/opening-dream-r28-20261217.mp4`（SHA-256 `2d47589a97a86cbf4f6dd9c7ceb003304aa732922f247a9c332a87120fb44184`）。

## 2026-12-17 追加：农场云层拆净/不闪回与创角舞台地面纹样（R29）

- 农场 `last_ferry_farm_clouds.png` 重做为只含顶部中段一块独立浮云（原画 `farm_0_sky` 提取，边缘柔和），`last_ferry_farm_bg.png` 为移除该云及其投影后的干净天空底（太阳圆盘与所有黄色光芒保留在静止底图中）；`dream_paper.gd` 的农场云改用 9 秒周期 `sin` 往返摆动（±110 px + 轻微上下 5 px）替代 `fposmod` 回卷与三份平铺，并取消天空底层 FARM_DRIFT（改为向量 0），确保太阳不会随云移动；其余层深度微调保持在视差边距内。`onboarding` 断言改为云漂移无跳变、太阳不在移动云层、天空底座静止。
- 首次创建舞台 `creation_stage.gd`：`BackdropFloor` 从纯色 `StandardMaterial3D` 改为与墙面同一 `creation_stage_backdrop.gdshader`，共用图标图集与底色/纹样色，按世界尺寸换算地面 `icon_grid`，`_process` 同步 `motion_time`；`capture_avatar_stage.gd` 增加地面材质校验。
- 验证：`onboarding` 118/0；`visual-avatar-stage --visual` 16/0；`visual-avatar --visual` 147/0（含“sun and rays stay fixed while clouds move”）；`visual-story-opening-video --visual` 34/0，成片 `sea-work/dream-r29-1217/opening-dream-r29-20261217.mp4`（SHA-256 `53c3f8f95dad84814c2172b070de3e0521699421d817bb958df9d164f61fad08`）。

## 2026-12-18 追加：起床后的近距跟随镜头（R30）

- `homecoming.gd` 新增 `ROOM_FOLLOW_RATIO := 0.52` 与 `_begin_room_follow()`：在 `rise`（点击「去门口看看」开始坐起下床）时把相机从房间常规环绕机位切到近距跟随机位——沿用房间 `camera_pose().dir`、距离乘以 0.52、`orbit_only=false`、恢复 `process_mode` 并 `restore_follow(_player)`，随后跟随旅人从床边走到玄关推门；到 `closing` 合幕时把相机 `process_mode` 设回 DISABLED，交还门口/门外脚本机位。床上文字页仍为常规室内机位。
- 验证：`onboarding` 120/0，`visual-avatar --visual` 147/0，`visual-story-opening-video --visual` 34/0；成片 `sea-work/room-follow-1218/opening-room-follow-20261218.mp4`（SHA-256 `c589e0a7e266074f699c68885610ee77fb733f178567c25b839cb1a36f925aed`）。
