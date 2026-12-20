extends RefCounted
## Distinguish specimens by dorsal profile, tail, crest and proportions.
const Art = preload("res://src/diving/ui/tide_icons.gd")
const P = preload("res://src/diving/ui/tide_ink.gd")
const COLORS := {"fish_mackerel":"528fac","fish_bream":"da8056","fish_surgeon":"6887b2",
	"fish_football":"438f83","fish_puffer":"d47884","fish_sea_butterfly":"9c85b9",
	"fish_ray":"5e92b6","pearl":"d47791","nutrient_mud":"899343","soil":"b17d54","seed":"75a363",
	"sea_worm":"e57453"}


static func paint(c: Control, id: String, center: Vector2, size: float, bg := P.IVORY, selected := false) -> void:
	if id.is_empty() or size <= 0: return
	var ink := P.IVORY if selected else Color(COLORS.get(id,"558fa0"))
	var m := Art.Mark.new(c,center,size,ink,bg)
	match id:
		"sea_worm":
			m.line(13,21,9,9,3)
			m.line(21,20,25,7,3)
			m.dot(9,9,3)
			m.dot(25,7,3)
			m.line(18,26,29,30,15)
			m.line(29,30,30,43,14)
			m.line(30,43,41,50,12)
			m.line(41,50,52,45,9)
			m.line(52,45,57,35,6)
			m.dot(16,26,13)
			m.dot(11,25,2,true)
			m.dot(20,25,2,true)
			m.line(26,37,33,36,3,true)
			m.line(36,49,39,44,3,true)
		"fish_mackerel":
			m.poly([3,35,14,26,24,23,35,14,35,24,49,29,61,19,57,32,61,43,48,36,34,40,29,47,24,41,12,40])
		"fish_bream":
			m.poly([4,34,13,23,20,14,23,20,30,10,33,19,41,14,42,24,49,30,60,22,58,34,60,45,49,38,39,45,30,52,16,48])
		"fish_surgeon":
			m.poly([3,35,17,19,31,10,42,9,38,21,47,30,58,21,55,35,58,47,46,39,38,46,39,56,22,49,12,42])
		"fish_football":
			m.line(30,31,25,10,10)
			m.line(35,29,44,13,10)
			m.poly([6,42,16,29,32,24,46,32,58,25,56,40,60,52,44,47,29,55,14,52])
			m.line(24,32,14,18,3)
			m.dot(11,17,5)
		"fish_puffer":
			m.poly([41,33,60,22,56,33,60,45])
			var spikes := []
			for i in 24:
				var a := Vector2.from_angle(i*PI/12)*(26 if i%2==0 else 20)
				spikes.append_array([29+a.x,32+a.y])
			m.poly(spikes)
		"fish_sea_butterfly":
			m.poly([7,35,10,21,18,12,26,8,38,8,46,12,54,21,57,35])
			for i in 4:
				var x := 15+i*11
				m.line(x,34,x+3,43,6)
				m.line(x+3,43,x-1,52+i%2*5,6)
		"fish_ray":
			m.line(31,37,37,50,5)
			m.line(37,50,49,57,4)
			m.poly([3,13,21,20,27,14,27,8,32,13,37,8,37,14,44,20,61,13,54,32,43,38,32,46,20,38,9,31])
		"pearl","shell":
			m.dot(32,20,12)
			m.poly([5,28,17,34,32,37,47,34,59,28,54,42,42,51,43,56,21,56,22,51,10,42])
		"soil","nutrient_mud": m.poly([3,50,13,32,22,29,31,15,43,18,50,31,56,34,61,50])
		"seed","tomato_seed","lettuce_seed","pumpkin_seed":
			m.line(31,31,31,55,5)
			m.poly([32,40,12,36,5,16,23,19,32,32,39,13,58,7,53,27])
		"wood":
			m.line(13,36,44,12,13)
			m.line(23,51,54,27,13)
		"parts":
			m.dot(32,32,22)
			for i in 8:
				var d := Vector2.from_angle(i*PI/4)*23
				m.dot(32+d.x,32+d.y,6)
			m.dot(32,32,10,true)
		"glass": m.poly([7,26,24,8,50,13,57,27,29,57])
		"rope","coins":
			m.dot(32,32,25)
			m.dot(32,32,12,true)
			if id == "rope": m.line(16,28,47,36,6)
		_:
			if id.begins_with("fish"):
				m.dot(27,32,19)
				m.poly([38,32,58,16,58,48])
			else: Art.paint(c,"shell",center,size,bg,ink)
