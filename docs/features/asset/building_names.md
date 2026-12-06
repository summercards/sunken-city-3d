# 建筑资产命名对照表（48 栋）

生成日期：2026-11-30。数据源 `assets/registry/ledgers/scenes.json`；
校验脚本 `sea-work/tmp/building_units.py`（每个 AssetID 运行时与账本比对，缺失或重复即报错退出）；
展示页 `outputs/building_assets.html`。

## 命名规则

1. **显示名 = 账本该条目的 `name`**，不另起别名、不改写语义。
2. **一条建筑 = 一个主 AssetID**。楼内墙体、门窗、菜箱、花盆不单列，只在「组件」列计数。
3. **底座若账本没有独立总装条目**（只有若干 part），显示名派生为「母栋名 · 水下部位」，
   标「派生」并给出该 ID 在账本里的零件原名，便于按 ID 反查。
4. **格式规范**：分隔一律用 ` · `（前后各一个空格）；不用下划线或连字符作分隔；
   中文与数字之间加一个空格（如「小镇建筑 05」）。
5. 缩略图按 AssetID 索引，改名不掉图。

## 已下线的建筑

| 名称 | AssetID | 原状态 | 下线日期 | 原因 |
|---|---|---|---|---|
| 水上普通建筑 002 | `SEA-SCENE-WATER-BUILDING-002`（+28 组件） | 已接入 | 2026-11-30 | 用户要求移除 |
| 巨手灯塔 | `SEA-SCENE-LHL-*`（31 条） | 源级 | 2026-11-29 | 用户要求移除 |
| 海风公寓 | `SEA-SCENE-WORKSHOP-SAMPLE-001` | 源级 | 2026-11-29 | 用户要求移除，工坊夹具一并下线 |
| 潮痕旧楼 | `SEA-SCENE-WORKSHOP-SAMPLE-002` | 源级 | 2026-11-29 | 用户要求移除，工坊夹具一并下线 |

## 水上（22 栋）

| # | 显示名 | AssetID | 账本零件原名 | 版本 | 状态 | 组件 | 命名来源 |
|---:|---|---|---|---|---|---:|---|
| 1 | 太阳能木屋 · 海上区域 | `SEA-SCENE-SBR-ASSEMBLY` | — | v008 | 已接入 | 49 | 账本 |
| 2 | 太阳能花屋参考装配 | `SEA-SCENE-SOLAR-FLOWER-HOUSE` | — | v004 | 已接入 | 67 | 账本 |
| 3 | 小镇建筑 05 | `SEA-SCENE-WATER-BUILDING-005` | — | v001 | 已接入 | 5 | 账本 |
| 4 | 旧海上驿站（原浮店模型） | `SEA-SCENE-FSH-ASSEMBLY` | — | v003 | 已接入 | 52 | 账本 |
| 5 | 水上普通建筑 001 | `SEA-SCENE-WATER-BUILDING-001` | — | v004_lowpoly | 已接入 | 1 | 账本 |
| 6 | 海上屋顶牧场 · 破损与重建 | `SEA-SCENE-ORF7-ASSEMBLY` | — | v014 | 已接入 | 143 | 账本 |
| 7 | 海上屋顶街机维修铺 | `SEA-SCENE-RAC` | — | v001 | 已接入 | 42 | 账本 |
| 8 | 海上礼品商亭 | `SEA-SCENE-GKS-ASSEMBLY` | — | v001 | 已接入 | 48 | 账本 |
| 9 | 清新错层花屋码头 | `SEA-SCENE-PFH-ASSEMBLY` | — | v001 | 已接入 | 30 | 账本 |
| 10 | 野外渔场升级装配 | `SEA-FISHERY-ASSEMBLY` | — | v001 | 已接入 | 13 | 账本 |
| 11 | 隧道楼层区 01 | `SEA-SCENE-TFL1-ASSEMBLY` | — | v006 | 已接入 | 59 | 账本 |
| 12 | 隧道楼层区 03 | `SEA-SCENE-TFL3-ASSEMBLY` | — | v001 | 已接入 | 42 | 账本 |
| 13 | 霓虹花园街区 · 水上建筑群结构修订 | `SEA-SCENE-NGQ-ASSEMBLY` | — | v003 | 已接入 | 46 | 账本 |
| 14 | 饱满卡通热带花屋 | `SEA-SCENE-TFH-ASSEMBLY` | — | v001 | 已接入 | 38 | 账本 |
| 15 | 叶脉的晒种房 | `SEA-SCENE-RESIDENCE-SUNROOM-GREENHOUSE` | — | v001 | 已导入 | 1 | 账本 |
| 16 | 回声的打捞舱 | `SEA-SCENE-RESIDENCE-SALVAGE-CABIN` | — | v001 | 已导入 | 1 | 账本 |
| 17 | 榫口的木作阁 | `SEA-SCENE-RESIDENCE-BUILDER-LOFT` | — | v001 | 已导入 | 1 | 账本 |
| 18 | 灯芯的灯档 | `SEA-SCENE-RESIDENCE-LANTERN-ARCHIVE` | — | v001 | 已导入 | 1 | 账本 |
| 19 | 牵线的修船间 | `SEA-SCENE-RESIDENCE-DOCK-WORKSHOP` | — | v001 | 已导入 | 1 | 账本 |
| 20 | 花序花店 | `SEA-SCENE-RESIDENCE-FLOWER-SHOP` | — | v001 | 已导入 | 1 | 账本 |
| 21 | 货架综合商店 | `SEA-SCENE-RESIDENCE-GENERAL-STORE` | — | v001 | 已导入 | 1 | 账本 |
| 22 | 海上咖啡屋 coffehouse | `SEA-SCENE-CFH` | — | v003 | 已接入 | 50 | 账本；船壳 v003，其余组件沿用 v002 |

