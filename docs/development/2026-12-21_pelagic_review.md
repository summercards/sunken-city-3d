# 外海观赏资产、体量和受光复核

2026-12-21 · [总设计](../../GDD_V1.0.md) · [观赏资产入口](../../assets/registry/SCENE_COMPONENTS.md) · [生态](../features/ambient/spec.md) · [接水](../features/ocean/spec.md)

## 资产

[场景分账本](../../assets/registry/ledgers/scenes.json) 归水面动物装饰，海鸟沿用 SEA-DECO-ANIMAL-BIRD。以下六件为程序生成、仅供观赏的资产。沿用版本 v001 的来源指纹，v002 记录生成、材质和消费端依赖。来源和依赖的授权复核状态保留 pending。

| 观赏资产 | 版本修订 |
|---|---|
| [飞鱼](../../assets/registry/manifests/pelagic/sea-deco-animal-flying-fish.json) | 主个体 0.82 → 1.55 米。四列错峰出水，展翅只伸展胸鳍外段，保留躯干厚度。 |
| [抹香鲸](../../assets/registry/manifests/pelagic/sea-deco-animal-sperm-whale.json) | 主个体 14.5 → 24 米。增加头部和尾柄曲面分段，调整尾叶、背脊、喷气点和湿润高光。 |
| [银色鱼群](../../assets/registry/manifests/pelagic/sea-deco-animal-silver-shoal.json) | 移除自发光和额外基色提亮，侧翻由身体朝向与粗糙度产生反光。 |
| [海豚](../../assets/registry/manifests/pelagic/sea-deco-animal-dolphin.json)、[鲨鱼](../../assets/registry/manifests/pelagic/sea-deco-animal-shark.json) | 共用的体表、眼睛和鳍部绕序及法线修复，原体量保留。 |
| [风暴触手](../../assets/registry/manifests/pelagic/sea-deco-animal-storm-arms.json) | 增加观赏身份。保留原距离、天气限制和材质。 |

标称尺寸为游戏视觉尺度，群内保留体型差异。飞鱼和鲸鱼的原材质没有自发光。修正三角面朝向、端部封闭和形变法线后移除贴体白边及重复的水下染色。原版水面按鲸身投影局部淡化细物体白边。吸收式没有这条细物体白边，保留其材质。

## 运行核验

Godot 隔离副本使用 scripts/run_verification.py。pelGuard 与 pelGeo 逻辑检查退出 0。pelLit 首轮实机退出 0，回看发现斜阳下重复高光和水线白边，第二轮已调整。最终为工程外 sea-work/verification/20261221-112200-pelSea-3c3adf。没有预期失败项。

| 检查 | 结果 | 退出码 |
|---|---|---|
| wild | 194 项，含游动网格所有三角形方向、材质、展开间距、尺寸、喷气与资产身份 | 0 |
| water-params | 原版 87 和吸收式 45 个面板参数核对 | 0 |
| sea-weather | 2605 项 | 0 |
| fleet | 27 项 | 0 |
| visual-wild | 26 项，真实渲染，包含鲸鱼水面投影生效和离区清空 | 0 |

实录在隔离工程 project/outputs/wild，日间、斜阳及暴风雨共 1654 帧。对比成片 sea-work/pelagic_review/pelagic.mp4，共 1055 帧、24 fps、1440×810。标注原版的片段取自 wildH 的相同机位，其余来自 pelSea，完整解码及抽帧回看。使用主场景独立验收镜头。未执行全量回归、低配设备压测或吸收式独立录像。
