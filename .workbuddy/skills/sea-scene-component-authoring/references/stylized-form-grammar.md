# sea 建筑体量与卡通外棱

## 整体轮廓

以参考和功能关系确定上下尺寸、对齐、净洞、标高和错层。普通主体可上下等宽，墙柱可垂直，门窗用矩形开口。直角、平行边、等径截面适用于各层和细件，倒角仅根据外露边缘设计。

## 外凸单段倒角

在选定外露凸棱的设计主面外留体积，以一条斜面连接扩出的轮廓与主面。以剖面核对主面宽度及外扩方向。相邻地砖、楼板、踏板的内部接合可用直边；铺面外圈可用连续的单段斜边。按厚度、净空和参考确定宽度。

## 计划格式

component_plan.json 的 stylized_form 块用 rule_version 为 2。bodies 记录 id、lower_width_m、upper_width_m，可选 upper_offset_m。bevel_profiles 记录代表性外棱的 id、mode 与 segments。向外凸边用 outward 和 1，直角用 square 和 0。

运行 scripts/check_stylized_form.py --plan component_plan.json，再看正面、斜侧、铺缝及开洞近景。旧机器表用于历史复核，需显式传入 --legacy。