## 底座（9 栋）

| # | 显示名 | AssetID | 账本零件原名 | 版本 | 状态 | 组件 | 命名来源 |
|---:|---|---|---|---|---|---:|---|
| 1 | 太阳能木屋 · 海下基座 | `SEA-SCENE-BLB-ASSEMBLY` | — | v002 | 已接入 | 24 | 账本 |
| 2 | 太阳能花屋参考装配 · 水下侧 | `SEA-SCENE-SOLAR-BASE-SLAB` | 房屋基座平台 | v004 | 已接入 | 5 | 派生 |
| 3 | 小镇建筑 05 · 水下底座 | `SEA-SCENE-WATER-BUILDING-005-UNDERWATER` | — | v001 | 已接入 | 1 | 账本 |
| 4 | 海上屋顶牧场 · 水下七层 | `SEA-SCENE-ORF7-DEEP-BEAM` | 水下横梁 | v014 | 已接入 | 9 | 派生 |
| 5 | 海上礼品商亭 · 水下基座 | `SEA-SCENE-GKS-HULL` | 灰色圆角护舷底盘 | v001 | 已接入 | 6 | 派生 |
| 6 | 清新错层花屋码头 · 水下侧 | `SEA-SCENE-PFH-BASE` | 奶油平台底框 | v001 | 已接入 | 2 | 派生 |
| 7 | 隧道楼层区 01 · 沉水一楼 | `SEA-SCENE-TFL1-DEEP-STREET` | 沉没石板街段 | v006 | 已接入 | 8 | 派生 |
| 8 | 饱满卡通热带花屋 · 水下侧 | `SEA-SCENE-TFH-BASE` | 平台灰色基座 | v001 | 已接入 | 2 | 派生 |
| 9 | 旧海上驿站 · 水下侧 | `SEA-SCENE-FSH-ENGINE` | 中央悬浮主推进舱 | v003 | 已导入 | 5 | 派生 |

## 海底（17 栋）

