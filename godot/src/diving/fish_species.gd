extends RefCounted
## 家园海底鱼群的外观预设。每条 = 一套配色 + 一套游动曲线 + 体型。
##
## 游动曲线常量与 `tools/blender/underwater_fish/build_fish.py` 的 SWIM_PROFILES 同名同值：
## FBX 里的骨骼动画和着色器里的 GPU 摆尾用的是同一条解析曲线，改一处必须同时改两边。
##
## 配色口径：水下红光被吸收得最狠，暖色会被水色洗掉一档饱和度，
## 所以身体色都往高饱和推、腹部留白，屏幕上才不会读成一团灰。

const SWIM := {
	"cruise": {"cycles": 2.0, "period": 1.0, "amp": 0.075, "wavenumber": 0.85, "envelope": 1.8, "bob": 0.012},
	"dart": {"cycles": 3.0, "period": 0.5, "amp": 0.110, "wavenumber": 1.10, "envelope": 1.5, "bob": 0.0},
	"idle": {"cycles": 2.0, "period": 2.4, "amp": 0.030, "wavenumber": 0.60, "envelope": 2.2, "bob": 0.020},
}

## species id → 预设。length 是体长（米），asset 的体长为 1 m。
##
## 三个维度是刻意拉开的（用户要「种类多一些，主要是色彩和大小」）：
##   · **体长 0.13 → 1.16 m，跨度约 8.9 倍**。最初 6 种只有 0.24–0.42（1.75 倍），
##     摆在 60 m 外的远景里全是同一个大小的点，读不出层次。
##   · **色相铺满** 黄 / 橙 / 红 / 玫红 / 紫 / 蓝 / 青 / 绿 / 银白 / 深蓝黑。
##   · **体型（`shape`）四个档**：修长 / 标准 / 高身 / 圆胖 —— 见 `body_shape()`。
##   · **固有色保持（`glow`）**：暖色鱼在水下会被洗成暗褐，见 `apply()` 的注释。
##
## ⚠️ 暖色（红 / 玫红 / 橙）只适合浅水层：红光在水里被吸收得最狠，
## 放到 60 m 以下会被洗成暗褐。所以布置路线时暖色鱼放 y > 50，
## 冷色（蓝 / 绿 / 银 / 深色）才下到街区那一层 —— 既合物理，也分出了层次。
## （`glow` 是对这个物理限制的**卡通化补偿**，不是绕过：暖色鱼靠它保住色相，
## 但仍然不放到深水层 —— 那里即使加发光，红色也会与环境色打架。）
const SPECIES := {
	# ---------------------------------------------------------------- 迷你（0.13–0.15 m）
	"lemon_tetra": {
		"label": "柠檬灯鱼",
		"body": Color(1.0, 0.92, 0.10), "belly": Color(1.0, 1.0, 0.82),
		"fin": Color(1.0, 0.55, 0.10), "stripe": Color(0.10, 0.45, 0.85),
		"stripe_amount": 0.5, "stripe_frequency": 2.0,
		"swim": "dart", "length": 0.13,
		"glow": 0.85,
		"shape": Vector3(0.80, 0.85, 1.0),
	},
	"rose_sprite": {
		"label": "玫红小鲷",
		"body": Color(1.0, 0.20, 0.48), "belly": Color(1.0, 0.78, 0.84),
		"fin": Color(0.95, 0.10, 0.36), "stripe": Color(1.0, 0.92, 0.95),
		"stripe_amount": 0.4, "stripe_frequency": 3.0,
		"swim": "idle", "length": 0.15,
		"glow": 0.80,
		"shape": Vector3(0.85, 1.0, 1.0),
	},
	"azure_goby": {
		"label": "蓝纹虾虎",
		"body": Color(0.16, 0.52, 0.96), "belly": Color(0.80, 0.92, 1.0),
		"fin": Color(0.30, 0.86, 0.96), "stripe": Color(0.04, 0.12, 0.40),
		"stripe_amount": 0.55, "stripe_frequency": 4.0,
		"swim": "idle", "length": 0.16,
		"glow": 0.00,
		"shape": Vector3(1.05, 0.90, 1.0),
	},
	# ---------------------------------------------------------------- 小（0.20–0.26 m）
	"sunset_butterfly": {
		"label": "落日蝶鱼",
		"body": Color(1.0, 0.72, 0.08), "belly": Color(1.0, 0.94, 0.70),
		"fin": Color(1.0, 0.42, 0.04), "stripe": Color(0.08, 0.08, 0.10),
		"stripe_amount": 0.85, "stripe_frequency": 2.0,
		"swim": "idle", "length": 0.20,
		"glow": 0.85,
		"shape": Vector3(0.55, 1.28, 1.0),
	},
	"gold_anthias": {
		"label": "金花鮨",
		"body": Color(1.0, 0.80, 0.16), "belly": Color(1.0, 0.95, 0.72),
		"fin": Color(0.62, 0.24, 0.86), "stripe": Color(1.0, 0.45, 0.12),
		"stripe_amount": 0.4, "stripe_frequency": 3.0,
		"swim": "cruise", "length": 0.22,
		"glow": 0.85,
		"shape": Vector3(0.90, 0.95, 1.0),
	},
	"mint_chromis": {
		"label": "薄荷光鳃鱼",
		"body": Color(0.24, 0.86, 0.76), "belly": Color(0.80, 0.98, 0.94),
		"fin": Color(0.40, 0.94, 0.84), "stripe": Color(0.06, 0.40, 0.50),
		"stripe_amount": 0.35, "stripe_frequency": 5.0,
		"swim": "idle", "length": 0.24,
		"glow": 0.00,
	},
	"clown_reef": {
		"label": "小丑鱼",
		"body": Color(1.0, 0.44, 0.08), "belly": Color(1.0, 0.62, 0.20),
		"fin": Color(1.0, 0.40, 0.06), "stripe": Color(1.0, 1.0, 1.0),
		"stripe_amount": 0.95, "stripe_frequency": 3.0,
		"swim": "idle", "length": 0.26,
		"glow": 0.90,
	},
	# ---------------------------------------------------------------- 中（0.30–0.46 m）
	"violet_anthias": {
		"label": "紫花鮨",
		"body": Color(0.78, 0.34, 0.86), "belly": Color(1.0, 0.66, 0.72),
		"fin": Color(1.0, 0.52, 0.30), "stripe": Color(0.42, 0.14, 0.60),
		"stripe_amount": 0.45, "stripe_frequency": 2.0,
		"swim": "cruise", "length": 0.30,
		"glow": 0.55,
	},
	"amber_damselfish": {
		"label": "琥珀雀鲷",
		"body": Color(1.0, 0.56, 0.10), "belly": Color(1.0, 0.90, 0.72),
		"fin": Color(1.0, 0.38, 0.06), "stripe": Color(0.10, 0.24, 0.62),
		"stripe_amount": 0.0, "stripe_frequency": 4.0,
		"swim": "cruise", "length": 0.34,
		"glow": 0.80,
	},
	"ocean_angelfish": {
		"label": "蓝纹神仙鱼",
		"body": Color(0.14, 0.30, 0.95), "belly": Color(0.86, 0.94, 1.0),
		"fin": Color(1.0, 0.84, 0.12), "stripe": Color(0.96, 0.98, 1.0),
		"stripe_amount": 0.8, "stripe_frequency": 3.0,
		"swim": "cruise", "length": 0.36,
		"glow": 0.00,
		"shape": Vector3(0.55, 1.30, 1.0),
	},
	"silver_fusilier": {
		"label": "银梅鲷",
		"body": Color(0.62, 0.80, 0.88), "belly": Color(0.92, 0.97, 0.98),
		"fin": Color(0.96, 0.86, 0.30), "stripe": Color(0.98, 0.78, 0.14),
		"stripe_amount": 0.55, "stripe_frequency": 1.0,
		"swim": "dart", "length": 0.38,
		"glow": 0.00,
	},
	"emerald_wrasse": {
		"label": "翠绿隆头鱼",
		"body": Color(0.10, 0.78, 0.42), "belly": Color(0.72, 0.98, 0.80),
		"fin": Color(0.98, 0.90, 0.20), "stripe": Color(0.06, 0.30, 0.72),
		"stripe_amount": 0.5, "stripe_frequency": 2.0,
		"swim": "cruise", "length": 0.40,
		"glow": 0.00,
		"shape": Vector3(1.0, 0.95, 1.0),
	},
	"blue_tang": {
		"label": "蓝吊",
		"body": Color(0.10, 0.42, 0.92), "belly": Color(0.42, 0.74, 0.96),
		"fin": Color(0.98, 0.86, 0.16), "stripe": Color(0.04, 0.08, 0.24),
		"stripe_amount": 0.75, "stripe_frequency": 1.0,
		"swim": "cruise", "length": 0.42,
		"glow": 0.00,
	},
	"crimson_snapper": {
		"label": "深红笛鲷",
		"body": Color(0.92, 0.10, 0.14), "belly": Color(1.0, 0.80, 0.78),
		"fin": Color(1.0, 0.62, 0.10), "stripe": Color(1.0, 0.95, 0.90),
		"stripe_amount": 0.3, "stripe_frequency": 1.0,
		"swim": "cruise", "length": 0.46,
		"glow": 0.90,
		"shape": Vector3(1.12, 1.10, 1.0),
	},
	# ---------------------------------------------------------------- 大（0.68–1.16 m）
	"jade_trevally": {
		"label": "翠玉鲹",
		"body": Color(0.46, 0.82, 0.70), "belly": Color(0.90, 0.98, 0.95),
		"fin": Color(0.96, 0.86, 0.24), "stripe": Color(0.10, 0.34, 0.44),
		"stripe_amount": 0.35, "stripe_frequency": 6.0,
		"swim": "dart", "length": 0.68,
		"glow": 0.00,
		"shape": Vector3(0.70, 0.68, 1.0),
	},
	"midnight_barracuda": {
		"label": "午夜梭鱼",
		"body": Color(0.08, 0.14, 0.34), "belly": Color(0.78, 0.88, 0.94),
		"fin": Color(0.16, 0.56, 0.72), "stripe": Color(0.70, 0.84, 0.92),
		"stripe_amount": 0.5, "stripe_frequency": 7.0,
		"swim": "dart", "length": 0.82,
		"glow": 0.00,
		"shape": Vector3(0.52, 0.50, 1.0),
	},
	"silver_kingfish": {
		"label": "银鲹王",
		"body": Color(0.80, 0.88, 0.94), "belly": Color(0.97, 0.99, 1.0),
		"fin": Color(1.0, 0.82, 0.14), "stripe": Color(0.22, 0.34, 0.52),
		"stripe_amount": 0.4, "stripe_frequency": 1.0,
		"swim": "cruise", "length": 1.16,
		"glow": 0.00,
		"shape": Vector3(0.62, 0.62, 1.0),
	},
}

