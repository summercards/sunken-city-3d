extends RefCounted
## Local traditions. One handwritten memory per season, replaced on the next visit in a later year.
const Clock = preload("res://src/time/world_clock.gd")
const Neighbors = preload("res://src/npc/festival_neighbors.gd")
const PROGRAM := {
	"spring":{"name":"楼顶过春节","host":"小满","icon":"flower_blue","start":1,"end":3,"hour":17,
		"invite":"海上哪有春天呀？第一盏红灯笼挂起来，就算春天到了。桌上给你留了碗筷，来吃团圆饭吧。",
		"open":"阿汐","line":"鱼头朝着门，等最后一条船回来。你来得正好，还剩一张饺子皮。",
		"ask":"最后一张红纸还空着呢。大伙儿都在等你，咱们写个什么字？",
		"answers":[["写个「归」","船老大","贴在朝海那边吧。我从外头回来，隔老远就知道有人在等。","去年那个「归」字晒成粉红色了。船老大没舍得扔，叠好夹进了航海图。"],
			["写个「满」","小满","有人喊我？噢，是满满当当的满。那再添一副碗筷，万一今晚又来一条船呢。","上回那个「满」字底下，多了一行小小的字。有人写了「碗还不够」。"]],
		"after":"锅里还温着最后一只饺子，谁晚回来谁吃。"},
	"summer":{"name":"水母回灯夜","host":"阿海","icon":"water","start":12,"end":14,"hour":19,
		"invite":"今晚带盏小灯吧。我们在楼顶数到三，一起向水面打个招呼。要是海也亮了，你可别眨眼。",
		"open":"灯伯","line":"两条小船，一条盛着西瓜，一条装着冰。猜猜今晚哪条先空？",
		"ask":"小声点，木梯边那几把小伞已经张开了。你想怎么跟它们打招呼？",
		"answers":[["亮一下手里的灯","阿海","看！最小的那只先回了你一下。后面那些才跟着亮起来。","还记得上回先回灯的那只吗？我管那一小片海叫作「你好」。"],
			["用掌心遮住灯","小花","先别挪手……你看指缝。现在亮的是海水，连你的指尖都是蓝的。","你上回用手一遮，满海的星星都出来了。今年我也带了盏能捂住的小灯。"]],
		"after":"只要还是夏夜，就去木梯下看看吧。它们总会再游回来。"},
	"autumn":{"name":"南瓜换种会","host":"豆豆","icon":"pumpkin","start":15,"end":17,"hour":16,
		"invite":"没见过树叶变黄？我把最大的南瓜搬到摊上了。来给大家挑明年要留的种子吧，空手来也行。",
		"open":"木头叔","line":"豆豆说借我两块木板，摆个小摊。你瞧，烤南瓜的香气把整条街都引来了。",
		"ask":"小花拿一袋花种换了我半只瓜。公用的种罐还空一个，咱们给哪一包留个位置？",
		"answers":[["留一把南瓜籽","豆豆","挑最鼓的那几颗。等有了瓜，咱们再把今天这桌人叫来。","你挑的那罐南瓜籽分给了六条船。最远那条托人送回来一张瓜的画像！"],
			["留一包蓝星花","小花","把罐子给我吧，我在盖子上画一朵蓝的。认不得字的人也能来换。","你留的花种分完了。好多人又来还种子，我只好再找了两只空罐子。"]],
		"after":"空罐子搁在窗边。想换种子的人，轻轻敲一下盖子就好。"},
	"winter":{"name":"浮球圣诞夜","host":"木头叔","icon":"wood","start":24,"end":26,"hour":17,
		"invite":"雪还没来，倒是捞到几个白浮球。擦一擦，摞起来，谁说咱们海上堆不了雪人？圣诞树也有了。",
		"open":"阿店","line":"我往可可里放了三朵棉花糖。瞧，杯子里下雪了。可别让雪人凑近火炉。",
		"ask":"瞧，风一吹它还点头呢。大家都给它起了名字，最后两张纸条你来抽吧。",
		"answers":[["叫它「不化」","木头叔","好啊，明年春天它还得去海上帮忙。等到冬天，我们再把不化请回来。","不化今年替我们守了整整一季渔网。今天换它休假，第一杯热茶给它。"],
			["叫它「小白船」","船老大","等绳一松，它可真能出航。小白船，明年也记得回来过圣诞啊。","小白船真回来了！认得背后这条划痕吗？那是上次咱俩用绳子勒出来的。"]],
		"after":"海上的雪人不会化。开春拆开绳结，它又能去守护渔网。"}
}
const NEW_YEAR := {
	"npc_luo_yan":"我把船头那根缆绳系了红结。过年了，连船也得穿件新衣裳。",
	"npc_mu_he":"我往红包里装了三粒生菜种。压岁钱花完就没了，这个能再长一回。",
	"npc_ji_chen":"刚潜下去，抬头一看，水面上飘着一整排红灯笼的倒影。新年好呀！",
	"npc_nan_zhi":"今年的福字我先钉四个角。去年那张刚贴好，风一吹，福就到隔壁船上去了。",
	"npc_bai_shi":"年夜这盏灯要留到天亮。有人要是赶不上饭，回来的路也得亮堂堂的。",
	"npc_hua_yi":"剪纸的时候留了几朵红梅。海风吹进窗子里，咱们也算有落花了。",
	"npc_bao_he":"今天不问买什么。来，抓一把糖。另一只手也伸过来呀！"
}
# New Year visits continue at the residents' usual places even if the player
# missed dinner. These lines must not assume a choice or a completed visit.
const NEW_YEAR_VISITS := {
	"npc_luo_yan":["豆豆说要赛船。我把茶碗洗了两回，比我那条船还干净。","红绳先不解。收工晚的远远望见，也知道年还没过完。"],
	"npc_mu_he":["我挑出两颗瓜籽，都能浮。做完小船就晾起来，开春试试发不发芽。","拜年带来的种子我分成小包了。哪包是谁家的，背面都留了名字。"],
	"npc_ji_chen":["这把小伞不会湿。是我照着水母的样子剪的，夹在新年信里正好。","白浮球要回海里了。我摸过一遍，绳子磨过的地方都还结实。"],
	"npc_nan_zhi":["有人借我的尺量瓜籽。赛船还讲究这个？给我看看。","铅笔又找不着了。这回耳朵上没有，真没有，你瞧。"],
	"npc_bai_shi":["今年第一张赛船的单子，写着两条船，只借了一只碗。","留两行给明年。那位戴红帽子的老朋友，要出海了。"],
	"npc_hua_yi":["糖瓶里的纸梅花漂了一夜。晾干了贴到信封上，还能再开一回。","红绳收好啦。明年谁家的灯笼断了提手，就来找我。"],
	"npc_bao_he":["我备了两份头彩。两颗瓜籽那么小，谁看得清谁先到呢。","收糖纸的时候摸着个硬东西。你见着木头叔，替我问问他丢了什么。"]
}
# The first two entries are the two days before opening. The third gives a
# new save (spring 1) and anyone arriving on the first morning a way to help.
const PREPARATIONS := {
	"spring":[
		["圆桌拼好啦","木头叔","雪人解开绳子，又成了两只白浮球。帮我扶一下桌沿？最后这半张桌子，就差这么一推。","小满","圆桌好呀。挤一挤，总能多坐一个人。明天到这儿来擀皮吧。"],
		["擀皮等年夜","小满","你听，楼上咚、咚、咚。隔壁船还问我们是不是在修漏水的甲板。","阿汐","是我在擀皮！我留了一小团面。明晚你来，教我捏个不漏馅的吧。"],
		["第一笼还没蒸","阿汐","试了三只，煮开了两只。最后一只我没敢下锅……","小满","先放着，傍晚五点等大家回来再包。你也来吧，还缺一盏朝海的灯。"]],
	"summer":[
		["小船上了楼","阿海","这两条小船都漏水了。船老大不许我扔，喊人帮忙抬到了楼上。","船老大","锯平了当桌子，漏水也不怕。等冰一化，还省得你倒水。"],
		["给瓜腾个舱位","船老大","我跑了半辈子船，头一回装这么多西瓜。","阿海","我在船舷边给你留了个杯子。明晚七点，来喝第一杯柠檬冰吧。"],
		["帆下等天黑","阿海","白天这块帆能挡太阳，晚上能把灯光送到木梯下面。","小花","薄荷刚摘，先闻闻。七点等水母游来，咱们再开冰。"]],
	"autumn":[
		["谁占了头一个摊","豆豆","最矮那个摊位是我的。南瓜重，滚下来也摔不疼。","木头叔","那可得给你钉条挡边。你看，它已经往我脚上滚了。"],
		["南瓜一夜长了腿","小花","昨晚只有一只瓜，今天怎么多了一排？","豆豆","早上每条船都捎来一只。明天下午四点来尝尝，我给你留块派。"],
		["苹果先摆出来","豆豆","风把麦穗吹得沙沙响，听起来有点像踩落叶。","小花","我把苹果摆到最前头，闻着甜味就能找过来。四点开市。"]],
	"winter":[
		["围炉试火","木头叔","扶稳这两块板，给炉子让个地儿。靠外那边，得留给个怕热的客人。","阿店","我知道是谁！他有两颗软木塞做的眼睛，现在还在渔网上呢。"],
		["雪人来借帽子","阿店","借来的红帽子大了一圈，套上去，眼睛都不见了。","木头叔","往上折两道，正好。蛋糕明晚再抹奶油，等大家一起看它下雪。"],
		["姜饼人排好队","木头叔","炉子还没热，雪人就站得远远的。","阿店","姜饼凉了才好画笑脸。五点开席，热可可给你留一杯。"]]
}
const PLACE := {"spring":"团圆席","summer":"双舟冰摊","autumn":"换种小集","winter":"圣诞火炉"}
const MENU := {"spring":"现包饺子 · 清蒸鱼 · 红橘","summer":"西瓜船 · 柠檬冰 · 刨冰","autumn":"烤南瓜 · 南瓜派 · 红苹果","winter":"草莓蛋糕 · 姜饼人 · 热可可"}
const DUMPLING := [["两头捏成元宝","阿汐","圆鼓鼓的，站得可稳了。船一晃，别的都倒了，就它坐在那儿。"],
	["沿边捏一圈花","小满","这一圈小褶子，跟我娘包的一样。我小时候只吃边儿，她就把花边捏得很宽。"]]
