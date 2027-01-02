# 圆形家园 · 八阶段实机与源文件验收

2026-12-27 · [牧场规则](../features/ranch/spec.md) · [分期与地面](../systems/sea_paradise.md) · [资产索引](../generated/home_assets.md)

[带章节的实机视频](../../sea-work/round_home/v001/game/RoundHome.mp4) · [Blender 装配动画](../../sea-work/round_home/v001/Assembly.mp4) · [源母版](../../art_source/scenes/round_home/v001/round_home.blend) · [分期总览](../../sea-work/round_home/v001/game/Stages.jpg)

## 空间与阶段

正式装配 SEA-SCENE-ORF7-ASSEMBLY v015，圆楼套件 v001。参考上一轮 rooted 八张图和根系剖面，摘要见 component_plan.json。保持 main.tscn 手摆变换、八个独立修缮区及初始上岸位置。海面只露一层，二十层沉水玻璃幕墙共用同一网格，不提供碰撞、泊位或潜水室内。原七层方楼退出主装配。

在 Models 局部空间，楼体半径 17.4，圆心沿 Z 后退 10.53。新后廊与旧铺地在 Z 为 −6.87 处衔接，主铺地标高 10.2。用原来的前部矩形露台和支柱衔接圆楼，正面仍有直边。现有小屋、生产温室、水塔、宠物鸟屋及交互点沿用原布局。后场圆顶花房、集雨设施和风机是景观，随对应修复出现，不重复结算生产。下层与前檐保留水渍、苔痕和封窗。天台前右的折返梯先向左上，转台后向右上。左侧猫台连到临海低台，没有第二个泊位。

| 展示阶段 | 观察点 | Blender 定格 |
|---|---|---|
| S0 | 废墟、空骨架、前梯可达 | 39 |
| S1 | 收拾残骸，铺砖留出旧土 | 81 |
| S2 | 缺砖处隔夜冒芽 | 123 |
| S3 | 小满护苗后露台木梯伸到海边 | 165 |
| S4 | 漂流猫住进猫窝 | 207 |
| S5 | 白海鸟入住中杈 | 249 |
| S6 | 雏鸟探头，高处出现燕子 | 291 |
| S7 | 低枝金雀、夜灯、外墙花藤 | 333 |

实际修缮可任意顺序。中央地块隔夜单独发芽，园艺五期继续用小满的五次寄件。存档不增加 S0–S7 字段。缺口维持原有承重，根颈在一块铺砖内，侧根在砖下铺开。Blender 前区、动物和设施用于分期示意。游戏保留原前场可操作组件和动态树、鸟、猫。概念中的海豹只出现在 Blender，实机按现行设计留出上岸空间。

## 复验与边界

- 独立 Blender 5.3 后台进程制作，未写入用户打开的四合院。51 个源件含临时和替换件。图集为 Nano Banana 3 材质小样，1024 平方像素，四行四列。颜色用 sRGB，切线法线、粗糙度和金属度用 Non-Color，四图按相对路径同包。参考与纹理商业授权待复核。
- 母版保存后独立重开。01–03 组 61 个常驻网格含水下重复楼层，全部运动，末帧无缺件，显隐一致，UV 留边与四图检查通过。最后运动帧 329，片尾 336。00 组管理早期临时件，另逐期对照全部可见件、展示副本和安装矩阵。51 个单件包重新加载检查。完工源场景共 147097 多边形、246964 三角形，含水下重复件。07 组分离 566 件代理，含修缮过渡态和定位标记。
- 工程 30 fps，装配视频按原速播放并延长末帧一秒。只拍海面主件，水下层另附侧视。修过早期镜头裁掉码头边角的问题，复查 12 帧总览。贴图与斜光样张、根系剖面、线框代理和门梯另附。未逐像素检测所有视角的闪面。
- 正式工程通过隔离入口测试。20261227-181934-round-home-final-c2c93e 运行 round-home 547、rooftop-ranch 1449、rooftop-ranch-safety 659、formal-facility-berths 106、grove-deck 94、grove-season 193、canopy 436、ranch-life 88、season-festivals 1310、water-layer 2171，共 7053 项，十组退出码均为 0。无预期失败。首次发现圆柱船阻在北侧漏挡，改为十二段凸体，49 个方向重测。海岸白沫改为按模型水线定位。后方沿高差留护栏，导航绕过固定设施。
- 真实 Metal Forward+ 录制 20261227-181555-rhome-film-191ebe，visual-round-home 181 项通过，退出 0。1280×720，24 fps，2303 帧，无声。脚本准备了材料并加速跨日及修缮，实际总装、寄件、读档、胶囊通行和撞栏在 Main 中执行。00:41 后看成树与背面，01:02 从初始档登楼返回，01:21 走过接缝。原片与预览版已完整解码并抽帧回看。
- 另有导航半径取整和界面锚点警告。后廊花草可能挡住脚部，远海局部可见细白线。未实测低端机、风暴、连续自然日长玩及既有小屋所有门角。固定设施不涉及可搬移整屋围地或拆除。
- 52 处摆位和架构检查通过。未替其他工作更新快捷建造、拆除、钓鱼、潜水四张图标的来源摘要。仓库外历史证据由检查器列为未核验。

## 重现

从仓库根以 Blender 后台模式运行 tools/blender/round_home/build.py。默认生成母版，在隔离副本使用，避免覆盖手改。加参数 -- runtime 可输出供 round-home-bake 使用的模型及分期表。将 maps 放到同一导出目录并设置 ROUND_HOME_SOURCE 指向该目录。正式版仅使用从隔离输出审核后取出的 Envelope.scn 与 SubmergedLevels.scn。reopen.py 对已保存母版检查八个阶段并导出组件，proof.py 导出各阶段，追加 -- clip 导出动画帧，detail.py 输出斜光及剖面。

```sh
python3 scripts/run_verification.py round-home rooftop-ranch rooftop-ranch-safety formal-facility-berths grove-deck grove-season canopy ranch-life season-festivals water-layer --timeout 240
python3 scripts/run_verification.py visual-round-home --timeout 600
```
