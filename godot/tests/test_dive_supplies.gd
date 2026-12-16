extends "res://tests/test_reef_trip.gd"
## Real surface transition and second dive. Only the fixture position changes between stations.


func allowed_fixture() -> bool:
	var user_dir := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		or not user_dir.begins_with("sea-verification/") or ".." in user_dir.split("/") \
		or user_dir.get_file() not in ["dive-supplies"]:
		return false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--load" or arg.begins_with("--load=") or arg.begins_with("--savepath=") or arg == "--saveshot":
			return false
	return true


func verify() -> void:
	if not await enter(): return
	var owner = map.get_node("ReefTrip")
	var stores = owner.salvage
	for i in [1,2,3]:
		var obj = stores.stations.keys()[i]
		map.debug_teleport(obj.position + Vector3(-0.55,1.05,1.24))
		await frames(6)
		check(stores.near == obj, "真实输入锁定补给箱")
		key(KEY_G)
		await frames(137)
		key(KEY_G)
		await frames(65)
	check(map.air.regulator and stores.extended and stores.reserve == 1, "离开前临时装备和未使用的氧气瓶")
	check(session.dive_bag_slots() == 0, "临时装备不进持久背包")
	var snapshot: Dictionary = session.to_dict()
	check(not JSON.stringify(snapshot).contains("regulator"), "存档不记录节氧器")
	map.debug_teleport(Vector3(ENTRY.x, float(map.dive_water_level()) - 2.0, ENTRY.z))
	await frames(5)
	if not check(session.surface(), "正常上浮"): return
	var deadline := Time.get_ticks_msec() + 50000
	while (session.switching or session.active) and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	if not check(not session.active and not is_instance_valid(owner), "上浮卸载临时装备"): return
	if not await enter(): return
	var next = map.get_node("ReefTrip").salvage
	check(not map.air.regulator and not next.extended and next.reserve == 0, "再次入水装备已清空")
	check(not next.stations.values()[1].open, "新潜次补给箱关闭")