const LANTERN := [["挂一盏金鱼灯","阿海","原来鱼也能游到天上去。明早出海，我要从船上回头看一眼。"],
	["点亮星星灯","船老大","海图上可没有这颗星。下次迷路了，我就跟他们说，朝家里那颗划。"]]
const SNOWMEN := ["不化","小白船"]
const SEEDS := ["南瓜籽","蓝星花种"]
const RIDDLES := [
	["阿海","没骨头，撑把伞，夜里一闪一闪，不下雨也不收。猜猜谁呀？",
		[["发光水母","阿海","猜着了！夏天它们游来时，连我的鞋尖都是亮的。"],["船上的灯","阿海","船灯遇到浪也会晃。可这把小伞呀，能自己游走。是水母！"]]],
	["豆豆","身穿黄袄，肚里藏着一把明年的小船。菜园里找找看？",
		[["一颗橘子","豆豆","橘子也穿黄袄！我说的是南瓜，摊开手看看，这些籽像不像小船？"],["大南瓜","豆豆","答对啦。瓜籽一头尖一头圆，小时候我让它们在碗里赛船。"]]],
	["木头叔","冬天戴帽，开春下海，拆开身子，能替人看守渔网。是谁？",
		[["浮球雪人","木头叔","认出来啦！你看，白浮球上还沾着两根红毛线。"],["守夜的海鸥","木头叔","海鸥会先把鱼吃了。是那位浮球雪人呀，开春又得上工喽。"]]]
]
var _kept := {}