const SPECIES_ORDER: Array[String] = [
	"lemon_tetra", "rose_sprite", "azure_goby", "sunset_butterfly", "gold_anthias",
	"mint_chromis", "clown_reef", "violet_anthias", "amber_damselfish", "ocean_angelfish",
	"silver_fusilier", "emerald_wrasse", "blue_tang", "crimson_snapper", "jade_trevally",
	"midnight_barracuda", "silver_kingfish",
]


static func has_species(id: String) -> bool:
	return SPECIES.has(id)


static func get_species(id: String) -> Dictionary:
	if not SPECIES.has(id):
		push_error("未知鱼种 %s，回退到 amber_damselfish" % id)
		return SPECIES["amber_damselfish"]
	return SPECIES[id]


static func get_swim(id: String) -> Dictionary:
	var key: String = get_species(id).get("swim", "cruise")
	return SWIM.get(key, SWIM["cruise"])


## 体型（相对归一化网格的非等比缩放）：x = 体侧、y = 背腹、z = 体长。
##
## ⚠️ 全部鱼共用**同一份网格**（体长归一 1 m，实测体侧 0.268 × 背腹 0.424 —— 已经是
## 偏高的雀鲷体型）。所以「胖瘦 / 高矮」只能靠这个非等比缩放做出来：
##   · 修长（0.5–0.7）= 梭鱼 / 鲹，大鱼才不会读成一张大圆盘；
##   · 标准（1.0）= 雀鲷 / 光鳃鱼；
##   · 高身（1.3）= 蝶鱼 / 神仙鱼；
##   · 圆胖（1.1）= 笛鲷。
##
## z 恒为 1.0：**体长轴不参与体型**，所以「体长」在任何鱼种上都精确等于 `length`，
## 间距判据与验收里的体长断言才有唯一口径。
static func body_shape(id: String) -> Vector3:
	var shape: Variant = get_species(id).get("shape", Vector3.ONE)
	return shape as Vector3


