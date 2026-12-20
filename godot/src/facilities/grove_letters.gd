extends RefCounted
## Notes tucked inside the same letter. No inbox, claim flag or attendance record.
const REPAIRS := {
	"west":"扫西边的碎砖时，底下有两道粉笔印。以前有人在这儿量过身高呢。",
	"center":"少一块砖。底下的泥还湿着，我拿手心捂了一会儿，没舍得盖上。",
	"east":"东边那块地干了。我坐在上面吃了早饭，面包屑让一只鸟叼走了。",
	"greenhouse_floor":"温室的地平了。太阳一出来，地上有一小块跟被窝一样暖。",
	"tower_floor":"我找到了旧水塔底下的排水口。下回下雨，这点水留给树。",
	"house":"屋里那扇窗能推开了。我翻出一块旧蓝布，洗了三遍，还有点咸。",
	"greenhouse":"我擦完一面玻璃，回头一看，鸟也在玻璃那头歪着脑袋看我。",
	"tower":"水塔接住了第一桶水。滴答，滴答。今晚屋里多了个钟。"
}
# Each entry follows a night of care. Late gifts do not rewind the age of the animals.
const POSTCARDS := {
	1:[
		["趁太阳还在","那块旧蓝布晾在楼下了。等它干透，给筏子上的两位留个软地方。","line"]],
	2:[
		["床单短了一截","小的踩了一脚蓝布，没走。大的在旁边坐了好久，最后也把爪子收了进去。","cats"],
		["那块白补丁","昨晚蓝布勾破了。我缝了块白布，刚放下，就多了个小爪印。洗不洗呢？","cats"],
		["先别洗了","我下楼去收毯子，它俩挤在一块儿睡着了。算了，连那个脚印也一起留下吧。","cats"]],
	3:[
		["轮到它吃饭了","一只守着窝，另一只才肯低头吃。两只换班的时候，会轻轻碰一下嘴。","nest"],
		["栏杆上的小点","给鸟送早饭，袖子叫藤须牵住了。低头一瞧，叶子底下全是小花苞。","flowers"],
		["两种颜色","一颗像浅滩的沙，一颗像退潮的水。你说，先出壳的会是哪一颗？","nest"],
		["楼下也在听","我把耳朵贴在树干上。楼下那两位见我不动，也一声不吭地等着。","cats"],
		["嗒，嗒","端走空碟时，听见窝里轻轻响了一下。我也在树干上敲了两下。那头又回了一声。","nest"]],
	4:[
		["第一朵朝着海","你寄来的蓝星花，我分了一枝在梯口。花一开就朝外，跟我等船时一个方向。","flowers"],
		["差一点就够到了","小的踮着脚去够巢边那片叶子。大的往旁边挪了一点，给它腾地方。","nest"],
		["蓝色又往下走了","今天下楼，走到一半才闻到花香。明天我还从这边走。","flowers"],
		["多摆一个位置","木板还剩一截，蓝布也还剩一角。拼在一起，正好够两个人趴着看海。","table"],
		["一张旧船帆","把桌布翻过来才看见一道旧缝线。原来这块蓝布，也曾经带人回过家。","table"],
		["尝一口","番茄熬出红油了。我盛了两碗。先给你那碗吹了吹，才想起来你还在海上。","table"],
		["明天会飞吗","风一吹，小的就跟着扑扇。我去把梯口的灯擦亮一点，万一它飞得太远呢。","nest"]]
}
const HOME := [
	["有一盏灯没关","收拾碗的时候，我看见远处有一条很小的船。就让这盏灯再亮一会儿吧。","windows"],
	["一根白羽毛","今天早上，桌上多了一根白羽毛。你猜，它们是不是也知道这儿给谁留着座？","table"],
	["不用带东西","那两只又把蓝毯挤到一边去了。抽空来坐坐吧，什么也不用带。","cats"],
	["回家的路","从前要数浮标才找得着家。现在远远看见一串蓝花，就知道该往哪儿划了。","flowers"],
	["又有人找地方了","今早又有只鸟衔着草绕了好几圈。这回我没着急。树上空着的枝杈，还有好多。","nest"]]

static func repair(parts: Array) -> String:
	return REPAIRS.get(parts.back(),"") if not parts.is_empty() else ""

static func today(life: Dictionary) -> Array:
	if life.stage == 5 and life.days>0: return HOME[(life.days-1)%HOME.size()]
	if life.wait>0 and POSTCARDS.has(life.stage):
		var pages: Array = POSTCARDS[life.stage]
		return pages[mini(life.wait-1,pages.size()-1)]
	return []
