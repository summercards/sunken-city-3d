extends Node3D
## 聚合只读世界站位；共享日程名按居民所属场地解释，不跨海替换目标。
const Rooftop = preload("res://src/npc/npc_rooftop_anchors.gd")
var _providers: Array[WeakRef] = []

func configure(providers: Array) -> void:
	_providers.clear()
	for provider in providers:
		if is_instance_valid(provider) and provider.has_method("anchor_snapshot"):
			_providers.append(weakref(provider))

func anchor_snapshot() -> Dictionary:
	var result := {}
	for ref in _providers:
		var provider = ref.get_ref()
		if is_instance_valid(provider): result.merge(provider.anchor_snapshot())
	return result

func home_labels() -> Dictionary:
	var result := {}
	for ref in _providers:
		var provider = ref.get_ref()
		if is_instance_valid(provider): result.merge(provider.home_labels())
	# 保留旧住所 ID，但显示实际站点，不再沿用牧场的备用名牌。
	if result.has("residence_garden_bridge"):
		result["residence_sunroom_greenhouse"] = result.residence_garden_bridge
	return result

func canonical_anchor_for_npc(anchor_id: String, npc: Dictionary) -> String:
	var home := str(npc.get("residence_id", ""))
	if home == "residence_sunroom_greenhouse":
		if anchor_id == "anchor_planter":
			return "residence_garden_bridge_work"
		# Shared flower activities stay on the garden bridge for Dou Dou.
		if anchor_id == "anchor_flower_shop":
			return "residence_garden_bridge_social"
		if anchor_id.begins_with(home):
			return "residence_garden_bridge" + anchor_id.trim_prefix(home)
	# 旧活动名曾默认指向牧场；船老大已在霓虹花园，灯伯仍在牧场。
	if home == "residence_dock_workshop" and anchor_id in ["anchor_solar_room", "anchor_old_rail"]:
		return home + "_social"
	if home == "residence_lantern_archive" and anchor_id == "anchor_home_dock":
		return home + "_social"
	# Keep these residents' shared schedule aliases on their own tunnel floor.
	if home == "residence_builder_loft":
		if anchor_id in ["anchor_building", "anchor_old_rail"]: return home + "_work"
		# 旧交际站在铺面墙内，门前本层站点有完整胶囊净空。
		if anchor_id in ["anchor_home_dock", "anchor_solar_room"]: return home + "_door"
	if home == "residence_flower_shop":
		if anchor_id == "anchor_planter": return "anchor_flower_shop"
		if anchor_id == "anchor_solar_room": return home + "_social"
	if home == "residence_general_store":
		if anchor_id == "anchor_home_dock": return home + "_social"
		if anchor_id == "anchor_general_store": return "anchor_general_store"
	# 小花在隧道街装盘，阿店在浮店收货。
	if anchor_id == "anchor_general_store":
		return "anchor_flower_shop" if home == "residence_flower_shop" else home + "_social"
	return str(Rooftop.ALIASES.get(anchor_id, anchor_id))
