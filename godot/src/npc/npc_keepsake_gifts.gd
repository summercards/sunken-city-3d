extends RefCounted
## MS-05：认得的是用法，不断言失主。只读物品和已提交的故事，不依赖居民服务或主线。
const Items = preload("res://src/inventory/item_db.gd")
const LINES := {
	"npc_luo_yan": {
		"base": "keepsake_compass",
		"first": "别往船头搁。搁我这儿。……以前有人替我念刻度，我这才发现字这么小。",
		"again": "这一只留在船上。两只针都停稳了，你替我瞧瞧，指的是不是一边？",
		"visit": "刻度我描大了。顺手，也给你留了支笔。",
		"other": "%s？来，递给我。船要晃了，我先拿布包好。",
		"another": "又带了%s来？上回那件我绑得牢牢的，一点儿没磕着。",
	},
	"npc_mu_he": {
		"base": "keepsake_watering_can",
		"first": "这壶嘴出水细！刚发芽那几格，以前我都拿勺子一勺一勺喂。",
		"again": "正好！菜箱两头各搁一把，省得拎着满壶水跑来跑去。",
		"visit": "今天试了。浇到最后一格，手还不酸。",
		"other": "是%s呀！等我洗洗手，可不能给你留两个泥手印。",
		"another": "又是%s！这回我在标签上多画一片叶子，就分得清啦。",
	},
	"npc_ji_chen": {
		"base": "keepsake_tea_kettle",
		"first": "这把不响。坐一会儿吧，别让我忘了看水。",
		"repaired": "刚修好就送回来？……行。你先坐，我去洗两个杯子。",
		"again": "这下能一壶泡茶，一壶晾白水了。你喝哪壶？",
		"visit": "这回我没忘看水。倒是洗了三个杯子。多的那个先放着。",
		"event": "relation_old_route",
		"after": "这回我没忘看水。倒是洗了三个杯子。船老大嫌这杯小。",
		"other": "%s，我记下了。哪儿捞的？……慢慢想，不急。",
		"another": "又一件%s。这回我把两件分开记，免得对不上。",
	},
	"npc_nan_zhi": {
		"base": "keepsake_toy_boat",
		"first": "船底怎么磨了两道？哦，懂了。以前的小船，没下过海，净在窗台上跑。",
		"again": "两艘船，嘿。窗台这头算码头，那头也得有一个。",
		"visit": "给它垫了片布。再跑也不刮窗台了。",
		"other": "%s啊。来，搁这儿。我把架子上的木屑扫干净。",
		"another": "又一件%s？我量量，挨着摆还够不够宽。",
	},
	"npc_bai_shi": {
		"base": "keepsake_lantern",
		"first": "这圈烟印说明它挂得低。谁家门口？这个先空着。谢谢你没把印子擦掉。",
		"again": "两盏放在一起才看得清。你瞧，烟印一高一低。",
		"visit": "昨天有人说像自家的。我让人回去找张旧照，咱们再认。",
		"other": "%s。收到了，日期写在这儿。来，看看我写得对不对。",
		"another": "又一件%s，得另起一行。名字一样，来历未必一样。",
	},
	"npc_hua_yi": {
		"base": "keepsake_vase",
		"first": "口这么窄，正好省花。一枝就立得住。你等一下，我拿枝短的比给你看。",
		"again": "这只摆到窗子那头去。两枝花隔着窗台也能打个招呼。",
		"visit": "短的那枝又长了半截。你说怪不怪？",
		"other": "%s！送我的？等我把花往旁边挪挪，给它腾个好地方。",
		"another": "又带了%s来！我换根颜色不一样的缎带，给它们配一对。",
	},
	"npc_bao_he": {
		"base": "keepsake_piggy_bank",
		"first": "这只我见过同款的。小孩来买糖，倒了半天，倒出来一颗扣子。糖？我先记账了。",
		"again": "这只收零钱，那只收扣子。往后可不会再算错账了。",
		"visit": "账平了。那孩子后来给我缝了颗扣子。",
		"other": "%s，收到。这个不进货单，归我自己。谢谢啦。",
		"another": "又一件%s，我点清了。都留着，不上架。",
	},
}

static func favorite(npc_id: String) -> String:
	return str(LINES.get(npc_id, {}).get("base", ""))

static func reply(npc_id: String, item_id: String, repeated: bool) -> String:
	var lines: Dictionary = LINES[npc_id]
	var item := Items.get_item(item_id)
	if item.base_id != lines.base:
		return (lines.another if repeated else lines.other) % Items.definition_label(item.base_id)
	if repeated: return lines.again
	return lines.get("repaired", lines.first) if item.condition == "repaired" else lines.first

static func revisit(npc_id: String, memories: Dictionary, seen: Dictionary, day: int, last_talk: int) -> String:
	var lines: Dictionary = LINES[npc_id]
	var repaired := Items.keepsake_id(lines.base, "repaired")
	var given := maxi(int(memories.get(lines.base, 0)), int(memories.get(repaired, 0)))
	if given < 1 or given > day: return ""
	var story_day := int(seen.get(lines.get("event", ""), {}).get("day", 0))
	var after := story_day > 0 and story_day <= day
	# 先听完自动日常再见到问候的当天仍可读；此后让位给原问候。新读完的相关故事可再提一次。
	var since := maxi(given, story_day) if after else given
	if since < last_talk and last_talk < day: return ""
	return lines.after if after else lines.visit