| # | 显示名 | AssetID | 账本零件原名 | 版本 | 状态 | 组件 | 命名来源 |
|---:|---|---|---|---|---|---:|---|
| 1 | 沉没旧城 · 统一限高浅水版 | `SEA-SCENE-SCITY-ASSEMBLY` | — | v005 | 已接入 | 73 | 账本 |
| 2 | 水下景观 · L形矮楼 | `SEA-SCENE-SUBMERGED-STEPPED-LOWRISE` | — | v001 | 已导入 | 1 | 账本 |
| 3 | 水下景观 · 后排板楼 | `SEA-SCENE-SUBMERGED-REAR-SLAB` | — | v001 | 已导入 | 1 | 账本 |
| 4 | 水下景观 · 弧角窗廊楼 | `SEA-SCENE-SUBMERGED-ROUNDED-TOWER` | — | v001 | 已导入 | 1 | 账本 |
| 5 | 水下景观 · 快餐车 | `SEA-SCENE-SUBMERGED-STREET-FOOD-TRUCK` | — | v001 | 已导入 | 1 | 账本 |
| 6 | 水下景观 · 快餐连锁餐厅 | `SEA-SCENE-SUBMERGED-STREET-QUICK-SERVE` | — | v001 | 已导入 | 1 | 账本 |
| 7 | 水下景观 · 断掉的高架桥 | `SEA-SCENE-SUBMERGED-STREET-VIADUCT` | — | v001 | 已导入 | 1 | 账本 |
| 8 | 水下景观 · 施工中的大楼 | `SEA-SCENE-SUBMERGED-STREET-CONSTRUCTION` | — | v001 | 已导入 | 1 | 账本 |
| 9 | 水下景观 · 普通公寓楼 | `SEA-SCENE-SUBMERGED-STREET-WALKUP` | — | v001 | 已导入 | 1 | 账本 |
| 10 | 水下景观 · 电线杆和电线 | `SEA-SCENE-SUBMERGED-STREET-UTILITY-POLES` | — | v001 | 已导入 | 1 | 账本 |
| 11 | 水下景观 · 破旧公寓楼（L 形＋消防梯） | `SEA-SCENE-SUBMERGED-STREET-L-APARTMENT` | — | v001 | 已导入 | 1 | 账本 |
| 12 | 水下景观 · 窄身竖窗楼 | `SEA-SCENE-SUBMERGED-SLENDER-TOWER` | — | v001 | 已导入 | 1 | 账本 |
| 13 | 水下景观 · 窄顶附楼 | `SEA-SCENE-SUBMERGED-FLAT-ANNEX` | — | v001 | 已导入 | 1 | 账本 |
| 14 | 水下景观 · 红绿灯 | `SEA-SCENE-SUBMERGED-STREET-TRAFFIC-LIGHT` | — | v001 | 已导入 | 1 | 账本 |
| 15 | 水下景观 · 错层檐线楼 | `SEA-SCENE-SUBMERGED-TERRACED-TOWER` | — | v001 | 已导入 | 1 | 账本 |
| 16 | 水下景观 · 高层公寓楼 | `SEA-SCENE-SUBMERGED-STREET-HIGHRISE` | — | v001 | 已导入 | 1 | 账本 |
| 17 | 水下景观 · 高速公路路牌 | `SEA-SCENE-SUBMERGED-STREET-HIGHWAY-SIGN` | — | v001 | 已导入 | 1 | 账本 |

## 不计入正式建筑（6 类）

| 类别 | 数量 | 状态 | 为什么不计数 | 代表 AssetID |
|---|---:|---|---|---|
| 旧网参照库（远景楼与部件） | 99 | 已导入 | 旧网资产转存，只作背景参照，不算正式建筑 | `SEA-REF-01-ZONE1-HOME-HARBOR--UNIT-01` |
| 海上建筑套件（通用组装件） | 33 | 已导入 | 5 米通用件：码头/浮台/墙体，不是整栋 | `SEA-KIT-WORKSHOP-DOCK` |
| 围挡白盒 | 46 | 源级 | 船阻挡用的白盒件，无楼体 | `SEA-SCENE-SBW-001` |
| 起始卧室（室内房间） | 13 | 已接入 | 室内房间组件，不是独立建筑 | `SEA-SCENE-BDR-001` |
| SunkenSeabed Terrain3D 海床 | 1 | 已导入 | Terrain3D 体块，不是建筑 | `SEA-SCENE-SCITY-SEABED` |
| 海上小镇总成 | 1 | 源级 | 布局参考，账本标 reference_only_not_instanced | `SEA-SCENE-TOWN-HARBOR` |

## 合计

| 大区 | 已接入 | 已导入 | 源级 | 栋数 |
|---|---:|---:|---:|---:|
| 水上 | 14 | 7 | 1 | 22 |
| 底座 | 8 | 1 | 0 | 9 |
| 海底 | 1 | 16 | 0 | 17 |
| 合计 | 23 | 24 | 1 | 48 |
