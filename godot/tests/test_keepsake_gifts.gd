extends SceneTree
## 只注入时钟和独立背包；经正式的居民服务、会话与 npc v1 编解码走赠礼。
const Items = preload("res://src/inventory/item_db.gd")
const Bag = preload("res://src/inventory/inventory.gd")
const Catalog = preload("res://src/npc/npc_catalog.gd")
const Service = preload("res://src/npc/npc_service.gd")
const Session = preload("res://src/npc/npc_session.gd")
const Codec = preload("res://src/npc/npc_save_codec.gd")
const CAPTAIN := "npc_luo_yan"
const SAILOR := "npc_ji_chen"
const KETTLE := "keepsake_tea_kettle"
const PAIRS := {
	CAPTAIN: ["keepsake_compass", "替我念刻度", "描大了"],
	"npc_mu_he": ["keepsake_watering_can", "一勺一勺", "最后一格"],
	SAILOR: [KETTLE, "两个杯子", "三个杯子"],
	"npc_nan_zhi": ["keepsake_toy_boat", "船底", "垫了片布"],
	"npc_bai_shi": ["keepsake_lantern", "烟印", "旧照"],
	"npc_hua_yi": ["keepsake_vase", "一枝就立得住", "长了半截"],
	"npc_bao_he": ["keepsake_piggy_bank", "一颗扣子", "账平了"],
}
var checks := 0
var failures := 0
var day := 1
var bag: Bag
var service: Service
var deliveries := []

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [keepsake-gifts] ", label)
	return ok

func clock() -> Dictionary: return {"day":day, "hour":12.0, "weather":"clear"}

func received(npc_id: String, item_id: String) -> void:
	deliveries.append([npc_id, item_id])
	var saved := service.to_dict()
	check(saved.get("gift_memories", {}).get(npc_id, {}).get(item_id) == day, "发信号前已有实际认礼记录")
	check(service.is_busy() and not service.give_gift(npc_id, item_id).ok, "监听者不能重入支付")

func reset_case() -> void:
	day = 1
	deliveries.clear()
	bag = Bag.new(24)
	service = Service.new()
	check(service.configure(clock, bag.exchange, bag.remove, bag.count).ok, "正式库存端口")
	service.keepsake_given.connect(received)

func finish_dialogue() -> bool:
	for step in 32:
		var state := service.dialogue_state()
		if not state.active: return true
		var result: Dictionary
		if state.phase == "WAIT_CHOICE": result = service.choose_dialogue(state.page.choices[0].id, state.session_id)
		else: result = service.advance_dialogue(state.session_id)
		if not result.ok: return false
	return false

func test_pairs() -> void:
	reset_case()
	var labels := Session.new()
	var first_replies := {}
	for id in PAIRS:
		var base: String = PAIRS[id][0]
		var repaired := Items.keepsake_id(base, "repaired")
		if not check(repaired == base + "_repaired" and bag.add(repaired, 1).ok, "修复品实物 " + base): return
		check(service.can_offer_gift(id), "只有修复品也能送礼 " + id)
		check(bag.add(base, 1).ok and base in Catalog.item_ids() and repaired not in Catalog.item_ids(), "委托目录不扩品相")
		var owned := {}
		for entry in service.gift_options(id).items:
			if entry.available: owned[entry.item_id] = entry.taste
		check(owned == {base:"love", repaired:"love"}, "天然与已修复均为专属喜爱 " + id)
		check("完好" in labels.item_label(base) and "已修复" in labels.item_label(repaired), "品相标签 " + id)
		var result := service.give_gift(id, repaired)
		first_replies[id] = result.get("keepsake_reply", "")
		check(result.get("delta") == 40 and PAIRS[id][1] in first_replies[id], "专属首收礼 " + id)
		check(bag.count(repaired) == 0 and bag.count(base) == 1 and bag.remove(base, 1), "只扣选中品相一件")
		check(deliveries.back() == [id, repaired] and service.npc_snapshot(id).runtime.affinity == 40, "收件人与单笔亲近 " + id)
	var saved := service.to_dict()
	check(deliveries.size() == 7 and saved.version == 1, "七人各一份信号")
	day = 2
	check(service.from_dict(JSON.parse_string(JSON.stringify(saved))).ok and service.to_dict() == saved, "七人记忆跨 JSON 往返")
	for id in PAIRS:
		var item := Items.keepsake_id(PAIRS[id][0], "repaired")
		check(PAIRS[id][2] in service.welcome(id), "读档后回访 " + id)
		check(bag.add(item, 1).ok, "第二件同款入包")
		var again := service.give_gift(id, item)
		var repeat_reply: String = again.get("keepsake_reply", "")
		check(again.get("delta") == 40 and not repeat_reply.is_empty() and repeat_reply != first_replies[id],
			"重复礼物不重演发现 " + id)
		check(service.to_dict().gift_memories[id] == {item:day}, "只更新同款日期")
	check(deliveries.size() == 14 and Codec.validate(service.to_dict()).is_empty(), "重读不发信号，重送各一次")

