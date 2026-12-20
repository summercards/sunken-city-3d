extends SceneTree
const Service = preload("res://src/building/building_service.gd")
const Catalog = preload("res://src/building/building_catalog.gd")
var checks:=0
var failures:=0
var balance: Dictionary={"wood":30,"soil":6}
var allowed:=true
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1;printerr("FAIL ",label)
func pay(cost: Dictionary) -> bool:
	for id in cost:
		if balance.get(id,0)<cost[id]: return false
	for id in cost: balance[id]-=cost[id]
	return true
func _init() -> void: call_deferred("run")
func recipe_gates() -> void:
	var model := Service.new()
	var access := {"open":false,"close_during_check":false}
	var paid := []
	var refunds := []
	model.configure({"eligibility":func(): return "",
		"space_reason":func(_request): return "",
		"energy_reason":func(_action):
			if access.close_during_check: access.open = false
			return "",
		"pay":func(cost): paid.append(cost); return true,
		"refund":func(cost): refunds.append(cost); return true})
	var deck: Dictionary = model.candidates().front()
	var reason := "等木头叔捎信来。"
	model.set_recipe_access(func(_kind): return "" if access.open else reason)
	check(model.catalog().is_empty() and model.candidates().is_empty(),"新建目录和旧板候选均按旅程开放")
	for kind: String in Catalog.RECIPES:
		var request := {"kind":kind}
		check(model.can_place(request)==reason and model.preview_reason(request)==reason
			and model.preview_reason(request,true)==reason and model.begin(request).reason==reason,"所有配方均经权限复核 "+kind)
	access.open = true
	access.close_during_check = true
	check(model.preview_reason(deck)=="" and model.begin(deck).reason==reason and model.query().is_empty() and paid.is_empty(),
		"提交前权限变化不扣材料")
	access.open = true
	access.close_during_check = false
	var built := model.begin(deck)
	check(built.ok and model.catalog().size()==Catalog.RECIPES.size(),"授权后正常建造")
	model.tick(10)
	var spot := Catalog.tile_rect(deck.x,deck.z).get_center()
	var planter := model.begin({"kind":"planter","support":built.id,"px":spot.x,"pz":spot.y,"turn":0})
	check(planter.ok,"放下培养土")
	access.open = false
	var snapshot := model.to_dict()
	check(model.from_dict(snapshot),"保留失去建造资格前的施工记录")
	model.tick(10)
	check(model.move(planter.id,{"pz":spot.y+.1}).ok and paid.size()==2,"旧物可完工和搬移")
	var forged := deck.duplicate()
	forged.exclude_id = planter.id
	check(model.preview_reason(forged)==reason and not model.begin(forged).ok,"伪造搬移目标不能新建")
	check(model.remove(planter.id).ok and refunds.size()==1,"权限不阻碍回收旧物")

