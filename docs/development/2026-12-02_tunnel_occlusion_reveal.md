# 隧道楼层区 01：遮挡透视（2026-12-02）

用户要求：**室内、经过隧道、船在背面**这三种情况都要能看见玩家，参考礼品商店的做法。

## 一、礼品商店那套为什么不能直接搬

礼品商店用的是两个节点：

- `src/world/roof_reveal.gd` —— 让屋顶按「玩家位置 + 平面半径」溶开
- `src/world/shop_sightline.gd` —— 在屏幕空间对学生躯干开一个椭圆，近侧墙变半透明

两者都用**固定 `asset_id` 白名单**选件（`WALL_IDS` / `FURNITURE_IDS` 加 `roof_reveal=true` 元数据标记）。
礼品商店只有几十个件，这份名单手写得下来。

隧道楼层区 01 是街区：**66 种组件、452 个实例**。抄一份名单既写不完，也会在每次重导模型后失效。

所以新写一个节点 `src/world/occlusion_reveal.gd`，把两套机制合并，但换了三处判据。

## 二、三处泛化

### 1. 选件按「类别后缀」，不枚举 ID

```gdscript
if asset_id.ends_with("-WALL-SIDE") ...   # SEA-SCENE-TFL1-WALL-SIDE
```

好处：重导、换版本、用户手摆都不影响。代价：新类别必须显式加进常量表，加漏了 = 那类构件不参与透视。

实测选出：顶部/楼板 **24** 个，遮挡 **168** 个（27 类）。

### 2. 室内的「天花板」不是 roof，是上一层 deck

第一版只把 `ROOF-*` 当顶部构件，结果玩家站在二层平台上，头顶那块 8×8 的 `deck_core_left` 完全不溶，
**人被死死压在两层板之间**。

判据改成纯几何：

```
local.y < 构件底面 + 0.12  且  水平落在构件 AABB 内
```

「人在它下面」就开洞。这个判据自动处理了楼层：**玩家自己踩着的那块不会溶**（脚底板的底面比他低），
只有头顶那层才开。所以 `DECK-PLAIN` / `DECK-CORE-*` / `STREET-DECK` / `WEST-DECK` 全部并入。

### 3. 拱壳必须走半透明，不能走溶解

`arch_vault` / `arch_portal` 是 **10 米高的壳**（y 5.89 → 16.08）。玩家走进隧道是在壳**内部**，
把壳整块溶掉等于把隧道拆了 —— 第一版就是这样，渲染出来整栋楼的拱全没了。

所以：

| 机制 | 构件 | shader |
|---|---|---|
| 局部溶解（头顶开洞） | `ROOF-*`、`DECK-*`、`STREET/WEST-DECK` | `roof_reveal.gdshader` |
| 半透明（屏幕椭圆） | 墙、`ARCH-*`、`AWNING-*`、隔断、家具、招牌 | `shop_sightline.gdshader` |

## 三、接管判据：加了一条「镜头到人的线段」

第一版只有「玩家靠近设施包围盒」，实测**船停在建筑另一侧时 `engaged=false`**，完全看不到人。

加第二条：

```gdscript
world_bounds.intersects_segment(camera.global_position, subject.global_position)
```

镜头到玩家的线段穿过设施包围盒 → 同样接管。这条专为「船在背面」而设。

不用物理射线的原因：水面、远景地形、别的楼都会拦下射线，判据会变成取决于玩家当时站在哪，反而不稳定。
包围盒是纯几何，成本也低。

> 坑：`AABB.intersects_segment` 返回 `Variant`，未命中是 `null`，直接当 `bool` 返回会抛
> `Trying to return a value of type "Nil"`。这个错误在隧道场景里每帧触发，把日志刷到 18 万行。

## 四、一个真 bug：两套 shader 共用了材质缓存

第一版所有候选件共用一个 `cache`，按源材质 instance id 去重。结果同一个源材质在
DISSOLVE 和 MASK 两边被建成同一个 `ShaderMaterial` —— 先建的顶掉后建的，
**屋顶拿着屏幕遮罩的计算方式去算**，于是要么不透明要么整块消失。

改成 `roof_cache` / `mask_cache` 两份后，材质数 3 → 5，室内屋顶才真正开出洞。
这个 bug 从截图上看不出来（屋顶本来就在头顶，看不看得到洞取决于机位），是加了
「头顶那块必须已换成 mask 材质」这条断言才抓到的。

## 五、验收

`godot/tests/test_occlusion_reveal.gd` **24 项 0 失败**：

| 组 | 断言 |
|---|---|
| 选件 | 顶部 24 / 遮挡 168 / 材质 ≥4；**拱壳不进溶解集合**、拱壳在遮挡组 |
| 绑定 | 所有候选 mesh 都有材质绑定（0 缺失） |
| 室内 | 接管、遮罩满开、>20 面参与、**头顶确实有屋顶**、**头顶已换材质** |
| 隧道 | 接管、遮罩满开、椭圆中心在视口内、**拱壳不被当成屋顶溶解** |
| 船在背面 | 接管、>0 面参与 |
| 还原 | 走远后释放全部遮罩、**逐面还原成原引用**（遮挡 168 组 + 屋顶 24 组，0 错） |
| 边界 | 不改 `mesh.visible`、不改相机位姿、角色释放后安全恢复 |

