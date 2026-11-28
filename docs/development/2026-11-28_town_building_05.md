# 小镇建筑05制作源登记

归属 [SEA-ASSET 功能账本](../features/asset/ledger.md) 和 [场景资产分账本](../../assets/registry/ledgers/scenes.json)。本次为仓库首版 `v001`。

| AssetID | 制作源 | 范围 |
|---|---|---|
| `SEA-SCENE-WATER-BUILDING-005` | [合体与落装母版](../../art_source/scenes/water_building_005/v001/water_building_005_v001.blend) | 216 帧、24 fps。36 组水上构件与 1 组水下整楼沿 Z 轴落装。 |
| `SEA-SCENE-WATER-BUILDING-005-ABOVE` | [水上独立原档](../../art_source/scenes/water_building_005/v001/component_packages/above_water/water_building_005_above_water.blend) | 原制作版 `v002`。首层商铺、二层住宅及浴厕、屋顶设施、外梯和临水平台。 |
| `SEA-SCENE-WATER-BUILDING-005-UNDERWATER` | [水下独立原档](../../art_source/scenes/water_building_005/v001/component_packages/underwater/water_building_005_underwater.blend) | 原制作版 `v004`。五层各 9.30 米，连续墙、柱、楼板和真实门窗洞口，完整边缘直角，破损处大块斜切。 |

两份独立原档按原始字节入库，保留文件内部的制作集合与标识。合体母版保留水上原时间线，换入最新版水下底座。两件以 `(0, 0, 0)` 和 `Z=0` 水线对接。墙体、门窗和楼板为视觉制作源。

Blender 4.5 重开三份文件均退出 0。分别检查水上 82 个网格和水下 2 个网格，核对逐面 PaletteUV、内嵌素材和水线上三个承托采样点。合体母版复核 216 帧及完工态渲染，水下落装于第 38 帧稳定。独立原档与总成内对应组件的网格面数和包络一致。

项目公共色板转换、Godot 导入与运行验收、商业参考授权均待核验。水下部分登记为观赏组件。