func test_other_items() -> void:
	reset_case()
	var item := Items.keepsake_id(KETTLE, "repaired")
	var voices := {}
	check(bag.add(item, 7).ok and bag.add("keepsake_globe", 1).ok, "非配对夹具")
	for id in PAIRS:
		var actual := "keepsake_globe" if id == SAILOR else item
		var result := service.give_gift(id, actual)
		var reply: String = result.get("keepsake_reply", "")
		check(result.get("taste") == "normal" and result.get("delta") == 8, "非配对仍友好 " + id)
		check(Items.definition_label(Items.get_item(actual).base_id) in reply and "刚修好" not in reply
			and not voices.has(reply), "本人说出物件名，不提示配对 " + id)
		voices[reply] = true
		check(service.to_dict().gift_memories[id] == {actual:day} and PAIRS[id][2] not in service.welcome(id), "记礼不串人 " + id)
	check(not service.give_gift("coffehouse/barista", item).ok and deliveries.size() == 7, "阿汐无赠礼入口")

func test_confirmation() -> void:
	reset_case()
	var session := Session.new()
	session.configure(service)
	check(session.open(SAILOR).ok and finish_dialogue(), "读完阿海初见")
	var before := service.to_dict()
	for condition in ["broken", "worn"]:
		var bad := Items.keepsake_id(KETTLE, condition)
		check(bag.add(bad, 1).ok and not service.can_offer_gift(SAILOR) and bad not in Catalog.gift_ids(), "损旧品不列候选")
		check(not service.give_gift(SAILOR, bad).ok and bag.count(bad) == 1, "直接调用也不能送损旧品")
	var repaired := Items.keepsake_id(KETTLE, "repaired")
	check(bag.add(KETTLE, 1).ok and bag.add(repaired, 1).ok and session.command("gifts").ok, "选择品相")
	check(session.command("gift", {"id":repaired}).ok, "修复品可确认")
	var prompt: String = session.confirmation.get("text", "")
	check("阿海" in prompt and "搪瓷茶壶" in prompt and "已修复" in prompt and "× 1" in prompt, "明示收件人、物件、品相与数量")
	session.back()
	check(bag.count(repaired) == 1 and service.to_dict() == before and deliveries.is_empty(), "取消不扣物或认礼")
	check(session.command("gift", {"id":repaired}).ok and bag.remove(repaired, 1) and not session.command("confirm").ok, "确认前转走原件")
	check(service.to_dict() == before and deliveries.is_empty() and bag.count(KETTLE) == 1, "缺物不改扣天然壶、不占额度")
	check(session.command("gift", {"id":KETTLE}).ok and session.command("confirm").ok, "送天然壶")
	check("这把不响" in session.feedback and "刚修好" not in session.feedback and "+40" in session.feedback, "不把天然壶说成赠回")
	check(bag.add(repaired, 2).ok and session.command("gift", {"id":repaired}).ok and session.command("confirm").ok, "同款修好再赠回")
	check("刚修好就送回来" in session.feedback and "两个杯子" in session.feedback, "阿海认出修理来历")
	check(not session.command("confirm").ok and bag.count(repaired) == 1 and deliveries == [[SAILOR,KETTLE],[SAILOR,repaired]], "连点不重扣不重发")
	session.back()
	check("三个杯子" not in session.snapshot().greeting and not session.snapshot().can_gift, "返回菜单不是回访；本周已满")
	session.cancel()
	day = 2
	check(session.open(SAILOR).ok and finish_dialogue() and "三个杯子" in session.snapshot().greeting, "重新会面时回访")
	check(service.to_dict().gift_memories[SAILOR] == {KETTLE:1, repaired:1}, "同一收件人两种来历分开保存")
	session.cancel()

