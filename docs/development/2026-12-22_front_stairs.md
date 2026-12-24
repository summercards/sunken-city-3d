# 顶层牧场正面折返梯

[世界规则](../features/world/spec.md#front-stairs) · [验收视频](../../sea-work/FrontStairs.mp4)

在正式 rooftop_ranch.tscn 中移位 v014 折返梯、原木码头和上层接板。沿用 SEA-SCENE-ORF7-ASSEMBLY。仅调整此处实例及局部碰撞，不改楼体根节点、通用预制体、原始模型和后期猫窝木台。朝海看，码头在前方右侧。上岸向左走到转台，折返向右，再向内进屋顶。原 main 泊位的靠船区、船位和上岸点随码头移动。

首轮 fronta 实走发现上桥时坡面与板端相交，返回也被卡住。调整搭接、分隔板端部和上层护栏后重跑。走域从实际 Floor 采集，转台端部、梯段中线、码头临水边和旧入口补阻挡。复用栏杆造型，码头正面留出登船视线，临水边仅做防跌碰撞。

统一验证入口 scripts/run_verification.py，隔离批次 20261222-190637-frontsafe-6546d3。rooftop-ranch 2230 项、rooftop-ranch-safety 659 项、visual-rooftop-ranch 2251 项均通过，退出 0。新增 12 处持续向外施加移动的角色胶囊检查。FRONT_STAIRS=1 录制真实 Main 的初期上下楼，测试驱动角色移动，使用验收相机。Apple M6 Forward+，无声，544 帧，1280×720，30 fps，抽帧回看并解码。未覆盖所有手动输入角度及旧档正好站在被移走的梯段这一情况。

同批 formal-facility-berths 通过，退出 0。家园 152 项资产和 290 条运行路径、架构、52 处场景位置通过。全仓契约检查有 4 条无关的快捷工具 UI 源摘要变化，未替其重签。
