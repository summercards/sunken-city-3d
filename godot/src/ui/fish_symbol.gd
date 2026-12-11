extends RefCounted
## 鱼种图标的程序化绘制：按物品表的 `fish_shape` 定体型、色取物品表的 `color`。
##
## 为什么不每种鱼做一张 PNG：80 种鱼各一张要 80 张贴图，而它们之间的差别只有体型
## 和颜色两样 —— 体型只有 9 种，颜色就在物品表里。手绘贴图留给通用图标
## （`item_fish.png`），具体鱼种走这里，改鱼种表 / 物品表就能改图标。
##
## 为什么是独立的 `draw(canvas, ...)` 而不是绑在某个控件的 `_draw` 里：
## 同一个图标要在三个地方画 —— 背包 / 口袋格子（`ac_icon.gd`，Button 子类）、
## 图鉴格子与详情页（`notebook.gd`，TextureRect）、以及任何以后新加的图标宿主。
## 绑死在 Button 里的话图鉴页拿不到，80 种鱼在图鉴里会是空白图标
## （2026-12-09 实测发现的缺口）。
const ItemDB := preload("res://src/inventory/item_db.gd")
const Cozy := preload("res://src/ui/cozy_ui.gd")
const INK := Cozy.INK


## 在 `canvas` 上以 `p` 为中心画 `id` 这条鱼的图标。`scale` 1.0 时占约 72 px 见方。
static func draw(canvas: CanvasItem, id: String, p: Vector2, scale := 1.0) -> void:
	var body := ItemDB.color(id)
	var belly := body.lightened(0.42)
	var dark := body.darkened(0.22)
	var shape := str(ItemDB.get_item(id).get("fish_shape", "fish"))
	var at := func(x: float, y: float) -> Vector2:
		return p + Vector2(x, y) * scale
	match shape:
		"squid":
			# 头足：尖顶朝前（上），一排触腕朝下。
			_polygon(canvas, PackedVector2Array([at.call(0, -27), at.call(13, -6), at.call(9, 8), at.call(-9, 8), at.call(-13, -6)]), body, scale)
			for i in 5:
				var x := -12.0 + i * 6.0
				_line(canvas, at.call(x, 8), at.call(x * 1.25, 26), dark, 4.0 * scale)
			_circle(canvas, at.call(-6, -4), 3.0 * scale, INK)
			_circle(canvas, at.call(6, -4), 3.0 * scale, INK)
		"crab":
			# 甲壳：横椭圆身 + 两只螯 + 六条腿。
			_arc(canvas, at.call(-22, -4), 9.0 * scale, PI * 0.5, PI * 1.9, dark, 6.0 * scale)
			_arc(canvas, at.call(22, -4), 9.0 * scale, -PI * 0.9, PI * 0.5, dark, 6.0 * scale)
			for i in 3:
				var y := 6.0 + i * 6.0
				_line(canvas, at.call(-14, y), at.call(-26, y + 8), dark, 4.0 * scale)
				_line(canvas, at.call(14, y), at.call(26, y + 8), dark, 4.0 * scale)
			var shell := PackedVector2Array()
			for point in 40:
				shell.append(at.call(cos(TAU * point / 40.0) * 20.0, sin(TAU * point / 40.0) * 13.0))
			_polygon(canvas, shell, body, scale)
			_circle(canvas, at.call(-7, -5), 3.0 * scale, INK)
			_circle(canvas, at.call(7, -5), 3.0 * scale, INK)
		"seahorse":
			# 海马：S 形身 + 卷尾 + 头冠。
			_arc(canvas, at.call(4, -10), 9.0 * scale, PI * 0.9, PI * 2.1, body, 11.0 * scale)
			_line(canvas, at.call(-4, -4), at.call(2, 12), body, 13.0 * scale)
			_arc(canvas, at.call(4, 20), 8.0 * scale, PI * 0.4, PI * 1.9, body, 8.0 * scale)
			_line(canvas, at.call(-13, -13), at.call(-24, -10), body, 7.0 * scale)
			_line(canvas, at.call(-4, -19), at.call(2, -27), dark, 4.0 * scale)
			_circle(canvas, at.call(-9, -13), 2.5 * scale, INK)
		"shell":
			# 贝壳 / 海胆：一枚带放射纹的扇贝。
			var pts := PackedVector2Array([at.call(0, 22)])
			for i in 17:
				pts.append(at.call(cos(PI + i * PI / 16.0) * 26.0, sin(PI + i * PI / 16.0) * 26.0))
			_polygon(canvas, pts, body, scale)
			for i in 5:
				_line(canvas, at.call(0, 18), at.call(cos(PI + 0.3 + i * 0.63) * 22.0, sin(PI + 0.3 + i * 0.63) * 22.0), belly, 2.0 * scale)
		"round":
			# 河豚 / 箱鲀：圆身 + 小尾 + 刺。
			_polygon(canvas, PackedVector2Array([at.call(-20, 0), at.call(-33, -11), at.call(-33, 11)]), dark, scale)
			var ball := PackedVector2Array()
			for point in 48:
				ball.append(at.call(cos(TAU * point / 48.0) * 22.0, sin(TAU * point / 48.0) * 20.0))
			_polygon(canvas, ball, body, scale)
			_circle(canvas, at.call(3, 5), 12.0 * scale, belly)
			for i in 8:
				var a := TAU * i / 8.0
				_line(canvas, at.call(cos(a) * 21.0, sin(a) * 21.0), at.call(cos(a) * 27.0, sin(a) * 27.0), dark, 3.0 * scale)
			_circle(canvas, at.call(11, -6), 3.5 * scale, INK)
		"flat":
			# 比目鱼 / 鳐：俯视的菱形宽身 + 细尾。
			_line(canvas, at.call(-18, 0), at.call(-34, 0), dark, 4.0 * scale)
			var diamond := PackedVector2Array()
			for point in 48:
				diamond.append(at.call(cos(TAU * point / 48.0) * 27.0, sin(TAU * point / 48.0) * 19.0))
			_polygon(canvas, diamond, body, scale)
			_line(canvas, at.call(-8, -13), at.call(10, -13), dark, 2.0 * scale)
			_circle(canvas, at.call(17, -6), 3.0 * scale, INK)
			_circle(canvas, at.call(17, 6), 3.0 * scale, INK)
		"long":
			# 细长型（鳗 / 带鱼 / 针鱼）：一条波浪身。
			var wave := PackedVector2Array()
			for i in 24:
				var t := i / 23.0
				wave.append(at.call(lerpf(-30.0, 30.0, t), sin(t * TAU * 1.25) * 8.0))
			_polyline(canvas, wave, dark, 13.0 * scale)
			_polyline(canvas, wave, body, 9.0 * scale)
			_circle(canvas, at.call(23, -4), 2.8 * scale, INK)
		"fin":
			# 背鳍型（鲨 / 翻车鱼）：鱼身 + 一片高出背脊的三角鳍。
			_polygon(canvas, PackedVector2Array([at.call(-26, 2), at.call(-36, -9), at.call(-36, 12)]), dark, scale)
			var shark := PackedVector2Array()
			for point in 48:
				shark.append(at.call(cos(TAU * point / 48.0) * 28.0, sin(TAU * point / 48.0) * 10.0 + 4.0))
			_polygon(canvas, shark, body, scale)
			_polygon(canvas, PackedVector2Array([at.call(-8, -4), at.call(4, -26), at.call(10, -4)]), dark, scale)
			_circle(canvas, at.call(19, 0), 2.8 * scale, INK)
		_:
			# 普通鱼：椭圆身 + 三角尾 + 背鳍。
			_polygon(canvas, PackedVector2Array([at.call(-18, 0), at.call(-33, -12), at.call(-33, 12)]), dark, scale)
			var fish_shape := PackedVector2Array()
			for point in 48:
				fish_shape.append(at.call(cos(TAU * point / 48.0) * 24.0, sin(TAU * point / 48.0) * 13.0))
			_polygon(canvas, fish_shape, body, scale)
			_circle(canvas, at.call(4, 5), 10.0 * scale, belly)
			_polygon(canvas, PackedVector2Array([at.call(-6, -11), at.call(6, -21), at.call(12, -10)]), dark, scale)
			_circle(canvas, at.call(14, -4), 3.0 * scale, INK)


