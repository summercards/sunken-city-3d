# 三套花屋与主角家的关系核查 + 主角家定位

日期：2026-11-29 21:45。FeatureID：SEA-ASSET。

用户问两件事：
1. 太阳能花屋、清新错层花屋码头、热带花屋 是不是「主角住的那个房子」的变体？
2. 主角住的地方为什么在清单里没有？

## 一、三套花屋：视觉同源，但不是血缘变体

逐套查了来源与登记，结论是**同一主题的三个独立套件**，不是一条版本链。

| 套件 | 目录 / 版本 | 参考图 | AssetID | 组件数 | 与主角家的关系 |
|---|---|---|---|---|---|
| 太阳能花屋 | `solar_flower_house/` v001–v004 | `v001/reference.png`（奶油墙＋蓝太阳能板＋条纹棚＋露台＋栈桥＋轮胎绳） | `SEA-SCENE-SOLAR-FLOWER-HOUSE` | 36 组件 / 255 实例 | 同一概念图，独立制作 |
| 热带花屋 | `tropical_flower_house/v001` | `reference.png`（奶白两层＋软布棚＋两片太阳能板＋双列栈桥） | `SEA-SCENE-TFH-ASSEMBLY` | 38 组件 / 267 实例 | 另一张概念图，独立制作 |
| 清新错层花屋码头 | `pastel_flower_harbor/` v001–v002 | `v001/reference.png`（错层奶油房＋高花架＋太阳能前廊＋船与人物不入组件） | `SEA-SCENE-PFH-ASSEMBLY` | 30 组件 | 第三张概念图，错层结构 |

**共同点（容易让人觉得是变体）**：

- 三套都是「水上漂浮、太阳能板、条纹棚、木平台、轮胎绳、栈桥」这同一套视觉语言；
- 三套都外链同一个公共色板 `SEA-PALETTE-COZY-64`（64 色 8×8，`sea_cozy_8x8_512.png`）；
- 三套都按同一份 `sea-scene-component-authoring` 规范做：建筑／花草分集合、PaletteUV 逐面落单格、四种材质角色 Matte/Metal/Gloss/Emission；
- 都是源级交付，都没进过 Godot 主场景。

**不是变体的证据**：

- 账本里三套各自是独立 `AssetID` 族，互相没有 `parent_asset_id`；
- 三份制作记录（2026-10-23 solar / 2026-10-24 tropical / 2026-10-24 pastel）都写「按本轮附件新建独立套件，**不覆盖旧源**」，pastel 那份明确说「现有 solar_flower_house v001–v003 与本图的错层结构不同，因此新增独立套件」；
- 组件数与尺度各不相同（solar 主平台 7.4×6.6 m、tropical 主楼 5.2×3.5×2.85 m、pastel 主房体 4.8×3.6×2.4 m 且为 L 形错层）。变体通常共用骨架，这里三套是各自重新拆件的。

所以准确说法：**三套是同一「太阳能水上小屋」主题的三次独立尝试**，可以当设计备选，但不存在「主角家 A 版→B 版→C 版」的继承关系。

## 二、主角家：在场景里，之前是清单口径的 bug

真正落地成主角家的是 **`sunny_bloom_retreat`**，账本正式名 `SEA-SCENE-SBR-ASSEMBLY`「太阳能木屋-海上区域」v008，共 49 组件 / 160 实例。

引用链（实测）：

```
main.tscn
  └─ World/Zones/Zone1HomeHarbor  (instance of scenes/zones/zone1_home_harbor.tscn, ext id 20_zone1)
       └─ Models/太阳能木屋        (instance of scenes/facilities/solar_cabin.tscn, ext id sunny_surface)
            ├─ solar_cabin_surface.tscn      水上房体
            ├─ solar_cabin_submerged_base.tscn 水下石平台
            ├─ Bridge / FrontPlatform / RearBuilding / SolarRoom  （四分区）
            └─ Facilities/RoomDoor @ (8.35, 1.38, 8.75)  label「太阳房 · 房间」
                 └─ 进入 World/Interior 的卧室房间（scenes/rooms/bedroom.tscn）
```

实拍确认：`godot/outputs/home_zone1.png`（1600×900，正午，机位 (20,13,24) 看向原点）可见两层太阳能木屋、双片太阳能板、条纹棚、遮阳伞、露台、轮胎绳、栈桥与水下石平台——与 `solar_flower_house/v001/reference.png` 的结构同源。

**为什么之前清单里没有**：旧统计只解析 `main.tscn` 的**直接** `ext_resource` 引用，`solar_cabin.tscn` 挂在区块 `zone1_home_harbor.tscn` 里，中间隔了一层，于是被判成「已导入」。这是统计脚本的缺陷，不是资产缺失。

修正：新增 `sea-work/tmp/reach_scenes.py`，从 `main.tscn` 递归解析全部 PackedScene 引用。实测 **565 个可达场景，0 个缺失文件**。

## 三、清单重算

| 大区 | 源级 | 已导入 | 已接入 | 栋数 |
|---|---:|---:|---:|---:|
| 水上 | 3 | 7 | 12 | 22 |
| 底座 | 3 | 1 | 5 | 9 |
| 海底 | 0 | 16 | 1 | 17 |
| 合计 | 6 | 24 | 18 | 48 |

变化：已接入 16 → 18（+太阳能木屋、+其水下石平台），已导入 26 → 24。

同时纠正两处命名与口径：

- 原文案里的「晴天花憩居」是我早前自拟的名字，账本没有这个名；现统一改为账本正式名「太阳能木屋（主角家）」与「太阳能木屋 · 水下石平台」。
- 页面「组件级 1062 件」为硬编码旧值，已改为从账本实时统计（当前 1029，删除三套后下降）。

## 四、校验

- 页面 48 卡片 / 48 张图，0 缺图，`巨手灯塔`/`海风公寓`/`潮痕旧楼`/`晴天花憩居` 残留均为 0。
- `reach_scenes.py`：565 可达，0 缺失。
- 位置台账、契约检查沿用上一轮结果（无新增失败）。

## 五、未验证的部分

- 三套花屋与主角家**没有做像素级比对**（没有叠图或同机位对照），「视觉同源」依据的是三张 reference.png 的内容与制作记录的措辞；若要把三套当作主角家备选，应先出同机位四视图再比。
- 主角家的实际游戏内表现（房间进出、存档落点）本轮未跑交互测试，只做了静态渲染确认。