# A winter date stays a winter date even when the roof is ready for spring.
static func _occasion(date: Dictionary) -> String:
	return "spring" if date.season=="winter" and date.season_day>Clock.DAYS_PER_SEASON-2 else date.season

static func _until(date: Dictionary, occasion: String) -> int:
	return PROGRAM[occasion].start-date.season_day+(Clock.DAYS_PER_SEASON if date.season!=occasion else 0)

static func calendar(clock: Dictionary) -> Dictionary:
	var data := clock.duplicate()
	data.occasion = _occasion(clock)
	var event: Dictionary = PROGRAM[data.occasion]
	var days := _until(clock,data.occasion)
	data.preparing = days in [1,2] or (days==0 and clock.hour<event.hour)
	data.setup_step = (1 if days==2 else 2) if data.preparing else 3
	data.prep_index = 2-days if data.preparing else -1
	data.decorated = data.preparing or (days<=0 and clock.season_day<=event.end)
	data.festival_active = days<=0 and clock.season_day<=event.end and clock.hour>=event.hour and clock.hour<23.0
	data.glow = clock.season=="summer" and (clock.hour>=19.0 or clock.hour<5.0)
	return data

static func supper(date: Dictionary) -> Dictionary:
	return Neighbors.tonight(date,PROGRAM[date.season].start)

