extends TextureRect
## 图标宿主：有手绘贴图就显示贴图，没有就按 `kind` 现画（花材与鱼种）。
##
## 继承 TextureRect 而不是 Control：宿主原本就是 TextureRect（`expand_mode` /
## `stretch_mode` 的缩放规则、白底剪影着色都要它），只需要在没贴图时补一层自绘。
##
## 为什么需要它：具体鱼种（`fish_xxx`）没有手绘 PNG，80 种鱼各画一张代价太高，
## 而它们之间的差别只有体型与颜色 —— 体型 9 种、颜色就在物品表里，所以走
## `fish_symbol.gd` 程序化绘制。图鉴格子与详情页原来直接用 TextureRect，
## 结果 80 种鱼在图鉴里是空白图标（2026-12-09 实测发现的缺口）。
const Art := preload("res://src/ui/illustrated_icons.gd")
const FlowerSymbol := preload("res://src/ui/flower_symbol.gd")
const FishSymbol := preload("res://src/ui/fish_symbol.gd")
const Cozy := preload("res://src/ui/cozy_ui.gd")

var kind := ""
## 画成剪影（单色、不给花色）。图鉴里未钓到的鱼用它 —— 体型与花色都要钓上来才知道。
var silhouette := false


func set_kind(value: String, as_silhouette := false) -> void:
	if value == kind and as_silhouette == silhouette:
		return
	kind = value
	silhouette = as_silhouette
	# 手绘贴图优先；没有再判断是不是程序化鱼图标，都没有就退到动作剪影。
	var art: Texture2D = Art.texture(kind)
	if art == null and not FishSymbol.handles(kind) and not FlowerSymbol.handles(kind):
		art = Art.texture(kind, true)
	texture = art
	modulate = Color.WHITE if art != null or FlowerSymbol.handles(kind) else Cozy.TEAL
	queue_redraw()


func _draw() -> void:
	if texture != null:
		return
	if FlowerSymbol.handles(kind):
		FlowerSymbol.draw(self, kind, size * 0.5, minf(size.x, size.y) / 58.0)
		return
	if not FishSymbol.handles(kind):
		return
	# 贴图按 STRETCH_KEEP_ASPECT_CENTERED 摆进本控件；程序化图标照同一套规则缩放，
	# 两者在同一个 72 px 基准里画，切换宿主时大小不会跳。
	var side := minf(size.x, size.y)
	if side <= 0.0:
		return
	if silhouette:
		FishSymbol.draw_silhouette(self, kind, size * 0.5, side / 72.0)
	else:
		FishSymbol.draw(self, kind, size * 0.5, side / 72.0)