## 游动速率倍率：小鱼摆得快、大鱼摆得慢，锚点 0.34 m = 1.0（原有 6 种的口径不变）。
##
## 1.16 m 的鱼若按 2 Hz 摆尾会显得很慌张 —— 真实鱼类的摆尾频率大致随体长的
## -0.6 次方下降，所以这里用 `pow(0.34 / length, 0.6)` 拟合。
##
## ⚠️ 实现上**只改 `swim_period`**（= 基准周期 / 倍率），着色器与 FBX 用的仍是同一条
## 解析曲线，只是播放速度不同 —— 不需要为每个体长档在 Blender 里多出一套动画。
static func swim_rate(id: String) -> float:
	var length := float(get_species(id)["length"])
	return clampf(pow(0.34 / maxf(length, 0.01), 0.6), 0.35, 1.6)


## 把预设写进一份 ShaderMaterial。逐鱼种一份材质（17 份），不按个体建材质。
##
## ⚠️ `color_preserve` 是**固有色保持**，不是「发光」：
## 12-10 实拍里暖色鱼全被水色洗掉了 —— 深红笛鲷读成暗红褐、琥珀雀鲷读成暗橙、
## 落日蝶鱼读成芥末黄。根因是水下太阳光偏青、红通道本来就少，
## 暖色只靠 `ALBEDO × 引擎光照` 拿不到足够的红。
##
## 口径：暖色鱼给 0.55–0.90，冷色鱼（银 / 蓝 / 绿 / 青 / 深色）给 0。
## 冷色本来就读得清楚，再加会变成不受环境影响的发光体、失去体积感。
## 这是卡通口径（与「身体色往高饱和推、腹部留白」同向），不是物理写实。
##
## ⚠️ 0.30–0.45 实测不够：`tools/_probe_fish_color.gd` 量化出来主色饱和度只保住三到六成
## （金花鮨 32%、深红笛鲷 44%）。上调到 0.55–0.90 后保住 58%–80%。
## ⚠️ 别再往上抬：glow 超过 1 鱼就成了不受环境影响的发光体，逆光面也亮。
static func apply(mat: ShaderMaterial, id: String) -> void:
	var species := get_species(id)
	var swim := get_swim(id)
	mat.set_shader_parameter("body_color", species["body"])
	mat.set_shader_parameter("belly_color", species["belly"])
	mat.set_shader_parameter("fin_color", species["fin"])
	mat.set_shader_parameter("stripe_color", species["stripe"])
	mat.set_shader_parameter("stripe_amount", float(species["stripe_amount"]))
	mat.set_shader_parameter("stripe_frequency", float(species["stripe_frequency"]))
	mat.set_shader_parameter("color_preserve", float(species.get("glow", 0.0)))
	mat.set_shader_parameter("swim_cycles", float(swim["cycles"]))
	mat.set_shader_parameter("swim_period", float(swim["period"]) / swim_rate(id))
	mat.set_shader_parameter("swim_amp", float(swim["amp"]))
	mat.set_shader_parameter("swim_wavenumber", float(swim["wavenumber"]))
	mat.set_shader_parameter("swim_envelope_power", float(swim["envelope"]))
	mat.set_shader_parameter("bob_amp", float(swim["bob"]))
	mat.set_shader_parameter("bob_cycles", 1.0)