func test_relay_and_birthday() -> void:
	reset_case()
	var session := Session.new()
	session.configure(service)
	day = int(Catalog.get_npc(CAPTAIN).birthday) - 1
	var compass := "keepsake_compass"
	check(bag.add(compass, 3).ok and bag.add("rope", 1).ok, "捎信夹具")
	check(session.open(CAPTAIN, true).ok and not session.command("gifts").ok and finish_dialogue(), "隔水仅问候")
	check(session.open(SAILOR).ok and finish_dialogue() and session.command("chat").ok and finish_dialogue(), "拜访捎信人")
	if not check(session.command("relay").ok and session.npc_id == CAPTAIN, "捎信到船老大"): return
	check(session.command("gifts").ok and session.command("gift", {"id":compass}).ok and "船老大" in session.confirmation.text, "捎信显示实际收件人")
	check(session.command("confirm").ok and deliveries == [[CAPTAIN,compass]] and not service.to_dict().gift_memories.has(SAILOR), "捎信只给收件人认礼")
	session.cancel()
	day += 1
	check(service.welcome(CAPTAIN) == Catalog.Visits.line(CAPTAIN, "birthday"), "回访不覆盖生日")
	var birthday := service.give_gift(CAPTAIN, compass)
	check(birthday.get("slot") == "birthday" and birthday.get("delta") == 120 and service.npc_snapshot(CAPTAIN).runtime.gift_count == 1, "生日专用份优先，三倍不叠奖")
	check(service.give_gift(CAPTAIN, "rope").get("slot") == "weekly" and deliveries.size() == 2, "普通礼物共享周额度，不发收藏品信号")
	var full := service.to_dict()
	check(not service.give_gift(CAPTAIN, compass).ok and service.to_dict() == full and bag.count(compass) == 1 and deliveries.size() == 2, "额度耗尽无副作用")
	check(Codec.validate(full).is_empty(), "含生日份的快照有效")
	day += 7
	full.graph.affinity[CAPTAIN] = 1000
	check(service.from_dict(full).ok and service.can_offer_gift(CAPTAIN), "跨周恢复额度")
	var capped := service.give_gift(CAPTAIN, compass)
	check(capped.get("delta") == 0 and capped.has("keepsake_reply") and deliveries.size() == 3, "满亲近仍认礼发信号，实际增量为零")

func test_story_gate() -> void:
	reset_case()
	var state := service.to_dict()
	for id in [SAILOR, CAPTAIN]:
		state.graph.met[id] = true
		state.graph.affinity[id] = 500
	check(service.from_dict(state).ok and bag.add_all({KETTLE:1, "rope":2, "parts":2}) and service.give_gift(SAILOR, KETTLE).ok, "返航故事夹具")
	day = 2
	for branch in [["route_1", "request_route_rope", "route_2"], ["echo_1", "request_echo_box", "echo_2"]]:
		check(service.start_event(branch[0]).ok and finish_dialogue() and service.fulfill_request(branch[1]).ok
			and service.start_event(branch[2]).ok and finish_dialogue(), "实际完成个人故事和委托 " + branch[0])
	check(service.start_event("relation_old_route").ok and service.close_dialogue().ok, "打开后取消和解")
	check("多的那个先放着" in service.welcome(SAILOR) and "船老大" not in service.welcome(SAILOR), "未读完双人戏不揭底")
	check(service.start_event("relation_old_route").ok and finish_dialogue() and "船老大嫌这杯小" in service.welcome(SAILOR), "只在双人戏提交后点名")

func test_codec() -> void:
	reset_case()
	var legacy := service.to_dict()
	check(not legacy.has("gift_memories") and service.from_dict(legacy).ok and service.to_dict() == legacy, "旧 v1 缺省原样往返")
	day = 3
	check(bag.add(KETTLE, 1).ok and service.give_gift(SAILOR, KETTLE).ok, "存档夹具")
	var good := service.to_dict()
	var wire: Dictionary = JSON.parse_string(JSON.stringify(good))
	check(service.from_dict(wire).ok and service.to_dict().gift_memories[SAILOR][KETTLE] is int, "JSON 整数值还原为 int")
	wire.gift_memories.clear()
	check(service.to_dict() == good, "不持有读档输入的引用")
	var bad := [null, [], {"unknown":{KETTLE:3}}, {CAPTAIN:{KETTLE:3}}, {SAILOR:[]}, {SAILOR:{}},
		{SAILOR:{"unknown":3}}, {SAILOR:{"rope":3}}, {SAILOR:{KETTLE + "_worn":3}}, {SAILOR:{KETTLE + "_broken":3}},
		{SAILOR:{KETTLE:3, "keepsake_globe":3}}]
	for date in [0, -1, 1.5, NAN, INF, true, "3", 4, 2]: bad.append({SAILOR:{KETTLE:date}})
	for memories in bad:
		var forged := good.duplicate(true)
		forged.gift_memories = memories
		check(not Codec.decode(forged).ok and not service.from_dict(forged).ok and service.to_dict() == good, "拒绝伪造状态 " + str(memories))
	check(service.from_dict(legacy).ok and service.to_dict() == legacy and deliveries.size() == 1, "读旧档清除现场记忆，不重放送礼")

func run() -> void:
	test_pairs()
	test_other_items()
	test_confirmation()
	test_relay_and_birthday()
	test_story_gate()
	test_codec()
	service = null
	bag = null
	print("[keepsake-gifts] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