既有两套未回归：`test_shop_sightline` 968/0、`test_roof_reveal_component` 127/0。

渲染证据：

- `godot/outputs/oc_room3.png` —— 室内，小人立于房间中央，近墙磨砂、屋顶开洞
- `godot/outputs/oc_tun2.png` —— 隧道，拱壳半透明，能看到里面的楼梯与角色
- `godot/outputs/oc_back.png` —— 船在背面，整栋楼透视，168 面参与
- `godot/outputs/oc_play1.png` / `oc_play3.png` —— 默认机位（约 29 m、38° 俯视）

抓图工具 `godot/tools/capture_occlusion.gd`，`--actor` / `--eye` 都是**设施局部坐标**，
建筑被用户挪过也不会拍错。

> 抓图时注意：改 `player.global_position` 没用，会被行船状态机在下一帧拉回船上
> （`Explorer` 是 `Boat` 的子节点）。必须走 `actor_controller.restore_pose({"mode":0, ...})`。
> 「船在背面」那条则必须挪 `main.boat` 本身 —— `mode=1` 会走 `board.execute` 把人挂回船现位。

## 六、顺手对账的摆位

用户在同一天手摆了 11 个海面结构与五棵香樟（香樟从 `SeaStructures/<楼层>` 移到 `World` 根，
并多出 `Camphor02/03/05` 三棵「2」副本）。按 AGENTS.md #12「main.tscn 是唯一真值」，
台账 `placed_positions.md` 的实测位与缩放列全部按 Main 重新对账，参考位不动。

`check_placed_positions.py`：**51 项 0 失败**（此前 16 项失败）。


## 七、用户截图反馈：类别表不能只列「墙」

第一版上线后用户贴图指出：窗外的阳台栏杆、花箱、垂藤、雨棚仍是实心，屋内还是看不见。

**定位方式不是猜类别，是写探针。** 把「投影落在角色屏幕位置附近（0.28 归一化）、
且在相机空间里比角色更近」的所有 `MeshInstance3D` 列出来，打印类别名 + 材质类 + 是否已接管：

```
VIADUCT      近 0.52m  StandardMaterial3D  **未接管**
POST         近 5.10m  StandardMaterial3D  **未接管**
TRAM         近 6.69m  StandardMaterial3D  **未接管**
STREET-LAMP  近 1.06m  StandardMaterial3D  **未接管**
QUAYSIDE     近 1.92m  StandardMaterial3D  **未接管**
```

这些既不在溶解表也不在遮挡表里 —— 首版只列了「墙 + 拱壳 + 家具 + 招牌」，
把「构架、立柱、电车、码头件」整片漏掉了。

补入后遮挡候选 **168 → 483**，材质仍 5 份（shader 种类没变，只是绑定更多 mesh）。

### 地面是「故意不接管」

覆盖性检查第一次跑就报了 `GROUND-SQUARE` / `GROUND-ROAD`。这两个不是漏项：
玩家踩着的地面半透明会像踩空，比被挡住更糟。所以显式建了 `PASSIVE_SUFFIXES`
（地面四类 + 水下残街三类），让测试按常量排除 —— 而不是在断言里写死一串名字，
那样下次漏别的类别也发现不了。

### 把「看不见」变成断言

光靠人工枚举类别防不住下一次漏项。新增的覆盖性断言直接看画面：

> 5 个机位下，凡「在角色屏幕位置附近且比角色更近」的 mesh，
> 必须在某一类表里，否则失败并点名类别。

**做了反证**：临时删掉 `"-VIADUCT"` / `"-POST"` / `"-TRAM"` 三行，测试立刻失败：

```
FAIL 实机位下没有实心件挡在角色前：["POST@SEA_Matte | post", ...]
[occlusion-reveal] 25 checks, 1 failures
```

还原后恢复 25/0。这条断言不是空转的。

## 八、未验证

- **性能**：168 个面同帧换材质，未在低端设备测。切换本身有 meta 缓存只在翻转时发生，
  但每帧仍要对 168 个 AABB 做变换与判定。
- **夜间 / 水下观感**：只拍了 11 点。
- **高速掠过**：船速较快时，线段判据是否会在边界抖动、导致遮罩忽开忽关，未测。
- **其他设施**：只挂了 `tunnel_floor_01`。两套花屋、`water_building_005`、`floating_shop` 未接
  （商店已有自己那套，效果不同但不需要此件）。
- **编辑器视口**：`_process` 只在运行时跑，编辑器里不生效 —— 与其他 presentation 件的做法一致。
