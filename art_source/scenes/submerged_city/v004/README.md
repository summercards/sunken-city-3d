# 近海四区道路 v004 · 浅沉降

这里保留 8 件道路源模型与 3 档导出方案，沿用既有 AssetID。四区共 62 处，落差从各处完好路面量到浅底。S1 钟楼前街避让轻轨桥墩，N1 两处按架高的码头面起算。四区的沉降只作景观，未设置深坑玩法。授权状态沿用前版，待复核。

1. 在项目根运行 `python3 scripts/create_generation_candidate.py`。在生成的副本内与 godot 同级复制 art_source/scenes/submerged_city 下的 v002、v003、v004 和 art_source/shared/palettes，保留四个现有关卡的手调内容。
2. 在副本根运行 `blender -b --python-exit-code 1 -P art_source/scenes/submerged_city/v004/road_falls.py`。仅使用 v002 的原路面配方及单件导出，以上版插槽校验筛选。production_plan.json 给出范围、镜像方向与相对落差。底部中心变化需要同步补偿摆位。更换插槽前须逐处核对原路和手调位置。
3. settlement.py 在每个开口内生成连续的路肩、断面与路基。残块使用凸投影和平面上下界。逐对裁出重叠区域，在交集顶点检查间隙。接触只认有效面积，按倒角后的支承面复核。断板下两支块分别接入路基。板端承托和部件连通检查不代表力学分析。
4. 在副本根运行 `blender -b --python-exit-code 1 -P art_source/scenes/submerged_city/v004/audit.py`。检查近景单件、主库、export/v004 两档源、调色板、网格、接触和面数。评审后按件接入 24 份 GLB、8 份预制与四区路面改动。切孔、绘制、碰撞和测试采样一起更新。
5. 设置 `CITY_ROAD_REVIEW=movie` 和绝对路径 `CITY_OUT`，执行 `python3 scripts/run_verification.py --import-assets submerged-city visual-submerged-city`。核对双向通行、浅底和肩部高度、斜板法线，并额外排查周边静态物件与场景生物路线。复核主场景往返后登记源和运行资源。