static func greeting(npc: String, day: int) -> String:
	var date := Clock.calendar_date(day)
	if date.season=="spring" and date.season_day<=PROGRAM.spring.end:
		if date.season_day==1: return NEW_YEAR.get(npc,"")
		return NEW_YEAR_VISITS[npc][date.season_day-2] if NEW_YEAR_VISITS.has(npc) else ""
	var occasion := _occasion(date)
	var days := _until(date,occasion)
	var speaker: String = "小满" if npc=="gardener" else preload("res://src/npc/npc_catalog.gd").get_npc(npc).get("display_name","")
	if date.season=="winter" and WATCH_SHIFT.has(date.season_day):
		return WATCH_SHIFT[date.season_day].get(speaker,"")
	if days not in [1,2]:
		var evening := supper(date)
		if not evening.is_empty(): return evening.get("hints",{}).get(speaker,"")
		return ""
	var cue: Array = PREPARATIONS[occasion][2-days]
	if speaker==cue[1]: return cue[2]
	if speaker==cue[3]: return cue[4]
	return ""

func to_dict() -> Dictionary: return _kept.duplicate(true)

func from_dict(data: Dictionary) -> void:
	_kept.clear()
	for key in data:
		var row := {}
		for field in data[key]: row[field] = int(data[key][field])
		_kept[key] = row

static func validate(data: Dictionary, day: int) -> String:
	for season in data:
		var row: Dictionary = data[season]
		if not PROGRAM.has(season) or not row.has_all(["day","choice"]): return "节庆记录不明"
		if row.size()!=2 and (season!="spring" or row.size()!=4 or not row.has_all(["dumpling","lantern"])):
			return "年节手艺记录不全"
		var saved := int(row.day)
		var date := Clock.calendar_date(saved)
		var event: Dictionary = PROGRAM[season]
		if saved>day or date.season!=season or date.season_day<event.start or date.season_day>event.end:
			return "节庆日期不符"
	return ""

func memory(season: String) -> Dictionary: return _kept.get(season,{}).duplicate()

func attended(date: Dictionary) -> bool:
	var last := memory(date.season)
	return not last.is_empty() and Clock.calendar_date(last.day).year==date.year

func finish(clock: Dictionary, start_day: int, choice: int, dumpling := -1, lantern := -1) -> bool:
	var date := calendar(clock)
	if not date.festival_active or start_day!=date.day or attended(date) or choice not in [0,1]: return false
	var row := {"day":start_day,"choice":choice}
	if date.season=="spring":
		if dumpling not in [0,1] or lantern not in [0,1]: return false
		row.dumpling = dumpling
		row.lantern = lantern
	_kept[date.season] = row
	return true

# Branch IDs are unique throughout a dialogue. Both answers return to the
# next shared beat, so a repeat click cannot skip an activity.
static func _ask(out: Array, id: String, speaker: String, line: String, answers: Array, then := "") -> void:
	var choices := []
	out.append({"id":id,"speaker":speaker,"text":line,"choices":choices})
	for i in answers.size():
		var key := id+str(i)
		choices.append({"id":key,"text":answers[i][0],"next":key})
		out.append({"id":key,"speaker":answers[i][1],"text":answers[i][2],"next":then})

func pages(date: Dictionary) -> Array:
	var event: Dictionary = PROGRAM[date.occasion]
	var last := memory(date.occasion)
	var out := []
	if date.preparing:
		var cue: Array = PREPARATIONS[date.occasion][date.prep_index]
		out.append({"id":"prep","speaker":cue[1],"text":cue[2]})
		if date.glow:
			_ask(out,"evening",cue[3],cue[4],[["去木梯边看水母","阿海","嘘，第一把小伞已经张开啦。"],
				["留在船边吹风","船老大","试试这个位子，风正好。开席那晚我给你留着。"]])
		else:
			out.append({"id":"tomorrow","speaker":cue[3],"text":cue[4]})
		return out
	if not date.festival_active:
		if not date.glow: return []
		return [{"id":"glow","speaker":"阿海","text":"看，那一小群又来了。你轻轻晃一下船灯，等一等……"}]
	if attended(date):
		var evening := supper(date)
		var trio: Array = evening.cast
		if date.season=="spring":
			var riddle: Array = RIDDLES[date.season_day-1]
			_ask(out,"riddle",trio[0][0],riddle[1],riddle[2],"neighbor1")
			for i in [1,2]:
				out.append({"id":"neighbor"+str(i),"speaker":trio[i][0],"text":trio[i][2]})
		else:
			out.append({"id":"neighbor0","speaker":trio[0][0],"text":trio[0][2]})
			var replies := []
			for answer in evening.answers:
				replies.append([answer[0],trio[2][0],answer[1]])
			_ask(out,"help",trio[1][0],trio[1][2],replies)
			# Only the current year's finished dinner can supply these names.
			# Format the new dialogue pages, never mutate the shared night data.
			var names := {"snowman":SNOWMEN[last.choice],"seed":SEEDS[last.choice]}
			for page in out: page.text = page.text.format(names)
		return out
	var introduction: String = event.line
	if not last.is_empty():
		introduction = str(event.answers[last.choice][3]).replace("去年","上回")
	out.append({"id":"welcome","speaker":event.open if last.is_empty() else event.host,"text":introduction})
	if date.season=="spring":
		_ask(out,"dumpling","阿汐","馅儿放好啦。你家里从前是怎么收口的？",DUMPLING,"lantern")
		_ask(out,"lantern","小花","这一盏留给还在海上的人。帮我挑个样子，咱们一道挂上去。",LANTERN,"ask")
	_ask(out,"ask",event.host,event.ask,event.answers)
	return out

