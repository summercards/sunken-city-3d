# 近海四区道路 v003

只改五件核心路面和三件 46 米支路变体。沿用 v002 同名件 AssetID 与母版轴向。模型底部中心随深坑下移，关卡实例已同步补偿。其他模型、车辆与植被保持原摆位。外部参考授权延续 v002 的待复核状态。

1. 项目根执行 `python3 scripts/create_generation_candidate.py`。在所得副本的 godot 同级复制 art_source/scenes/submerged_city/v002、v003 及 art_source/shared/palettes。保留当前四个关卡和已筛减的植物。
2. 在副本根执行 `blender -b --python-exit-code 1 -P art_source/scenes/submerged_city/v003/road_falls.py`。只调用早期构件定义和单件导出函数，不运行 v002 整图生成器。production_plan.json 给出以米为单位的洞口外接框、落差、侧向和外围插槽。重新选择街段前还原对应旧插槽，单独核对本地移动。
3. 核对 component_instances.json、三档模型、共用碰撞和四区 TSCN 的变化。切孔和坑底必须一起接入。主库 road_falls.blend 在同一原点收纳近景组件，按集合隔离查看。export/v003 为中、远景，components 为单件。执行 `blender -b --python-exit-code 1 -P art_source/scenes/submerged_city/v003/audit.py` 复核。支承检查判断相连性，不能推断真实承载力。
4. 正式隔离验证设 `CITY_ROAD_REVIEW=movie` 和绝对路径 `CITY_OUT`，执行 `python3 scripts/run_verification.py --import-assets submerged-city visual-submerged-city`。重做实拍与主场景往返。复核清单后再更新资产和运行登记。
