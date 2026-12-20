extends RefCounted
## Original image assets shared by world actions and pockets. No item state here.
const ROOT := "res://assets/ui/handdrawn/"
const ACTIONS := ["plant","water","harvest","dig","hand","bag","shipping","sleep","shop","fish","anchor","back"]
const ITEMS := ["wood","parts","rope","glass","seed","shell","fish","vegetable","tomato","pumpkin","pearl","lettuce_seed","tomato_seed","pumpkin_seed","water","coins","sea_worm"]
static var textures := {}

static func texture(kind: String, actions := false) -> Texture2D:
	var key := ("action_" if actions else "item_") + kind
	if textures.has(key): return textures[key]
	if key == "item_sea_worm":
		var image := Image.new()
		if image.load_svg_from_string(SEA_WORM, 2.0) != OK: return null
		textures[key] = ImageTexture.create_from_image(image)
		return textures[key]
	var path := ROOT + key + ".png"
	if not ResourceLoader.exists(path): return null
	textures[key] = load(path)
	return textures[key]


# Transparent pocket illustration. Same coral bands, twin antennae and kelp as the pickup.
const SEA_WORM := """
<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
<g stroke="#67453e" stroke-linecap="round" stroke-linejoin="round">
<path d="M45 74 Q13 82 6 61 Q21 62 27 66 L25 56 Q38 56 45 67 Q53 48 75 49 L68 59 Q85 56 91 61 Q84 72 71 72 L75 78 Q52 84 45 74Z" fill="#6aae7a" stroke-width="3"/>
<path d="M21 68 Q46 76 78 64" fill="none" stroke="#cde58e" stroke-width="3"/>
<path d="M24 28 L16 13 M36 24 L41 9" fill="none" stroke-width="4"/>
<circle cx="15" cy="12" r="4" fill="#ffc751" stroke-width="2.5"/>
<circle cx="41" cy="9" r="4" fill="#ffc751" stroke-width="2.5"/>
<path d="M26 34 C51 29 57 38 52 50 S65 65 78 47 Q84 40 84 50 C81 76 51 79 39 66 C31 58 39 45 27 48Z" fill="#ef7057" stroke-width="3.5"/>
<path d="M43 35 Q39 40 41 47 M39 52 L48 54 M42 65 L50 60 M54 70 L57 65 M68 68 L65 63" fill="none" stroke="#ffcc77" stroke-width="5"/>
<ellipse cx="27" cy="35" rx="18" ry="17" fill="#ff895c" stroke-width="3.5"/>
<path d="M15 30 Q18 24 25 24" fill="none" stroke="#ffd794" stroke-width="4"/>
<circle cx="19" cy="36" r="2.6" fill="#4f342b"/>
<circle cx="33" cy="34" r="2.6" fill="#4f342b"/>
<path d="M24 41 Q27 44 30 40" fill="none" stroke-width="2.3"/>
</g></svg>"""
