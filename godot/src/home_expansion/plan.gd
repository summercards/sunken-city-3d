extends RefCounted
## Stateless source of truth for the five home stages.
## ConstructionService owns level/work state; this file owns only authored progression data.
class_name HomeExpansionPlan

const MAX_RELEASED_LEVEL := 3
const MAX_DESIGNED_LEVEL := 5
const SITE_SPEC := {"name": "太阳能木屋", "zone": "zone1", "max_level": MAX_RELEASED_LEVEL,
	"costs": [{"coins": 20, "wood": 4, "parts": 2}, {"coins": 45, "wood": 9, "parts": 5}],
	"seconds": [18.0, 30.0]}
const REAR_WING := {
	"room_width": 2.5,
	"width": 5.0,
	"back_z": -7.60,
	"front_z": -4.16,
	"door_width": 1.15,
	"door_clearance_depth": 0.85,
	"door_centers": [Vector3(-1.25, 0.0, -4.08), Vector3(1.25, 0.0, -4.08)],
}
const LEVELS := {
	1: {"label": "一楼基础房间", "rear_extension": 0.0, "rear_wing": {}, "floor_count": 1, "underwater_room": false},
	2: {"label": "一楼扩大房间", "rear_extension": 0.75, "rear_wing": {}, "floor_count": 1, "underwater_room": false},
	3: {"label": "一楼三房布局", "rear_extension": 1.50, "rear_wing": REAR_WING, "floor_count": 1, "underwater_room": false},
	4: {"label": "二楼与外观改造", "rear_extension": 1.50, "rear_wing": REAR_WING, "floor_count": 2, "underwater_room": false},
	5: {"label": "海底房间", "rear_extension": 1.50, "rear_wing": REAR_WING, "floor_count": 2, "underwater_room": true},
}

static func layout(level: int) -> Dictionary:
	return (LEVELS.get(clampi(level, 1, 5), LEVELS[1]) as Dictionary).duplicate(true)

static func released(level: int) -> bool:
	return level >= 1 and level <= MAX_RELEASED_LEVEL

static func max_level() -> int:
	return 5