# Daylight invitations live alongside the notebook's normal dinner invitation.
# Only the shipmaster's winter watch uses offshore beacons.
const WATCH_START := 13
const WATCH := {"name":"引航夜","host":"船老大","invite":"以前雾里找不到岸，娘就拿盏灯在门口晃。今夜换我给晚归的人留灯。",
		"early":["小花把瓶口磨圆了，木头叔在给灯做挡风罩。你看这玻璃，装过橘子糖，亮起来也是甜的。","阿店多留了一捆绳，豆豆在绳头扎了种签。明晚七点，咱们顺着签上的号把灯送出去。"]}
const WATCH_SHIFT := {
	11:{"小花":"这瓶子装过糖。我摸了两遍，口沿儿不刮手了，能做灯。","木头叔":"挡风板要留一道缝。转到船头那边试试，光还透得出来吧？"},
	12:{"阿店":"绳子多给一捆。万一晚来一条船，总不能拆人家的灯。","豆豆":"借了几张种签给浮灯。写好号再蘸点蜡，溅上水也认得。"},
	13:{"阿海":"最远那盏我去看过了。绳头压在底下，没缠着。","船老大":"顺着旧航道走一趟，回来告诉我，哪一盏看不清。"},
	14:{"小满":"今晚屋顶留一片暗的，好让鸟儿安安静静过夜。","灯伯":"今天的回船簿留了两行空白。晚回来的人也得有地方签。"}}
const SIGNALS := [
	["阿海","旧航道我下去看过了。最外头那根绳也没缠住。你想怎么招呼回来的船？",
		[["沿航道逐盏点亮","船老大","小时候我以为海上没有路。你看，这不就有了一条。"],["给远船亮一片星","阿汐","那边有人举杯子了。以前下夜班，在船上看见这片光，我就知道岸上还有热茶。"]]],
	["灯伯","小满把鸟儿睡的那边留暗了。最后这条船在找我们。回船簿上，替我记一笔？",
		[["顺着灯，一盏盏记","小满","第一盏，第二盏……听，船靠稳了。鸟儿连头都没抬。"],["一起亮，记回灯的人","阿汐","我认得那只手。隔着老远还跟咱们挥呢，今晚这壶茶有人喝啦。"]]]
]
const SHORE := [
	"屋顶还漏着风，今晚我先系了三盏浮灯。你看，最远那盏在等船。",
	"屋檐上的灯一盏挨一盏。木头叔把最亮的留在了靠海那头。",
	"小满顺着木梯系了一路灯，夜里走到水边也看得清台阶了。",
	"灯绕过下层木台，在猫窝前空了半截。小家伙们把那儿当窗户。",
	"树杈也挂上了彩饰。靠鸟巢的那一段，大家特意留暗了些。",
	"站在海上才看得全。好几扇窗外都挂了灯，连成了长长的一串。",
	"树梢、屋檐、木梯，一直亮到水里。以前只认得一扇窗，现在远远就认得这棵树。"
]

static func sea_calendar(date: Dictionary) -> Dictionary:
	var d := int(date.season_day)
	if date.season!="winter" or d<WATCH_START-2 or d>WATCH_START+1: return {}
	var left := maxi(0,WATCH_START-d)
	return {"start":WATCH_START,"end":WATCH_START+1,"days_left":left,
		"active":left==0 and date.hour>=19 and date.hour<23}

func offshore_pages(date: Dictionary, tier: int) -> Array:
	if not sea_calendar(date).get("active",false): return []
	var out := [{"id":"shore","speaker":WATCH.host,"text":SHORE[tier]}]
	var signal_row: Array = SIGNALS[date.season_day-WATCH_START]
	_ask(out,"beacon",signal_row[0],signal_row[1],signal_row[2])
	return out