func run() -> void:
	check(root.get_node_or_null("Economy")==null,"rules run without Autoload")
	recipe_gates()
	var service=Service.new()
	service.configure({"eligibility":func(): return "" if allowed else "land required","space_reason":func(_r): return "","pay":pay})
	var candidate: Dictionary=service.candidates()[0]
	allowed=false
	check(not service.begin(candidate).ok and balance.wood==30,"offshore denied without payment")
	allowed=true
	var result: Dictionary=service.begin(candidate)
	check(result.ok and balance.wood==24,"one deck payment")
	check(not service.begin(candidate).ok and balance.wood==24,"repeat rejected")
	check(not service.geometry_reason({"kind":"deck","x":40,"z":40})=="","a shore board cannot start a platform away from the deck")
	check(service.geometry_reason({"kind":"deck","x":40,"z":40,"origin":"boat"})=="","the boat may start a lone platform anywhere")
	service.tick(1)
	var snapshot: Dictionary=service.to_dict()
	check(is_equal_approx(snapshot.instances[0].left,2),"relative progress")
	check(Service.validate_snapshot(snapshot)=="","valid work snapshot")
	service.from_dict(snapshot);service.tick(2)
	check(service.row(result.id).left==0 and balance.wood==24,"restore finishes without payment")
	var deck: Dictionary=service.row(result.id)
	var p: Vector2=preload("res://src/building/building_catalog.gd").tile_rect(deck.x,deck.z).get_center()
	var planter: Dictionary={"kind":"planter","support":deck.id,"px":p.x,"pz":p.y,"turn":0}
	check(service.begin(planter).ok and balance.wood==21 and balance.soil==4,"planter payment")
	check(not service.begin(planter).ok,"occupied support denied")
	service.tick(4)
	check(Service.validate_snapshot(service.to_dict())=="","completed layouts validate")
	var copy: Array=service.query();copy.clear()
	check(service.query().size()==2,"queries isolated")
	var bad: Dictionary=service.to_dict();bad.instances[1].support="missing"
	check(Service.validate_snapshot(bad)!="","missing support rejected")
	bad=service.to_dict();bad.instances[0].left=8
	check(Service.validate_snapshot(bad)!="","timer overflow rejected")
	bad=service.to_dict();bad.instances[1].id=bad.instances[0].id
	check(Service.validate_snapshot(bad)!="","duplicate ID rejected")
	bad=service.to_dict();bad.instances[1].px=900
	check(Service.validate_snapshot(bad)!="","unsupported planter rejected")
	bad=service.to_dict();bad.instances[1].turn=0.5
	check(Service.validate_snapshot(bad)!="","fractional rotation rejected")
	bad=service.to_dict();bad.next_id=1
	check(Service.validate_snapshot(bad)!="","bad sequence rejected")
	balance.wood=0
	check(not service.begin(service.candidates()[0]).ok and service.query().size()==2,"no funds no instance")
	# Replace only eligibility: future offshore capability has a real injection point.
	allowed=false
	service.configure({"eligibility":func(): return "","space_reason":func(_r): return "","pay":pay})
	check(service.context_reason()=="","future policy can be replaced")
	# 木面是边界，不是单块板：接缝合法，缺口非法。
	balance.wood=40;balance.soil=8
	var west: Rect2=Catalog.tile_rect(1,0)
	var pair: Array=[west,Catalog.tile_rect(2,0)]
	check(Catalog.covered(Rect2(west.end.x-0.897,west.position.y+0.5,1.794,1.575),pair),"seam counts as one surface")
	check(not Catalog.covered(Rect2(west.position.x-0.3,west.position.y+0.5,1.794,1.575),pair),"half-off edge rejected")
	check(not Catalog.covered(Rect2(west.end.x+0.4,west.position.y+0.5,1.794,1.575),pair),"one-tile gap rejected")
	# 不居中也能建：旧规则要求贴到板中心 ±5.8 厘米，等于建不出来。
	var next: Dictionary=service.candidates()[0]
	var made: Dictionary=service.begin(next)
	check(made.ok,"third deck payment")
	service.tick(3)
	var deck2: Dictionary=service.row(made.id)
	var c2: Vector2=Catalog.tile_rect(deck2.x,deck2.z).get_center()
	# 贴边越界不足 0.4 米时吸回最近合法格点，避免像素级瞄准；再远就真的放不下。
	# Sparse frontier is sorted west-to-east. Its next west tile joins the
	# previous tile on the right, so probe the exposed left edge instead.
	var edge: Dictionary={"kind":"planter","support":deck2.id,"px":c2.x-0.3,"pz":c2.y,"turn":0}
	check(service.geometry_reason(edge)!="","edge outside before snap")
	var snapped: Dictionary=service.snap_planter(edge)
	check(service.geometry_reason(snapped)=="" and float(snapped.px)>float(edge.px),"edge snaps back inside deck")
	check(service.geometry_reason({"kind":"planter","support":deck2.id,"px":c2.x-1.0,"pz":c2.y,"turn":0})!="","far outside stays rejected")
	check(service.begin({"kind":"planter","support":deck2.id,"px":c2.x+0.12,"pz":c2.y+0.35,"turn":0}).ok,"off-center placement allowed")
	check(not service.begin({"kind":"planter","support":deck2.id,"px":c2.x,"pz":c2.y,"turn":0}).ok,"overlap still rejected")
	print("[building] %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