## 剪影版：同一个体型，但整条涂成一种颜色、不给花色。
##
## 图鉴里未钓到的鱼用它：体型与花色都要钓上来才知道（正文也是这么写的），
## 画成彩色就自相矛盾，也丢了「钓上来那一刻才认出来」的乐趣。
## 体型仍然按 `fish_shape` 走 —— 玩家靠影子大小和体型猜「这条可能是条鳗」，
## 这正是钓鱼的乐趣所在，不是剧透。
static func draw_silhouette(canvas: CanvasItem, id: String, p: Vector2, scale := 1.0) -> void:
	var tone := Cozy.DIM
	var shape := str(ItemDB.get_item(id).get("fish_shape", "fish"))
	var at := func(x: float, y: float) -> Vector2:
		return p + Vector2(x, y) * scale
	match shape:
		"squid":
			_polygon(canvas, PackedVector2Array([at.call(0, -27), at.call(13, -6), at.call(9, 8), at.call(-9, 8), at.call(-13, -6)]), tone, scale)
			for i in 5:
				var x := -12.0 + i * 6.0
				_line(canvas, at.call(x, 8), at.call(x * 1.25, 26), tone, 4.0 * scale)
		"crab":
			_arc(canvas, at.call(-22, -4), 9.0 * scale, PI * 0.5, PI * 1.9, tone, 6.0 * scale)
			_arc(canvas, at.call(22, -4), 9.0 * scale, -PI * 0.9, PI * 0.5, tone, 6.0 * scale)
			for i in 3:
				var y := 6.0 + i * 6.0
				_line(canvas, at.call(-14, y), at.call(-26, y + 8), tone, 4.0 * scale)
				_line(canvas, at.call(14, y), at.call(26, y + 8), tone, 4.0 * scale)
			var shell := PackedVector2Array()
			for point in 40:
				shell.append(at.call(cos(TAU * point / 40.0) * 20.0, sin(TAU * point / 40.0) * 13.0))
			_polygon(canvas, shell, tone, scale)
		"seahorse":
			_arc(canvas, at.call(4, -10), 9.0 * scale, PI * 0.9, PI * 2.1, tone, 11.0 * scale)
			_line(canvas, at.call(-4, -4), at.call(2, 12), tone, 13.0 * scale)
			_arc(canvas, at.call(4, 20), 8.0 * scale, PI * 0.4, PI * 1.9, tone, 8.0 * scale)
			_line(canvas, at.call(-13, -13), at.call(-24, -10), tone, 7.0 * scale)
			_line(canvas, at.call(-4, -19), at.call(2, -27), tone, 4.0 * scale)
		"shell":
			var pts := PackedVector2Array([at.call(0, 22)])
			for i in 17:
				pts.append(at.call(cos(PI + i * PI / 16.0) * 26.0, sin(PI + i * PI / 16.0) * 26.0))
			_polygon(canvas, pts, tone, scale)
		"round":
			_polygon(canvas, PackedVector2Array([at.call(-20, 0), at.call(-33, -11), at.call(-33, 11)]), tone, scale)
			var ball := PackedVector2Array()
			for point in 48:
				ball.append(at.call(cos(TAU * point / 48.0) * 22.0, sin(TAU * point / 48.0) * 20.0))
			_polygon(canvas, ball, tone, scale)
			for i in 8:
				var a := TAU * i / 8.0
				_line(canvas, at.call(cos(a) * 21.0, sin(a) * 21.0), at.call(cos(a) * 27.0, sin(a) * 27.0), tone, 3.0 * scale)
		"flat":
			_line(canvas, at.call(-18, 0), at.call(-34, 0), tone, 4.0 * scale)
			var diamond := PackedVector2Array()
			for point in 48:
				diamond.append(at.call(cos(TAU * point / 48.0) * 27.0, sin(TAU * point / 48.0) * 19.0))
			_polygon(canvas, diamond, tone, scale)
		"long":
			var wave := PackedVector2Array()
			for i in 24:
				var t := i / 23.0
				wave.append(at.call(lerpf(-30.0, 30.0, t), sin(t * TAU * 1.25) * 8.0))
			_polyline(canvas, wave, tone, 12.0 * scale)
		"fin":
			_polygon(canvas, PackedVector2Array([at.call(-26, 2), at.call(-36, -9), at.call(-36, 12)]), tone, scale)
			var shark := PackedVector2Array()
			for point in 48:
				shark.append(at.call(cos(TAU * point / 48.0) * 28.0, sin(TAU * point / 48.0) * 10.0 + 4.0))
			_polygon(canvas, shark, tone, scale)
			_polygon(canvas, PackedVector2Array([at.call(-8, -4), at.call(4, -26), at.call(10, -4)]), tone, scale)
		_:
			_polygon(canvas, PackedVector2Array([at.call(-18, 0), at.call(-33, -12), at.call(-33, 12)]), tone, scale)
			var fish_shape := PackedVector2Array()
			for point in 48:
				fish_shape.append(at.call(cos(TAU * point / 48.0) * 24.0, sin(TAU * point / 48.0) * 13.0))
			_polygon(canvas, fish_shape, tone, scale)
			_polygon(canvas, PackedVector2Array([at.call(-6, -11), at.call(6, -21), at.call(12, -10)]), tone, scale)


## 这个 id 是不是走程序化鱼图标（而不是手绘贴图）。
##
## 只有具体的鱼种走这里；通用的「鱼」（`fish`）有手绘贴图 `item_fish.png`，优先用它。
static func handles(id: String) -> bool:
	return id.begins_with("fish_")


static func _circle(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_circle(center, radius, color, true, -1.0, true)


static func _polygon(canvas: CanvasItem, points: PackedVector2Array, color: Color, scale: float) -> void:
	canvas.draw_colored_polygon(points, color)
	var edge := points.duplicate()
	edge.append(points[0])
	canvas.draw_polyline(edge, color, 1.0 * scale, true)


static func _line(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	canvas.draw_line(from, to, color, width, true)


static func _polyline(canvas: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	canvas.draw_polyline(points, color, width, true)


static func _arc(canvas: CanvasItem, center: Vector2, radius: float, from: float, to: float, color: Color, width: float) -> void:
	canvas.draw_arc(center, radius, from, to, 16, color, width, true)
