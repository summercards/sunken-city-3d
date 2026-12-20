extends RefCounted
const Schedule = preload("res://src/time/day_schedule.gd")
## 年与季节只用于读数。累计 day 贯穿换季、跨年和存读档。
const SEASONS := ["spring", "summer", "autumn", "winter"]
const SEASON_NAMES := ["春", "夏", "秋", "冬"]
const DAYS_PER_SEASON := 28
const DAYS_PER_YEAR := DAYS_PER_SEASON * 4
signal changed(snapshot: Dictionary)
signal day_changed(day: int)
var day := 1
var seconds := Schedule.MORNING_SECONDS
var day_length := 1200.0
var paused := false

func configure(config: Dictionary) -> void:
	day_length = maxf(60.0, float(config.get("day_length_seconds", 1200)))

func tick(delta: float) -> void:
	if paused or not is_finite(delta) or delta <= 0.0: return
	var total := seconds + delta * 86400.0 / day_length
	var days := int(floor(total / 86400.0))
	seconds = fmod(total, 86400.0)
	if days > 0:
		day += days
		day_changed.emit(day)
	changed.emit(query())

func rest_to_morning() -> void:
	# After midnight, the next morning belongs to the current calendar day.
	if seconds >= Schedule.MORNING_SECONDS: day += 1
	seconds = Schedule.MORNING_SECONDS
	day_changed.emit(day)
	changed.emit(query())

func wake_to_morning() -> void:
	# Midnight-to-dawn saves wake on the same calendar day; all other sleep advances one day.
	var wake_seconds := Schedule.WAKE_HOUR*3600.0
	if seconds >= wake_seconds: day += 1
	seconds = wake_seconds
	day_changed.emit(day)
	changed.emit(query())

func query() -> Dictionary:
	var hour := seconds / 3600.0
	var date := calendar_date(day)
	date.day = day
	date.hour = hour
	date.text = "%s %02d:%02d" % [_format_date(date), int(hour), int(seconds / 60.0) % 60]
	date.daylight = clampf(sin((hour - 6.0) / 12.0 * PI), 0.0, 1.0)
	return date

static func calendar_date(elapsed_day: int) -> Dictionary:
	var offset := maxi(1, elapsed_day) - 1
	@warning_ignore("integer_division")
	var index := (offset % DAYS_PER_YEAR) / DAYS_PER_SEASON
	@warning_ignore("integer_division")
	var year := offset / DAYS_PER_YEAR + 1
	return {"year":year, "season":SEASONS[index], "season_name":SEASON_NAMES[index],
		"season_day":offset % DAYS_PER_SEASON + 1}

static func date_text(elapsed_day: int) -> String:
	return _format_date(calendar_date(elapsed_day))

static func _format_date(date: Dictionary) -> String:
	return "第%d年 %s%d日" % [date.year, date.season_name, date.season_day]

func to_dict() -> Dictionary: return {"day":day,"seconds":seconds,"day_length":day_length}
func from_dict(data: Dictionary) -> void:
	day = int(data.get("day",1))
	seconds = float(data.get("seconds",Schedule.MORNING_SECONDS))
	day_length = float(data.get("day_length",1200.0))
	changed.emit(query())
