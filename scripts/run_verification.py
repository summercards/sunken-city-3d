#!/usr/bin/env python3
"""Run sea checks with isolated user data, full logs and unmasked exit codes."""
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[1]
GODOT_ROOT = ROOT / 'godot'
MINIMAL_MAIN_CHECKS = {'minimal-main', 'visual-minimal-main', 'minimal-main-launch', 'minimal-skiff', 'visual-minimal-skiff', 'visual-minimal-surface-reuse'}
LEGACY_MAIN_CHECK = 'legacy-main-restore'
TESTS = {
    'visual-dive-atlas': ('tools/capture_dive_atlas.gd', r'\[dive-atlas\] [1-9]\d* maps, 0 failures'),
    'visual-sea-surface-grid': ('tools/capture_sea_surface_grid.gd', r'\[sea-surface-grid\] [1-9]\d* landmarks, 0 failures'),
    'town-tunnel': ('tests/test_town_tunnel.gd', r'\[town-tunnel\] \d+ checks, 0 failures'),
    'visual-town-tunnel': ('tests/test_town_tunnel.gd', r'\[town-tunnel\] \d+ checks, 0 failures'),
    'town-tunnel-03': ('tests/test_town_tunnel_03.gd', r'\[town-tunnel-03\] [1-9]\d* checks, 0 failures'),
    'visual-town-tunnel-03': ('tests/test_town_tunnel_03.gd', r'\[town-tunnel-03\] [1-9]\d* checks, 0 failures'),
    'formal-facility-berths': ('tests/test_formal_facility_berths.gd', r'\[formal-facility-berths\] [1-9]\d* checks, 0 failures'),
    'water-building-005-access': ('tests/test_water_building_005_access.gd', r'\[water-building-005-access\] [1-9]\d* checks, 0 failures'),
    'visual-water-building-005-access': ('tests/test_water_building_005_access.gd', r'\[water-building-005-access\] [1-9]\d* checks, 0 failures'),
    'occlusion-reveal': ('tests/test_occlusion_reveal.gd', r'\[occlusion-reveal\] [1-9]\d* checks, 0 failures'),
    'tunnel-shoreline': ('tests/test_tunnel_shoreline.gd', r'\[tunnel-shoreline\] [1-9]\d* checks, 0 failures'),
    'visual-tunnel-shoreline': ('tests/test_tunnel_shoreline.gd', r'\[tunnel-shoreline\] [1-9]\d* checks, 0 failures'),
    'underwater-experience': ('tests/test_underwater_experience.gd', r'\[underwater-experience\] \d+ checks, 0 failures'),
    'visual-underwater-experience': ('tests/test_underwater_experience.gd', r'\[underwater-experience\] \d+ checks, 0 failures'),
    'underwater-surface-debug': ('tests/test_underwater_surface_debug.gd', r'\[underwater-surface-debug\] \d+ checks, 0 failures'),
    'dive-transition': ('tests/test_dive_transition.gd', r'\[dive-transition\] \d+ checks, 0 failures'),
    'visual-dive-transition': ('tests/test_dive_transition.gd', r'\[dive-transition\] \d+ checks, 0 failures'),
    'dive-progression': ('tests/test_dive_progression.gd', r'\[dive-progression\] [1-9]\d* checks, 0 failures'),
    'keepsake-buyer': ('tests/test_keepsake_buyer.gd', r'\[keepsake-buyer\] [1-9]\d* checks, 0 failures'),
    'tide-post': ('tests/test_tide_post.gd', r'\[tide-post\] [1-9]\d* checks, 0 failures'),
    'grove-season': ('tests/test_grove_season.gd', r'\[grove-season\] [1-9]\d* checks, 0 failures'),
    'grove-deck': ('tests/test_grove_deck.gd', r'\[grove-deck\] [1-9]\d* checks, 0 failures'),
    'canopy': ('tests/test_canopy.gd', r'\[canopy\] [1-9]\d* checks, 0 failures'),
    'season-festivals': ('tests/test_season_festivals.gd', r'\[seasons\] [1-9]\d* checks, 0 failures'),
    'visual-four-seasons': ('tools/record_four_seasons.gd', r'\[year-film\] [1-9]\d* checks, 0 failures'),
    'visual-round-home': ('tools/record_round_home.gd', r'\[round-home-film\] [1-9]\d* checks, 0 failures'),
    'visual-canopy': ('tools/record_canopy.gd', r'\[canopy-film\] [1-9]\d* checks, 0 failures'),
    'building-comfort': ('tests/test_building_comfort.gd', r'\[building-comfort\] [1-9]\d* checks, 0 failures'),
    'building-life': ('tests/test_building_life.gd', r'\[building-life\] [1-9]\d* checks, 0 failures'),
    'building-interior': ('tests/test_building_interior.gd', r'\[building-interior\] [1-9]\d* checks, 0 failures'),
    'building-estate': ('tests/test_building_estate.gd', r'\[building-estate\] [1-9]\d* checks, 0 failures'),
    'round-home-bake': ('tools/bake_round_home.gd', r'\[round-home-bake\] [1-9]\d* parts, 20 levels'),
    'courtyard-bake': ('tools/bake_courtyard.gd', r'\[courtyard-bake\] 165 parts, 9 lamps, 3 leaves'),
    'courtyard-house': ('tests/test_courtyard_house.gd', r'\[courtyard-house\] [1-9]\d* checks, 0 failures'),
    'visual-courtyard-house': ('tools/record_courtyard_house.gd', r'\[courtyard-film\] [1-9]\d* checks, 0 failures'),
    'visual-estate': ('tools/record_estate.gd', r'\[estate\] [1-9]\d* checks, 0 failures'),
    'visual-harbor-home': ('tools/record_harbor_home.gd', r'\[harbor-home\] [1-9]\d* checks, 0 failures'),
    'home-projects': ('tests/test_home_projects.gd', r'\[home-projects\] [1-9]\d* checks, 0 failures'),
    'visual-home-projects-video': ('tools/record_home_projects.gd', r'\[home-projects-video\] [1-9]\d* checks, 0 failures'),
    'ranch-life': ('tests/test_ranch_life.gd', r'\[ranch-life\] [1-9]\d* checks, 0 failures'),
    'visual-ranch-life-video': ('tools/record_ranch_life.gd', r'\[ranch-video\] [1-9]\d* checks, 0 failures'),
    'journey': ('tests/test_journey_progress.gd', r'\[journey\] [1-9]\d* checks, 0 failures'),
    'keepsake-repair': ('tests/test_keepsake_repair.gd', r'\[keepsake-repair\] [1-9]\d* checks, 0 failures'),
    'keepsake-gifts': ('tests/test_keepsake_gifts.gd', r'\[keepsake-gifts\] [1-9]\d* checks, 0 failures'),
    'ninth-picture': ('tests/test_ninth_picture.gd', r'\[ninth-picture\] [1-9]\d* checks, 0 failures'),
    'ninth-picture-seed': ('tests/test_ninth_picture.gd', r'\[ninth-picture\] [1-9]\d* checks, 0 failures'),
    'ninth-picture-restart': ('tests/test_ninth_picture.gd', r'\[ninth-picture\] [1-9]\d* checks, 0 failures'),
    'visual-tide-post-video': ('tools/record_tide_post.gd', r'\[tide-post-video\] [1-9]\d* checks, 0 failures'),
    'visual-keepsake-story-video': ('tools/record_keepsake_story.gd', r'\[keepsake-story-video\] [1-9]\d* checks, 0 failures'),
    'visual-dive-entry-video': ('tools/record_dive_entry.gd', r'\[dive-entry-video\] [1-9]\d* checks, 0 failures'),
    'visual-seabed-polish-video': ('tools/record_seabed_polish.gd', r'\[seabed-polish-video\] [1-9]\d* checks, 0 failures'),
    'visual-story-opening-video': ('tools/record_story_opening.gd', r'\[story-opening-video\] [1-9]\d* checks, 0 failures'),
    'visual-story-duals-video': ('tools/record_story_duals.gd', r'\[story-duals-video\] [1-9]\d* checks, 0 failures'),
    'visual-journey-unlock-video': ('tools/record_journey_unlock.gd', r'\[journey-video\] [1-9]\d* checks, 0 failures'),
    'dive-control': ('tests/test_dive_control.gd', r'\[dive-control\] \d+ checks, 0 failures'),
    'visual-dive-control': ('tests/test_dive_control.gd', r'\[dive-control\] \d+ checks, 0 failures'),
    'reef-clearance': ('tools/reef_clearance.gd', r'\[reef-clearance\] ok'),
    'visual-home-single-fish': ('tests/test_home_single_fish.gd', r'\[home-single-fish\] 46 routes, 828 samples, 0 failures'),
    'dive-supplies': ('tests/test_dive_supplies.gd', r'\[reef-trip\] [1-9]\d* checks, 0 failures'),
    'visual-tide-interface': ('tests/test_tide_interface.gd', r'\[reef-trip\] [1-9]\d* checks, 0 failures'),
    'visual-reef-trip': ('tests/test_reef_trip.gd', r'\[reef-trip\] [1-9]\d* checks, 0 failures'),
    'visual-diver-touch': ('tests/test_diver_touch.gd', r'\[diver-touch\] [1-9]\d* checks, 0 failures'),
    'visual-capture-outfit': ('tests/test_capture_outfit.gd', r'\[capture-outfit\] [1-9]\d* checks, 0 failures'),
    'visual-tideward': ('tools/tideward_review.gd', r'\[tideward\] 27 lots, [1-9]\d* frames'),
    'visual-sunroom-600m': ('tools/record_sunroom_600m.gd', r'\[sunroom-600m\] [1-9]\d* checks, 0 failures'),
    'visual-sand-match': ('tools/_probe_sand_match.gd', r'\[sm\] 俯视机位自检通过'),
    'sunroom-collision': ('tests/test_sunroom_underwater_collision.gd', r'\[sunroom-collision\] \d+ checks, 0 failures'),
    'sunroom-underwater': ('tests/test_sunroom_underwater_region.gd', r'\[sunroom-underwater\] \d+ checks, 0 failures'),
    'visual-sunroom-underwater': ('tests/test_sunroom_underwater_region.gd', r'\[sunroom-underwater\] \d+ checks, 0 failures'),
    # 家园海底氛围三件套（鱼群路径发射器 / 海草 / 沙层）。全是结构与行为断言，
    # 不依赖渲染服务器，所以不需要 visual- 前缀也能跑。
    'sunroom-ambience': ('tests/test_sunroom_ambience.gd', r'\[sunroom-ambience\] \d+ checks, 0 failures'),
    # 鱼群实拍：结构断言证明不了「鱼长得像不像鱼」，所以单独一个带渲染的抓图验收。
    # 必须 visual- 前缀 —— headless 是 dummy renderer，截不到图。
    'visual-sunroom-fish-schools': ('tools/_probe_fish_schools.gd', r'\[sunroom-fish-schools\] \d+ checks, 0 failures'),
    # 鱼身固有色实拍量化：结构断言全绿时暖色鱼其实被水色洗成了暗褐（12/11 实拍抓到），
    # 所以色彩必须单独用像素量，不能靠肉眼。
    'visual-sunroom-fish-color': ('tools/_probe_fish_color.gd', r'\[fish-color\] \d+ checks, 0 failures'),
    # 墙面海草丛可见性：像素差 + 穿模 + 生长仰角三层判据。
    # ⚠️ 不能复用 `_probe_seaweed_layout.gd` 的机位（那支要求 target 四周视线都通，
    # 而墙面丛的 target 就在墙上，必然全组合被挡）—— 必须沿株位外法线退后正对墙看。
    # 上一轮（2026-12-10）整丛打空 3 丛就是这支探针抓到的。
    'visual-sunroom-seaweed-wall': ('tools/_probe_wall_visible.gd', r'\[wv\] \d+ checks, 0 failures'),
    # 三种植被形态（长海带 / 宽叶巨藻 / 贴地苔藓）的实拍 A/B：证明巨藻与苔藓真的被渲染、
    # 真的读得出形态。形态改造（换图集 / 换网格 / 换着色器开关）最容易出「断言全绿但屏幕上
    # 什么都没有」，所以必须拍。
    # ⚠️ 必须 visual- 前缀 —— headless 是 dummy renderer，`frame_post_draw` 永远等不到 → exit 137。
    'visual-sunroom-seaweed-kinds': ('tools/_probe_kinds.gd', r'\[kinds\] \d+ checks, 0 failures'),
    # 正式布置的逐丛验收：五类丛（沙地 / 屋顶 / 墙面 / 巨藻 / 苔藓）的数量、株数、
    # 头顶净空、贴面、沙面落根，加逐丛抓图 + 巨藻仰视 + 苔藓沿法线 / 俯拍。
    # ⚠️ 必须 visual- 前缀（要抓图）。
    'visual-sunroom-seaweed-layout': ('tools/_probe_seaweed_layout.gd', r'\[wl\] \d+ checks, 0 failures'),
    'visual-frame-diagnosis': ('tools/profile_frame_diagnosis.gd', r'\[frame-diagnosis\] complete'),
    'visual-frame-process': ('tools/profile_frame_process.gd', r'\[frame-process\] complete'),
    'visual-frame-subsystems': ('tools/profile_frame_subsystems.gd', r'\[frame-subsystems\] complete'),
    'visual-frame-functions': ('tools/profile_frame_functions.gd', r'\[frame-functions\] complete'),
    'visual-performance-audit': ('tools/profile_performance_audit.gd', r'\[performance-audit\] complete'),
    'visual-optimization-result': ('tools/profile_optimization_result.gd', r'\[optimization-result\] complete'),
    'shore-distance-cache': ('tests/test_shore_distance_cache.gd', r'\[shore-distance-cache\] \d+ checks, 0 failures'),
    'ui-refresh-performance': ('tests/test_ui_refresh_performance.gd', r'\[ui-refresh-performance\] \d+ checks, 0 failures'),
    'interactor-query-reuse': ('tests/test_interactor_query_reuse.gd', r'\[interactor-query-reuse\] \d+ checks, 0 failures'),
    'interactor-action-target': ('tests/test_interactor_action_target.gd', r'\[interactor-action-target\] \d+ checks, 0 failures'),
    'save-boundaries': ('tests/test_save_boundaries_runner.gd', r'\[save-boundaries\] \d+ checks, 0 failures'),
    'b2-transactions': ('tests/test_b2_transactions.gd', r'\[b2-transactions\] \d+ checks, 0 failures'),
    'b2-bedside': ('tests/test_b2_bedside.gd', r'\[b2-bedside\] \d+ checks, 0 failures'),
    'b2-pickup-transactions': ('tests/test_b2_pickup_transactions.gd', r'\[b2-pickup-transactions\] \d+ checks, 0 failures'),
    'b2-reset-atomic': ('tests/test_b2_reset_atomic.gd', r'\[b2-reset-atomic\] \d+ checks, 0 failures'),
    'b2-session': ('tests/test_b2_session.gd', r'\[b2-session\] \d+ checks, 0 failures'),
    'b3-goal-query-copy': ('tests/test_b3_goal_query_copy.gd', r'\[b3-goal-query-copy\] \d+ checks, 0 failures'),
    'b3-query-copy': ('tests/test_b3_query_copy.gd', r'\[b3-query-copy\] \d+ checks, 0 failures'),
    'b3-building-guards': ('tests/test_b3_building_guards.gd', r'\[b3-building-guards\] \d+ checks, 0 failures'),
    'performance-equivalence': ('tests/test_performance_equivalence.gd', r'\[performance-equivalence\] \d+ checks, 0 failures'),
    'visual-shore-distance-cache': ('tests/test_shore_distance_cache.gd', r'\[shore-distance-cache\] \d+ checks, 0 failures'),
    # 渲染预算归因：逐项关闭阴影/SSAO/MSAA/去色带/分辨率缩放，定位 GPU 侧瓶颈。
    'visual-frame-budget': ('tools/profile_frame_render_budget.gd', r'\[frame-budget\] complete'),
    'shop-sightline': ('tests/test_shop_sightline.gd', r'\[shop-sightline\] \d+ checks, 0 failures'),
    'visual-shop-sightline': ('tools/capture_shop_sightline.gd', r'\[shop-sightline-render\] \d+ checks, 0 failures'),
    'gift-kiosk-interior': ('tests/test_gift_kiosk_interior.gd', r'\[gift-kiosk-interior\] \d+ checks, 0 failures'),
    'visual-gift-kiosk-interior': ('tools/capture_gift_kiosk_interior.gd', r'\[gift-kiosk-interior-render\] \d+ checks, 0 failures'),
    'sea-weather': ('tests/test_sea_weather.gd', r'\[sea-weather\] [1-9]\d* checks, 0 failures'),
    'fleet-nav': ('tests/test_fleet_nav.gd', r'\[fleet-nav\] [1-9]\d* checks, 0 failures'),
    'voyage': ('tests/test_voyage.gd', r'\[voyage\] [1-9]\d* checks, 0 failures'),
    'wild': ('tests/test_wild.gd', r'\[wild\] [1-9]\d* checks, 0 failures'),
    'visual-wild': ('tools/record_wild.gd', r'\[wild-film\] [1-9]\d* checks, 0 failures'),
    'visual-cape': ('tools/record_cape.gd', r'\[cape-film\] [1-9]\d* checks, 0 failures'),
    'visual-voyage': ('tools/record_voyage.gd', r'\[voyage-film\] [1-9]\d* checks, 0 failures'),
    'fleet': ('tests/test_fleet.gd', r'\[fleet\] [1-9]\d* checks, 0 failures'),
    'visual-fleet': ('tools/record_fleet.gd', r'\[fleet-film\] [1-9]\d* checks, 0 failures'),
    'visual-sea-weather': ('tools/record_sea_weather.gd', r'\[sea-weather-film\] [1-9]\d* checks, 0 failures'),
    'submerged-city': ('tools/review_city_levels.gd', r'\[city-levels\] [1-9]\d* checks, 0 failures'),
    'visual-submerged-city': ('tools/review_city_levels.gd', r'\[city-levels\] [1-9]\d* checks, 0 failures'),
    'offshore-grid': ('tests/test_offshore_grid.gd', r'\[offshore-grid\] [1-9]\d* checks, 0 failures'),
    'visual-offshore': ('tools/record_offshore.gd', r'\[offshore-video\] [1-9]\d* checks, 0 failures'),
    'dive-maps': ('tests/test_dive_maps.gd', r'\[dive-maps\] \d+ checks, 0 failures'),
    'visual-dive-maps': ('tests/test_dive_maps.gd', r'\[dive-maps\] \d+ checks, 0 failures'),
    'roof-reveal-component': ('tests/test_roof_reveal_component.gd', r'\[roof-reveal-component\] \d+ checks, 0 failures'),
    'roof-reveal': ('tests/test_roof_reveal.gd', r'\[roof-reveal\] \d+ checks, 0 failures'),
    'visual-roof-reveal': ('tools/capture_roof_reveal.gd', r'\[roof-reveal-render\] \d+ checks, 0 failures'),
    'rooftop-arcade': ('tests/test_rooftop_arcade.gd', r'\[rooftop-arcade\] \d+ checks, 0 failures'),
    'visual-rooftop-arcade': ('tests/test_rooftop_arcade.gd', r'\[rooftop-arcade\] \d+ checks, 0 failures'),
    'gift-kiosk': ('tests/test_gift_kiosk.gd', r'\[gift-kiosk\] \d+ checks, 0 failures'),
    'visual-gift-kiosk': ('tools/capture_gift_kiosk.gd', r'\[gift-kiosk-render\] \d+ checks, 0 failures'),
    'seabed-scene': ('tools/test_seabed_scene.gd', r'\[seabed-scene\] \d+ checks, 0 failures'),
    'seabed-authoring': ('tools/build_sunken_seabed.gd', r'\[seabed-authoring\] \d+ checks, 0 failures'),
    'scenic-fish-distribution': ('tests/test_scenic_fish_distribution.gd', r'\[scenic-fish-distribution\] \d+ checks, 0 failures'),
    'visual-scenic-fish-structure': ('tests/test_scenic_fish_distribution.gd', r'\[scenic-fish-distribution\] \d+ checks, 0 failures'),
    'visual-scenic-fish-distribution': ('tools/capture_scenic_fish_distribution.gd', r'\[scenic-fish-render\] \d+ checks, 0 failures'),
    'sea-fauna': ('tests/test_sea_fauna.gd', r'\[sea-fauna\] \d+ checks, 0 failures'),
    'visual-sea-fauna': ('tools/capture_sea_fauna.gd', r'\[sea-fauna-render\] \d+ checks, 0 failures'),
    'visual-surface-fish-video': ('tools/record_surface_fish.gd', r'\[surface-fish-video\] [1-9]\d* checks, 0 failures'),
    'visual-gull-flocks-video': ('tools/record_gull_flocks.gd', r'\[gull-video\] [1-9]\d* checks, 0 failures'),
    'visual-surface-ripple-off-video': ('tools/record_surface_ripple_off.gd', r'\[surface-ripple-off-video\] [1-9]\d* checks, 0 failures'),
    'visual-sunken-seabed': ('tools/capture_sunken_seabed.gd', r'\[sunken-seabed-render\] \d+ checks, 0 failures'),
    'sunken-city': ('tests/test_sunken_city.gd', r'\[sunken-city\] \d+ checks, 0 failures'),
    'visual-sunken-city': ('tools/capture_sunken_city.gd', r'\[sunken-city-render\] \d+ checks, 0 failures'),
    'modules': ('tests/test_feature_modules.gd', r'\[modules\] \d+ checks, 0 failures'),
    'npc-shop': ('tests/test_npc_shop.gd', r'\[npc-shop\] \d+ checks, 0 failures'),
    'npc-visits': ('tests/test_npc_visits.gd', r'\[npc-visits\] [1-9]\d* checks, 0 failures'),
    'visual-npc-visits': ('tests/test_npc_visits.gd', r'\[npc-visits\] [1-9]\d* checks, 0 failures'),
    'return-ticket': ('tests/test_return_ticket.gd', r'\[return-ticket\] [1-9]\d* checks, 0 failures'),
    'visual-return-ticket': ('tests/test_return_ticket.gd', r'\[return-ticket\] [1-9]\d* checks, 0 failures'),
    'npc-conversation': ('tests/test_npc_conversation.gd', r'\[npc-conversation\] \d+ checks, 0 failures'),
    'visual-npc-conversation': ('tests/test_npc_conversation.gd', r'\[npc-conversation\] \d+ checks, 0 failures'),
    'npc-people': ('tests/test_npc_people.gd', r'\[npc-people\] \d+ checks, 0 failures'),
    'npc-profile-ui': ('tests/test_npc_profile_ui.gd', r'\[npc-profile-ui\] \d+ checks, 0 failures'),
    'npc-shop-site': ('tests/test_npc_shop_site.gd', r'\[npc-shop-site\] \d+ checks, 0 failures'),
    'npc-rules': ('tests/test_npc_rules.gd', r'\[npc-rules\] \d+ checks, 0 failures'),
    'shop-rules': ('tests/test_shop_rules.gd', r'\[shop-rules\] \d+ checks, 0 failures'),
    # 商店图标网格真实渲染：与背包同款格子/分页/气泡，三种窗口各一张。
    'visual-shop-grid': ('tools/capture_shop_grid.gd', r'\[shop-grid-render\] \d+ checks, 0 failures'),
    # 霓虹花园菜园桥：可走面从模型派生、豆豆站上去、靠近时头顶招呼一句。
    'garden-npc': ('tests/test_garden_npc.gd', r'\[garden-npc\] \d+ checks, 0 failures'),
    # 角色头顶招呼气泡（与底部对话框同风格）：真实渲染，验形状/换行/尾巴指向。
    'visual-garden-bubble': ('tools/capture_garden_bubble.gd', r'\[bubble-render\] \d+ checks, 0 failures'),
    'npc-world': ('tests/test_npc_world.gd', r'\[npc-world\] \d+ checks, 0 failures'),
    'npc-performance': ('tests/test_npc_performance.gd', r'\[npc-performance\] \d+ checks, 0 failures'),
    'npc-clock': ('tests/test_npc_clock.gd', r'\[npc-clock\] \d+ checks, 0 failures'),
    'rooftop-npc-access': ('tests/test_rooftop_npc_access.gd', r'\[rooftop-npc-access\] \d+ checks, 0 failures'),
    'visual-npc-world': ('tools/capture_npc_world.gd', r'\[npc-world-render\].*0 failures'),
    'npc-appearance': ('tests/test_npc_appearance.gd', r'\[npc-appearance\] \d+ checks, 0 failures'),
    'visual-npc-appearance': ('tools/capture_npc_appearance.gd', r'\[npc-appearance-render\] \d+ PNG, 0 failures'),
    'residence': ('tests/test_residence.gd', r'\[residence\] \d+ checks, 0 failures'),
    'visual-residence': ('tests/test_residence.gd', r'\[residence\] \d+ checks, 0 failures'),
    'flower-crops': ('tests/test_flower_crops.gd', r'\[flower-crops\] \d+ checks, 0 failures'),
    'npc-careers': ('tests/test_npc_careers.gd', r'\[npc-careers\] \d+ checks, 0 failures'),
    'home-upgrade': ('tests/test_home_upgrade.gd', r'\[home-upgrade\] [1-9]\d* checks, 0 failures'),
    'visual-home-upgrade': ('tests/test_home_upgrade.gd', r'\[home-upgrade\] [1-9]\d* checks, 0 failures'),
    'npc-integration': ('tests/test_npc_integration.gd', r'\[npc-integration\] \d+ checks, 0 failures'),
    'npc-relocation': ('tests/test_npc_relocation.gd', r'\[npc-relocation\] \d+ checks, 0 failures'),
    'npc-save': ('tests/test_npc_save.gd', r'\[npc-save\] \d+ checks, 0 failures'),
    'npc-save-seed': ('tests/test_npc_save.gd', r'\[npc-save\] \d+ checks, 0 failures'),
    'npc-save-restart': ('tests/test_npc_save.gd', r'\[npc-save\] \d+ checks, 0 failures'),
    'visual-npc-release': ('tools/capture_npc_release.gd', r'\[npc-release-render\] \d+ checks, 0 failures'),
    'visual-npc-people': ('tools/capture_npc_people.gd', r'\[npc-people-render\] \d+ checks, 0 failures'),
    'parity': ('tests/test_core.gd', r'\d+ checks, 0 failures'),
    'farming': ('tests/test_farming.gd', r'\[farming\] \d+ checks, 0 failed'),
    # 作物品种与四阶段形态：隔离运行，不加载 main.tscn（SEA-CROP-R05 的证据）。
    'crops': ('tests/test_crops.gd', r'\[crops\] \d+ checks, 0 failed'),
    # 作物 12 阶段真实渲染：正视图 + 俯视图，作为 SEA-CROP-R06 的渲染证据。
    # 必须以 visual- 开头，harness 才会给真实渲染器；headless 下截不了图（会挂住）。
    'visual-crops': ('tools/capture_crops.gd', r'\[crops-render\] \d+ checks, 0 failures'),
    # 两个 Blender 派生植物库只消费本入口导出的原生 Godot 网格快照；
    # runner 负责隔离 user://，输出写到 SEA_WORK_ROOT 工程外。
    'botanical-library-extract': ('tools/extract_botanical_libraries.gd', r'\[botanical-library-extract\] \d+ checks, 0 failures'),
    'click': ('tests/test_click_controls.gd', r'\[click-controls\] \d+ checks, 0 failures'),
    # 键盘操控：方向键走人 / 划船、镜头不再被方向键平移、E 上下船
    # （SEA-MOVE-R20 / SEA-NAV-R15 / SEA-CAMERA-R12 / SEA-INTERACT-R13）。
    'keyboard-control': ('tests/test_keyboard_control.gd', r'\[keyboard-control\] \d+ checks, 0 failures'),
    'keyboard-panels': ('tests/test_keyboard_panels.gd', r'\[keyboard-panels\] \d+ checks, 0 failures'),
    'visual-keyboard-panels': ('tests/test_keyboard_panels.gd', r'\[keyboard-panels\] \d+ checks, 0 failures'),
    'keyboard-building': ('tests/test_keyboard_building.gd', r'\[keyboard-building\] \d+ checks, 0 failures'),
    'quick-tools': ('tests/test_quick_tools.gd', r'\[quick-tools\] \d+ checks, 0 failures'),
    'visual-quick-tools': ('tests/test_quick_tools.gd', r'\[quick-tools\] \d+ checks, 0 failures'),
    'keyboard-farm-loop': ('tests/test_keyboard_farm_loop.gd', r'\[keyboard-farm-loop\] \d+ checks, 0 failures'),
    'visual-keyboard-farm-loop': ('tests/test_keyboard_farm_loop.gd', r'\[keyboard-farm-loop\] \d+ checks, 0 failures'),
    'visual-keyboard-building': ('tests/test_keyboard_building.gd', r'\[keyboard-building\] \d+ checks, 0 failures'),
    'keyboard-entry': ('tests/test_keyboard_entry.gd', r'\[keyboard-entry\] \d+ checks, 0 failures'),
    'keyboard-travel': ('tests/test_keyboard_travel.gd', r'\[keyboard-travel\] \d+ checks, 0 failures'),
    # 手感参数：加减速时间常数、反向弧线、步频耦合、镜头前视/零滞后、船转向惯性与侧滑、E 去抖
    # （SEA-MOVE-R22 / SEA-CAMERA-R13 / SEA-NAV-R16）。
    'control-feel': ('tests/test_control_feel.gd', r'\[control-feel\] \d+ checks, 0 failures'),
    'shift-jog': ('tests/test_shift_jog.gd', r'\[shift-jog\] \d+ checks, 0 failures'),
    'visual-shift-jog': ('tests/test_shift_jog.gd', r'\[shift-jog\] \d+ checks, 0 failures'),
    'facing-interaction': ('tests/test_facing_interaction.gd', r'\[facing-interaction\] \d+ checks, 0 failures'),
    'visual-facing-interaction': ('tests/test_facing_interaction.gd', r'\[facing-interaction\] \d+ checks, 0 failures'),
    # 纯键盘可达性：采集点在场且站得上去、船上 E 能打捞/靠岸、泊位里朝岸=下船。
    # （SEA-GATHER-R04/R05 / SEA-INTERACT-R15/R16 / SEA-MOVE-R24）
    'interaction-reach': ('tests/test_interaction_reach.gd', r'\[interaction-reach\] \d+ checks, 0 failures'),
    'visual-interaction-reach': ('tools/capture_interaction_reach.gd', r'\[interaction-reach-render\] failures=0'),
    'probe-control-gaps': ('tools/probe_indoor_keys.gd', r'\[gap\] '),
    'probe-gather-reach': ('tools/probe_gather_reach.gd', r'\[gr\] '),
    'management': ('tests/test_management_loop.gd', r'\[management\] \d+ checks, 0 failed'),
    'camera': ('tests/test_camera_follow.gd', r'\[camera-follow\].*failures=0'),
    # 缩放上限 38 m：连续往外滚拉不出去，往里仍能到 9 m（SEA-CAMERA-R11，真实渲染）。
    'visual-camera-zoom': ('tools/capture_camera_zoom.gd', r'\[camera-zoom\] \d+ checks, 0 failures'),
    # 取景对照探针：同一构图只改距离，各存一张图（SEA_ZOOM_SET="38,54.25,78"）。
    'visual-zoom-framing': ('tools/probe_zoom_framing.gd', r'\[framing\] '),
    # 取景标定：同一栋家园小屋在不同距离下占画面多宽，用来把"看图定距离"变成可复算的数。
    'visual-home-framing': ('tools/probe_home_framing.gd', r'\[home-framing\] distance='),
    # 连通块包围盒量尺：同一算法跑参考图与候选图，系统偏差互相抵消。
    # 参考图路径由 SEA_FRAMING_REF 给绝对路径（不放 assets）；不给则只输出候选宽度。
    'visual-silhouette': ('tools/probe_silhouette.gd', r'\[silhouette\] (done|no reference)'),
    # 交互热区必须跟着物体走：出货箱曾偏 2.07 米，看得见却点不到。
    'interact-focus': ('tests/test_interact_focus.gd', r'\[interact-focus\] \d+ checks, 0 failures'),
    # 走不到的地方点开操作菜单：图标贴边可命中、菜单钉住、逐项写明原因。
    # 交互热区按模型本体算：土箱之间的甲板缝不能被吞，否则点地面走不了路。
    'pick-mesh': ('tests/test_pick_mesh.gd', r'\[pick-mesh\] \d+ checks, 0 failures'),
    'visual-pick-mesh': ('tools/capture_pick_mesh.gd', r'\[shot\] done'),
    'unreachable-menu': ('tests/test_unreachable_menu.gd', r'\[unreachable-menu\] \d+ checks, 0 failures'),
    # 点船 = 上船；靠岸图标随「点击会干什么」换宿主（岸上贴船、船上贴码头）。
    'board-click': ('tests/test_board_by_click.gd', r'\[board-click\] \d+ checks, 0 failures'),
    'ocean': ('tests/test_ocean.gd', r'\[ocean\].*failures=0'),
}
CORE = list(TESTS)
TESTS.update({
    'home-upgrade-seed': ('tests/test_home_upgrade.gd', r'\[home-upgrade\] [1-9]\d* checks, 0 failures'),
    'home-upgrade-restart': ('tests/test_home_upgrade.gd', r'\[home-upgrade\] [1-9]\d* checks, 0 failures'),
    'surface-collision-authoring': ('tools/probe_surface_collision_authoring.gd', r'\[surface-collision-authoring\] complete'),
    'editor-workshop': ('', r'\[workshop-editor\] \d+ checks, 0 failures'),
    'editor-workshop-upgrade': ('', r'\[workshop-upgrade\] \d+ checks, 0 failures'),
    'surface-paint': ('tests/test_surface_paint.gd', r'\[surface-paint\] [1-9]\d* checks, 0 failures'),
    'workshop-camera': ('tests/test_workshop_camera.gd', r'\[workshop-camera\] [1-9]\d* checks, 0 failures'),
    'editor-workshop-surface': ('', r'\[workshop-surface-editor\] [1-9]\d* checks, 0 failures'),
    'workshop-attachments': ('tests/test_workshop_attachments.gd', r'\[workshop-attachments\] [1-9]\d* checks, 0 failures'),
    'editor-workshop-attachments': ('', r'\[workshop-attachments-editor\] [1-9]\d* checks, 0 failures'),
    'editor-workshop-switch': ('', r'\[workshop-switch\] [1-9]\d* checks, 0 failures'),
    'workshop-adjustment': ('tests/test_workshop_adjustment.gd', r'\[workshop-adjustment\] \d+ checks, 0 failures'),
    'workshop-random': ('tests/test_workshop_random.gd', r'\[workshop-random\] \d+ checks, 0 failures'),
    'workshop-damage': ('tests/test_workshop_damage.gd', r'\[workshop-damage\] \d+ checks, 0 failures'),
    'plant-performance': ('tests/test_plant_performance.gd', r'\[plant-performance\] \d+ checks, 0 failures'),
    'plant-canopy': ('tests/test_plant_canopy.gd', r'\[plant-canopy\] \d+ checks, 0 failures'),
    'plant-canopy-preview': ('tests/test_plant_canopy.gd', r'\[plant-canopy-preview\] visual_only \d+ checks, 0 failures'),
    'plant-integration': ('tests/test_plant_integration.gd', r'\[plant-integration\] \d+ checks, 0 failures'),
    'host-scene-guard': ('tests/test_host_scene_guard.gd', r'\[host-scene-guard\] \d+ checks, 0 failures'),
    'plant-authoring': ('tests/test_plant_authoring.gd', r'\[plant-authoring\] \d+ checks, 0 failures'),
    'editor-plant': ('', r'\[plant-editor\] \d+ checks, 0 failures'),
    'editor-scene-assembly': ('', r'\[scene-assembly\] \d+ checks, 0 failures'),
    'verify-attachment-library': ('tests/test_building_attachments_library.gd', r'\[attachment-library\] \d+ checks, 0 failures'),
    'building-attachments': ('tests/test_building_attachments.gd', r'BUILDING_ATTACHMENTS_RESULT .*"passed":true'),
    'build-attachment-library': ('tools/build_attachment_library.gd', r'ATTACHMENT_LIBRARY_RESULT .*"passed":true'),
    'visual-building-attachments': ('tests/test_building_attachments_visual.gd', r'\[building-attachments-visual\] \d+ checks, 0 failures'),
    'editor-building-attachments': ('', r'\[building-attachments-editor\] \d+ checks, 0 failures'),
    'workshop-samples': ('tools/export_workshop_samples.gd', r'\[workshop-samples\] \d+ checks, 0 failures'),
    'workshop-rules': ('tests/test_workshop_rules.gd', r'\[workshop-rules\] \d+ checks, 0 failures'),
    'workshop-shell': ('tests/test_workshop_shell.gd', r'\[workshop-shell\] \d+ checks, 0 failures'),
    'workshop-union': ('tests/test_workshop_union.gd', r'\[workshop-union\] \d+ checks, 0 failures'),
    'workshop-architecture': ('tests/test_workshop_architecture.gd', r'\[workshop-architecture\] \d+ checks, 0 failures'),
    'workshop-deep': ('tests/test_workshop_deep.gd', r'\[workshop-deep\] \d+ checks, 0 failures'),
    'workshop-integration': ('tests/test_workshop_integration.gd', r'\[workshop-integration\] \d+ checks, 0 failures'),
    'visual-workshop': ('tools/capture_workshop.gd', r'\[workshop-render\] \d+ checks, 0 failures'),
    'visual-vegetation': ('tools/capture_vegetation.gd', r'\[vegetation-render\] 0 failures'),
    'visual-vegetation-study': ('tools/capture_vegetation_study.gd', r'\[vegetation-study\] complete'),
    'visual-proton-scatter': ('tools/capture_proton_scatter.gd', r'\[proton-scatter-trial\] 0 failures'),
    'visual-proton-preview': ('tests/test_proton_preview.gd', r'\[proton-preview\] 11542 instances, 0 failures'),
    'vegetation-contract': ('tests/test_vegetation.gd', r'\[vegetation\] \d+ checks, 0 failures'),
    'visual-vegetation-performance': ('tools/profile_vegetation.gd', r'\[vegetation-performance\] complete'),
    'neon-garden-quarter': ('tests/test_neon_garden_quarter.gd', r'\[neon-garden-quarter\] \d+ checks, 0 failures'),
    # 家园外围残楼围挡：20 段接入主场景，四边连续挡船、不侵入可活动范围（SEA-ASSET-R47）。
    'sea-barrier': ('tests/test_sea_barrier.gd', r'\[sea-barrier\] \d+ checks, 0 failures'),
    'visual-sea-barrier': ('tools/capture_sea_barrier.gd', r'\[sea-barrier-render\] 0 failures'),
    'visual-neon-garden-quarter': ('tests/test_neon_garden_quarter.gd', r'\[neon-garden-quarter\] \d+ checks, 0 failures'),
    'rowing-fit': ('tests/test_rowing_fit.gd', r'\[rowing-fit\] \d+ checks, 0 failures'),
    'visual-rowing-fit': ('tests/test_rowing_fit.gd', r'\[rowing-fit\] \d+ checks, 0 failures'),
    'visual-rowing-game': ('tools/capture_rowing_fit.gd', r'\[rowing-game\] \d+ checks, 0 failures'),
    # 划船装配标尺：角色整体尺度、座板、桨架、握柄与桨叶的实际米制关系（只读探针）。
    'rowing-scale-probe': ('tools/probe_rowing_scale.gd', r'\[rowing-scale\] '),
    'building-5m-experience': ('tests/test_building_5m_experience.gd', r'\[building-5m-experience\] \d+ checks, 0 failures'),
    'visual-building-5m-experience': ('tests/test_building_5m_experience.gd', r'\[building-5m-experience\] \d+ checks, 0 failures'),
    'building-5m-rules': ('tests/test_building_5m_rules.gd', r'\[building-5m-rules\] \d+ checks, 0 failures'),
    'building-construction': ('tests/test_building_construction.gd', r'\[building-construction\] \d+ checks, 0 failures'),
    'workshop-dock': ('tests/test_workshop_dock.gd', r'\[workshop-dock\] \d+ checks, 0 failures'),
    'visual-workshop-dock': ('tests/test_workshop_dock.gd', r'\[workshop-dock\] \d+ checks, 0 failures'),
    'visual-building-construction': ('tests/test_building_construction.gd', r'\[building-construction\] \d+ checks, 0 failures'),
    'building-ui-unified': ('tests/test_building_ui_unified.gd', r'\[building-ui-unified\] \d+ checks, 0 failures'),
    'visual-building-ui-unified': ('tests/test_building_ui_unified.gd', r'\[building-ui-unified\] \d+ checks, 0 failures'),
    'building-demolition': ('tests/test_building_demolition.gd', r'\[building-demolition\] \d+ checks, 0 failures'),
    'building-surfaces': ('tests/test_building_surfaces.gd', r'\[building-surfaces\] \d+ checks, 0 failures'),
    'visual-building-surfaces': ('tests/test_building_surfaces.gd', r'\[building-surfaces\] \d+ checks, 0 failures'),
    'visual-recipe-cards': ('tools/capture_recipe_cards.gd', r'\[recipe-cards\] \d+ checks, 0 failures'),
    'visual-kit-uv': ('tools/capture_kit_uv.gd', r'\[kit-uv\] \d+ checks, 0 failures'),
    'kit-safety': ('tests/test_kit_safety.gd', r'\[kit-safety\] \d+ checks, 0 failures'),
    # 平台只有一类：旧板与两种浮台必须贴边拼、接缝可走、不能隔空起板（SEA-BUILDING-R22）。
    'building-join': ('tests/test_building_join.gd', r'\[building-join\] \d+ checks, 0 failures'),
    'building-save-compat': ('tests/test_building_save_compat.gd', r'\[building-save-compat\] \d+ checks, 0 failures'),
    'visual-building-save-compat': ('tests/test_building_save_compat.gd', r'\[building-save-compat\] \d+ checks, 0 failures'),
    # 全模板玩家模拟：12 框架全部拼装、真实胶囊通行与上楼、10 摆件落新平台、整档存读（SEA-BUILDING-R23）。
    'building-simulate': ('tests/test_building_simulate.gd', r'\[building-simulate\] \d+ checks, 0 failures'),
    # 同一模拟的真实渲染版：给合成后的房子与摆件台各抓一张图。
    'visual-building-simulate': ('tests/test_building_simulate.gd', r'\[building-simulate\] \d+ checks, 0 failures'),
    # 维护边界：目录共享对象被改写可被发现、查询返回副本、不反向依赖单例/测试。
    'building-decoupling': ('tests/test_building_decoupling.gd', r'\[building-decoupling\] \d+ checks, 0 failures'),
    # 性能门禁：吸附求解保持近线性，且与参考实现逐项一致（SEA-BUILDING-R24）。
    'building-perf': ('tests/test_building_perf.gd', r'\[building-perf\] \d+ checks, 0 failures'),
    'building-kit': ('tests/test_building_kit.gd', r'\[building-kit\] \d+ checks, 0 failures'),
    'visual-building-kit': ('tests/test_building_kit.gd', r'\[building-kit\] \d+ checks, 0 failures'),
    'ocean-pickups': ('tests/test_ocean_pickups.gd', r'\[ocean-pickups\] \d+ checks, 0 failures'),
    # SEA-FISHING：钓鱼规则层 + 主场景接线。旧「停船 1.6 秒捞一条鱼」已被整体替换，
    # 它的链路断言在 quick-tools 里已失效（引用了不存在的 PICK_PHASE_SAILING）。
    'fishing': ('tests/test_fishing.gd', r'\[fishing\] \d+ checks, 0 failures'),
    'visual-fishing': ('tests/test_fishing.gd', r'\[fishing\] \d+ checks, 0 failures'),
    # 三个抓图工具必须以 visual- 开头：它们要真渲染器（不带 --headless），
    # 且都靠 `-- --skip-title --nosave` 跳过标题层与读档（见各文件头）。
    # 没登记进 runner 时只能手工跑，账本里的证据不可复现。
    'visual-fishing-poses': ('tools/capture_fishing_poses.gd', r'\[fishing-pose\] \d+ checks, 0 failures'),
    'visual-fishing-scene': ('tools/capture_fishing_scene.gd', r'\[fishing-scene\] \d+ checks, 0 failures'),
    'visual-fish-codex': ('tools/capture_fish_codex.gd', r'\[fish-codex\] \d+ checks, 0 failures'),
    'wood-density': ('tests/test_wood_density.gd', r'\[wood-density\] \d+ checks, 0 failures'),
    'wood-bundles': ('tests/test_wood_bundles.gd', r'\[wood-bundles\] \d+ checks, 0 failures'),
    'visual-wood-bundles': ('tests/test_wood_bundles.gd', r'\[wood-bundles\] \d+ checks, 0 failures'),
    'visual-ocean-pickups': ('tools/capture_ocean_pickups.gd', r'\[ocean-pickups-render\] \d+ checks, 0 failures'),
    'walk-on-planters': ('tests/test_walk_on_planters.gd', r'\[walk-on-planters\] \d+ checks, 0 failures'),
    'visual-walk-on-planters': ('tests/test_walk_on_planters.gd', r'\[walk-on-planters\] \d+ checks, 0 failures'),
    'character-motor': ('tests/test_character_motor.gd', r'\[character-motor\] \d+ checks, 0 failures'),
    'actor-presentation': ('tests/test_actor_presentation.gd', r'\[actor-presentation\] \d+ checks, 0 failures'),
    'harvest-receive': ('tests/test_harvest_receive.gd', r'\[harvest-receive\] \d+ checks, 0 failures'),
    'visual-harvest-receive': ('tests/test_harvest_receive.gd', r'\[harvest-receive\] \d+ checks, 0 failures'),
    'ground-space': ('tests/test_ground_space.gd', r'\[ground-space\] \d+ checks, 0 failures'),
    'character-space-save': ('tests/test_character_space_save.gd', r'\[character-space-save\] \d+ checks, 0 failures'),
    'walk-facing': ('tests/test_walk_facing.gd', r'\[walk-facing\] \d+ checks, 0 failures'),
    # 码头栈桥两处围栏缺口：矩形越界点必须拒绝、甲板自身必须仍可走（SEA-MOVE-R01）。
    'walk-deck-fit': ('tests/test_walk_deck_fit.gd', r'\[walk-deck-fit\] \d+ checks, 0 failures'),
    # 栈桥栏杆绳是行走的真正边界：矩形必须落在绳内沿以内。
    # 关键在"从模型几何现场量绳位"——绳挪了判据自动跟着改，脱节会被当场抓住。
    'rope-bounds': ('tests/test_rope_bounds.gd', r'\[rope-bounds\] \d+ checks, 0 failures'),
    'visual-walk-facing': ('tests/test_walk_facing.gd', r'\[walk-facing\] \d+ checks, 0 failures'),
    'visual-building-fit': ('tools/capture_building_fit.gd', r'\[building-fit\] \d+ checks, 0 failures'),
    'boat-water-contact': ('tests/test_boat_water_contact.gd', r'\[boat-water-contact\] \d+ checks, 0 failures'),
    'visual-boat-water-contact': ('tests/test_boat_water_contact.gd', r'\[boat-water-contact\] \d+ checks, 0 failures'),
    'building-seed': ('tests/test_building_restart.gd', r'\[building-restart\] \d+ checks, 0 failures'),
    'building-restart': ('tests/test_building_restart.gd', r'\[building-restart\] \d+ checks, 0 failures'),
    'building': ('tests/test_building.gd', r'\[building\] \d+ checks, 0 failures'),
    'building-integration': ('tests/test_building_integration.gd', r'\[building-integration\] \d+ checks, 0 failures'),
    # 建造要先走过去：点远处虚影只排队，站定了才扣材料开工。
    'building-approach': ('tests/test_building_approach.gd', r'\[building-approach\] \d+ checks, 0 failures'),
    'building-open-rules': ('tests/test_building_open_rules.gd', r'\[building-open-rules\] \d+ checks, 0 failures'),
    'building-space': ('tests/test_building_space.gd', r'\[building-space\] \d+ checks, 0 failures'),
    'building-ocean': ('tests/test_building_ocean.gd', r'\[building-ocean\] \d+ checks, 0 failures'),
    'landing-markers': ('tests/test_landing_markers.gd', r'\[landing-markers\] \d+ checks, 0 failures'),
    'visual-landing-markers': ('tests/test_landing_markers.gd', r'\[landing-markers\] \d+ checks, 0 failures'),
    # 海上地图：你自己的位置用真实世界坐标投影，太阳房在家园钉一个固定徽标。
    # 单独一项，因为 map 页只有打开时才构建，普通 UI 回归不会经过它。
    'island-atlas': ('tests/test_island_atlas.gd', r'\[island-atlas\] \d+ checks, 0 failures'),
    'visual-island-atlas': ('tools/capture_island_atlas.gd', r'\[island-atlas-render\] \d+ checks, 0 failures'),
    'visual-building-ocean': ('tests/test_building_ocean.gd', r'\[building-ocean\] \d+ checks, 0 failures'),
    'building-open-seed': ('tests/test_building_open_restart.gd', r'\[building-open-restart\] \d+ checks, 0 failures'),
    'building-open-restart': ('tests/test_building_open_restart.gd', r'\[building-open-restart\] \d+ checks, 0 failures'),
    'visual-building-diy': ('tests/test_building_diy_visual.gd', r'\[building-diy-visual\] \d+ checks, 0 failures'),
    # Diagnostic reproduction, not acceptance of the documented construction guarantees.
    'building-boundary-audit': ('tools/probe_building_boundary_audit.gd', r'\[building-boundary-audit\] \d+ checks, 0 failures'),
    'visual-building-boundary-audit': ('tools/probe_building_boundary_audit.gd', r'\[building-boundary-audit\] \d+ checks, 0 failures'),
    # 浮层进度条：拾取/建造共用一份自绘细条，且拾取条只在最后约 2 秒航程出现。
    # 这两点都不会报错，只会在画面上"看起来不对"，必须显式断言。
    'progress-bars': ('tools/check_progress_bars.gd', r'\[progress-bars\] \d+ checks, 0 failures'),
    # 右下角只剩一枚动物森友会式关闭键（SEA-UI-R47）：贴角、略歪、无键盘文案、点得动。
    'close-hint': ('tools/check_close_hint.gd', r'\[close-hint\] \d+ checks, 0 failures'),
    'visual-close-hint': ('tools/capture_close_hint.gd', r'\[close-hint-render\] \d+ checks, 0 failures'),
    # 拾取进度条的真实渲染证据：航行段不画条、贴近目标才画。
    'visual-pickup-progress': ('tools/capture_pickup_progress.gd', r'\[pickup-progress\] \d+ checks, 0 failures'),
    'visual-building': ('tests/test_building_visual.gd', r'\[visual-building\] \d+ checks, 0 failures'),
    'visual-build-approach': ('tools/capture_build_approach.gd', r'\[shot\] done'),
    'visual-submerged-water-light': ('tests/test_submerged_water_light.gd', r'\[submerged-water-light\] \d+ checks, 0 failures'),
    # 水层专项：水上必须有活动区域与水面阻挡，水下必须无阻挡无碰撞无交互且整体低于水面。
    # 规则出处 docs/standards/水层分类与空间职责.md；按节点自己声明的 water_layer 派生，
    # 不再依赖 test_submerged_neighborhood 里那份写死的六栋名字列表。
    'water-layer': ('tests/test_water_layer.gd', r'\[water-layer\] \d+ checks, 0 failures'),
    'submerged-neighborhood': ('tests/test_submerged_neighborhood.gd', r'\[submerged-neighborhood\] \d+ checks, 0 failures'),
    # 沉没街景十栋（SEA-ASSET-R42）：材质必须序列化在预制体里、逐 surface 角色对得上、
    # 全部低于水面、不与家园/横滨站/现有六栋穿模、不影响航线与岸线。
    'submerged-street': ('tests/test_submerged_street.gd', r'\[submerged-street\] \d+ checks, 0 failures'),
    'visual-submerged-street': ('tests/test_submerged_street.gd', r'\[submerged-street\] \d+ checks, 0 failures'),
    'visual-submerged-neighborhood': ('tests/test_submerged_neighborhood.gd', r'\[submerged-neighborhood\] \d+ checks, 0 failures'),
    'reference-skiff': ('tests/test_reference_skiff.gd', r'\[reference-skiff\] \d+ checks, 0 failures'),
    'visual-reference-skiff': ('tests/test_reference_skiff.gd', r'\[reference-skiff\] \d+ checks, 0 failures'),
    # 海上悬浮商铺：位置=阳光房主体正南 50 米、材质序列化在预制体里、只导 4 个运行网格。
    'sea-supply-probe': ('tools/probe_sea_supply.gd', r'\[sea-supply-probe\] '),
    'sunroom-body-probe': ('tools/probe_sunroom_body.gd', r'\[sunroom-probe\] '),
    # 海上补给站：浮店作为最小区块，涵盖登记/甲板/泊位/上岸/柜台/存档校验。
    'sea-supply': ('tests/test_gift_kiosk.gd', r'\[sea-supply\] \d+ checks, 0 failures'),
    # 顶层牧场：原顶部梯段不挪位，整楼下沉至仅最后一段在水上，登陆可达屋顶。
    'rooftop-ranch': ('tests/test_rooftop_ranch.gd', r'\[rooftop-ranch\] \d+ checks, 0 failures'),
    'round-home': ('tests/test_round_home.gd', r'\[round-home\] [1-9]\d* checks, 0 failures'),
    'rooftop-ranch-safety': ('tests/test_rooftop_ranch_safety.gd', r'\[rooftop-ranch-safety\] \d+ checks, 0 failures'),
    'rooftop-house-repair': ('tests/test_rooftop_ranch.gd', r'\[rooftop-ranch\] \d+ checks, 0 failures'),
    'visual-rooftop-house-repair': ('tests/test_rooftop_ranch.gd', r'\[rooftop-ranch\] \d+ checks, 0 failures'),
    'ranch-deck-probe': ('tools/probe_ranch_decks.gd', r'DOCKEDGE world='),
    'visual-rooftop-ranch': ('tests/test_rooftop_ranch.gd', r'\[rooftop-ranch\] \d+ checks, 0 failures'),
    'floating-shop': ('tests/test_gift_kiosk.gd', r'\[floating-shop\] \d+ checks, 0 failures'),
    'building-scale-reference': ('tools/probe_building_scale.gd', r'\[building-scale-reference\] \d+ rows, 0 failures'),
    'visual-floating-shop': ('tools/capture_gift_kiosk.gd', r'\[gift-kiosk-render\] \d+ checks, 0 failures'),
	'visual-corner-notebook': ('tests/test_corner_notebook.gd', r'\[corner-notebook\] \d+ checks, 0 failures'),
    'title-clock-seed': ('tests/seed_title_clock.gd', r'\[title-clock-seed\] ok=true'),
    'visual-title-screen-day': ('tests/test_title_saved_time.gd', r'\[title-saved\] \d+ checks, 0 failures'),
    'visual-title-screen-night': ('tests/test_title_saved_time.gd', r'\[title-saved\] \d+ checks, 0 failures'),
    'visual-title-screen-dawn': ('tests/test_title_saved_time.gd', r'\[title-saved\] \d+ checks, 0 failures'),
    'visual-boat-lamp': ('tests/test_boat_navigation_lamp.gd', r'\[boat-navigation-lamp\] \d+ checks, 0 failures'),
    'visual-atmosphere': ('tests/test_atmosphere.gd', r'\[atmosphere\] \d+ checks, 0 failures'),
    'water-params': ('tools/check_water_params.gd', r'\[water-params\] PASS 吸收式'),
    'visual-home-lighting': ('tests/test_home_lighting.gd', r'\[home-lighting\] \d+ checks, 0 failures'),
    'pocket-services': ('tests/test_pocket_services.gd', r'\[pocket-services\].*0 failures'),
    'visual-pocket-services': ('tests/test_pocket_services.gd', r'\[pocket-services\].*0 failures'),
    'visual-cabin-dayparts': ('tests/test_cabin_dayparts.gd', r'\[cabin-dayparts\] \d+ checks, 0 failures'),
    'pocket-bubbles': ('tests/test_pocket_bubbles.gd', r'\[pocket-bubbles\].*0 failures'),
    # 口袋拖拽整理 + 购买数量 +/−：顺序要持久化、买多份要原子。
    'pocket-drag-buy': ('tools/check_pocket_drag_buy.gd', r'\[pocket-drag-buy\] \d+ checks, 0 failures'),
    # 拖拽整理与购买数量的真实渲染：数量选择器长什么样、拖拽手感如何。
    'visual-pocket-drag-buy': ('tools/capture_pocket_drag_buy.gd', r'\[pocket-ui\] \d+ checks, 0 failures'),
    'visual-pocket-bubbles': ('tests/test_pocket_bubbles.gd', r'\[pocket-bubbles\].*0 failures'),
    # 作物按「天」结算：睡一觉就是一天，醒来那一帧就是新状态，07:00 不能长第二遍。
    # 现场反馈过一次「12:00 浇水、次日 06:00 醒来还是昨天的状态」，所以这条量时刻不量数值。
    'farm-day-change': ('tests/test_farm_day_change.gd', r'\[farm-day-change\] \d+ checks, 0 failures'),
    'sleep-cycle': ('tests/test_sleep_cycle.gd', r'\[sleep-cycle\].*0 failures'),
    # SEA-ROOM：从门口进屋的过场、剖切换面、室内行走、床上睡觉、床铺布置与存档往返。
    'room': ('tests/test_room.gd', r'\[room\] \d+ checks, 0 failures'),
    'room-decoration': ('tests/test_room_decoration.gd', r'\[room-decoration\] [1-9]\d* checks, 0 failures'),
    'visual-room-decoration': ('tests/test_room_decoration.gd', r'\[room-decoration\] 4 PNG\s+\[room-decoration\] [1-9]\d* checks, 0 failures'),
    'room-decoration-restart': ('tests/test_room_decoration.gd', r'\[room-decoration\] [1-9]\d* checks, 0 failures'),
    'keepsakes': ('tests/test_keepsakes.gd', r'\[keepsakes\] [1-9]\d* checks, 0 failures'),
    'visual-keepsakes': ('tests/test_keepsakes.gd', r'(?s)\[keepsakes\] room PNG: .+?\n.*\[keepsakes\] [1-9]\d* checks, 0 failures'),
    'dive-pickup-spacing': ('tests/test_dive_pickup_spacing.gd', r'\[pickup-spacing\] [1-9]\d* checks, 0 failures'),
    'home-seabed-keepsakes': ('tests/test_home_seabed_keepsakes.gd', r'\[home-seabed-keepsakes\] [1-9]\d* checks, 0 failures'),
    'visual-home-seabed-keepsakes': ('tests/test_home_seabed_keepsakes.gd', r'\[home-seabed-keepsakes\] 4 PNG\s+\[home-seabed-keepsakes\] [1-9]\d* checks, 0 failures'),
    'seabed-materials': ('tests/test_seabed_materials.gd', r'\[seabed-materials\] [1-9]\d* checks, 0 failures'),
    'visual-seabed-materials': ('tests/test_seabed_materials.gd', r'\[seabed-materials\] \d+ PNG\s+\[seabed-materials\] [1-9]\d* checks, 0 failures'),
    # 同一份专项的真实渲染版：门口 / 室内 / 床铺 / 前厅 / 换面剖切 / 夜景。
    'visual-room': ('tools/capture_room.gd', r'\[room-render\] 0 failures'),
    # 室内环绕机位的实拍：绕房间转一圈（四个方位）+ 最近/最远/最低/最高，
    # 专门盯「转过去会不会冒出暗板、白杆、缺墙」这类只有看渲染才抓得到的缺陷。
    'visual-room-orbit': ('tools/capture_room_orbit.gd', r'\[room-orbit\] done'),
    # 黑幕文字要停得够久：两段文字各自至少 2 秒、淡入淡出不少于 0.4 秒。
    # 只认常量不够，测试里还实测「全黑后 1.6 秒仍完整可见」。
    'visual-sleep-cycle': ('tests/test_sleep_cycle.gd', r'\[sleep-cycle\].*0 failures'),
    # 体力：行为扣费、疲劳提醒、见底强制休息、次日减半、右下角体力条与存档往返。
    'energy': ('tests/test_energy.gd', r'\[energy\] \d+ checks, 0 failures'),
    'visual-energy': ('tests/test_energy.gd', r'\[energy\] \d+ checks, 0 failures'),
    # 家园补给站升级为渔场：入口、成本（木板 100 / 鱼 50）、背包+仓库付款、存档。
    'fishery': ('tests/test_fishery.gd', r'\[fishery\] \d+ checks, 0 failures'),
    'fishery-production': ('tests/test_fishery_production.gd', r'\[fishery-production\] \d+ checks, 0 failures'),
    'visual-fishery-production': ('tests/test_fishery_production.gd', r'\[fishery-production\] \d+ checks, 0 failures'),
    'fishery-site': ('tools/probe_fishery_site.gd', r'\[fishery-site\] \d+ checks, 0 failures'),
    'fishery-environment': ('tests/test_fishery_environment.gd', r'\[fishery-environment\] \d+ checks, 0 failures'),
    'visual-fishery-environment': ('tests/test_fishery_environment.gd', r'\[fishery-environment\] \d+ checks, 0 failures'),
    'visual-fishery-site': ('tools/probe_fishery_site.gd', r'\[fishery-site\] \d+ checks, 0 failures'),
    'visual-fishery': ('tests/test_fishery.gd', r'\[fishery\] \d+ checks, 0 failures'),
    # 固定浮台自己的水下底座不能挡住扩建：四面接板、原平台仍受保护、泊位那侧原因要说清。
    'building-base-neighbors': ('tests/test_building_base_neighbors.gd', r'\[base-neighbors\] \d+ checks, 0 failures'),
    'visual-plot-shipping': ('tests/test_plot_shipping_loop.gd', r'\[plot-shipping\].*0 failures'),
    'initial-planters': ('tests/test_initial_planters.gd', r'\[initial-planters\] \d+ checks, 0 failures'),
    'visual-initial-planters': ('tests/test_initial_planters.gd', r'\[initial-planters\] \d+ checks, 0 failures'),
    'title-screen': ('tests/test_title_screen.gd', r'\[title-screen\].*0 failures'),
    'visual-title-screen': ('tests/test_title_screen.gd', r'\[title-screen\].*0 failures'),
    'minimum-loop': ('tests/test_minimum_loop.gd', r'\[minimum-loop\].*0 failures'),
    'minimum-loop-visual-baseline': ('tests/test_minimum_loop_without_seabed_fauna.gd', r'\[minimum-loop\].*0 failures'),
    'visual-minimum-loop': ('tests/test_minimum_loop.gd', r'\[minimum-loop\].*0 failures'),
    'decorations': ('tests/test_scene_decorations.gd', r'\[decorations\].*failures=0'),
    'visual-decorations': ('tests/test_scene_decorations.gd', r'\[decorations\].*failures=0'),
    'save-corrupt-seed': ('tests/test_save_corrupt_seed.gd', r'\[save-corrupt-seed\] complete'),
    'save-protection': ('tests/test_save_protection.gd', r'\[save-protection\] ok=true'),
    'visual-weather': ('tools/capture_world_weather.gd', r'\[visual-weather\] complete'),
    # 昼夜光照：真实光照替代屏幕蒙版。断言正午等于基准、夜里太阳落、
    # 水面的天空反射与太阳高光跟着走，且屏幕层不再出现全屏填充。
    'daylight': ('tests/test_daylight_rig.gd', r'\[daylight\] \d+ checks, 0 failures'),
    'framework-modules': ('tests/test_framework_modules.gd', r'\[framework-modules\].*0 failures'),
    'save-seed': ('tests/test_save_seed.gd', r'\[save-seed\] ok=true'),
    'framework-integration': ('tests/test_framework_integration.gd', r'\[framework-integration\].*0 failures'),
    'solar-components': ('tests/test_solar_components.gd', r'\[solar-components\].*failures=0'),
    'sunroom-repair': ('tests/test_sunroom_repair.gd', r'\[sunroom-repair\] \d+ checks, 0 failures'),
    'sunroom-runtime': ('tests/test_sunroom_runtime.gd', r'\[sunroom-runtime\] \d+ checks, 0 failures'),
    'sunroom-animation': ('tests/test_sunroom_animation.gd', r'\[sunroom-animation\] \d+ checks, 0 failures'),
    'visual-sunroom-animation': ('tests/test_sunroom_animation.gd', r'\[sunroom-animation\] \d+ checks, 0 failures'),
    'sunroom-surface-collision': ('tests/test_sunroom_surface_collision.gd', r'\[sunroom-surface-collision\] \d+ checks, 0 failures'),
    'visual-formal-manual-sea': ('tests/test_formal_manual_sea.gd', r'\[formal-manual-sea\] [1-9]\d* checks, 0 failures'),
    'visual-formal-surface-handoff': ('tests/test_formal_surface_handoff.gd', r'\[formal-surface-handoff\] [1-9]\d* checks, 0 failures'),
    'visual-formal-sunroom-deck': ('tests/test_formal_sunroom_deck.gd', r'\[formal-sunroom-deck\] [1-9]\d* checks, 0 failures'),
    'visual-formal-default-launch': (None, r'Godot Engine v'),
    'visual-solar-cabin': ('tests/test_solar_cabin_asset.gd', r'\[solar-cabin\].*failures=0'),
    'visual-sea-style': ('tools/capture_sea_style.gd', r'\[sea-style\] complete'),
    # 鱼群专项：模型/动画/配色/单群散布 + 近景渲染证据。
    'visual-fish-schools': ('tools/capture_fish_schools.gd', r'\[fish-schools\] \d+ checks, failures=0'),
    'visual-birds': ('tools/capture_birds.gd', r'\[birds\] \d+ checks, failures=0'),
    'visual-farming': ('tools/capture_farm_cycle.gd', r'\[farm-ui\] failures=0'),
    'visual-management': ('tools/capture_management_loop.gd', r'\[management-ui\].*0 failed'),
    'visual-click': ('tools/capture_click_controls.gd', r'\[click-ui\] failures=0'),
    # 航线水纹：航路虚线已移除，落点改成贴浪面的扩散波纹。
    'visual-underwater-depth': ('tests/test_underwater_depth.gd', r'\[uw-depth\] double_sided_lighting.*PASS'),
    'visual-underwater-capture': ('tools/capture_underwater_suite.gd', r'\[uw-suite\] surface_environment_restored=true'),
    'visual-paper-fit': ('tools/check_paper_fit.gd', r'\[paper-fit\] \d+ checks, 0 failures'),
    'visual-world-text': ('tools/check_world_text.gd', r'\[world-text\] \d+ checks, 0 failures'),
    'visual-blockers': ('tools/verify_blockers.gd', r'\[blockers-check\] OK failures=0'),
    # SEA-MOVE-R01：可行走矩形必须落在真实甲板上。
    # 走路不走物理碰撞，站得住是因为 surface_y 把脚贴到那个高度 ——
    # 矩形越过甲板边缘时人物会站在水面上，不报错、不崩，只能靠量。
    'visual-walk-deck': ('tools/verify_walk_deck.gd', r'\[walk-deck\] \d+ checks, 0 failures'),
    # P 面板「光照」页：清单对账（属性名/范围）与端到端写入探针。
    # 两项都不进 core，跟其它参数工具一起按需跑。
    'lighting-params': ('tools/check_light_params.gd', r'\[lighting-params\] \d+ checks, 0 failures'),
    'lighting-panel': ('tools/probe_light_panel.gd', r'\[light-probe\] \d+ checks, 0 failures'),
    'visual-plot-menu': ('tools/capture_plot_menu.gd', r'\[visual-plot-menu\] complete'),
    'visual-salvage': ('tools/capture_salvage.gd', r'\[visual-salvage\] complete'),
    'dock-seed': ('tests/test_dock_and_seed.gd', r'\[dock-seed\] \d+ checks, 0 failures'),
    'dock-hotspot': ('tests/test_dock_hotspot.gd', r'\[dock-hotspot\] \d+ checks, 0 failures'),
    # SEA-NAV-R21：横滨铁道东西站台必须走得通（走域派生 + 跳板 + 真路径）。
    'zone2-link': ('tests/test_zone2_platform_link.gd', r'\[zone2-link\] \d+ checks, 0 failures'),
    # SEA-NAV-R22：霓虹花园左楼屋顶必须真的能上下（折返梯走域 + 浮台 + 直梯）。
    'neon-roof-access': ('tests/test_neon_roof_access.gd', r'\[neon-roof-access\] \d+ checks, 0 failures'),
    # 出货箱与码头缆绳的间距：箱子落点在场景，缆绳在组件 GLB 里，改任一边都可能重新穿模。
    'dock-rope-clearance': ('tools/verify_box_rope.gd', r'\[dock-rope\] complete'),
    # SEA-NAV-R11：150m 可航区横跨可航区常量、几何硬界、相机范围、存档回位四处，
    # 单独改任一处都不会报错，只会让「船能开多远」在雷达图和实际上不一致。
    'sail-bounds': ('tests/test_sail_bounds.gd', r'\[sail-bounds\] \d+ checks, 0 failures'),
    # SEA-TOOL：P 面板「测试」页。加资源 / 跳时间 / 换天气 / 回体力必须真的是
    # 落到各自所有者上；「测试页不锁昼夜预览」也在这一支里量 —— 锁着预览改时刻，
    # 状态变了但画面不动，看起来就像工具坏了。
    'test-tools': ('tests/test_test_tools.gd', r'\[test-tools\] \d+ checks, 0 failures'),
    # SEA-SAVE-R14：重置存档。三件事必须同时成立 —— 内存回开局、磁盘也是开局、
    # 旧进度仍可读回。只看前两条的话，把旧档删掉也能全绿。
    'avatar-customization': ('tests/test_avatar_customization.gd', r'\[avatar-customization\] \d+ checks, 0 failures'),
    'avatar-graphic': ('tests/test_avatar_graphic.gd', r'\[avatar-graphic\] \d+ checks, 0 failures'),
    'visual-avatar-graphic': ('tests/test_avatar_graphic.gd', r'\[avatar-graphic\] \d+ checks, 0 failures'),
    'visual-avatar-shoulders': ('tools/capture_avatar_shoulders.gd', r'\[avatar-shoulders\] \d+ checks, 0 failures'),
    'visual-avatar-customization': ('tools/capture_avatar_customization.gd', r'\[avatar-customization-render\] \d+ checks, 0 failures'),
    'avatar-skinning': ('tests/test_avatar_skinning.gd', r'\[avatar-skinning\] \d+ checks, 0 failures'),
    'visual-avatar-skinning': ('tests/test_avatar_skinning.gd', r'\[avatar-skinning\] \d+ checks, 0 failures'),
    'avatar-proportions': ('tests/test_avatar_proportions.gd', r'\[avatar-proportions\] \d+ checks, 0 failures'),
    'visual-avatar-proportions': ('tests/test_avatar_proportions.gd', r'\[avatar-proportions\] \d+ checks, 0 failures'),
    'avatar': ('tests/test_avatar.gd', r'\[avatar\] \d+ checks, 0 failures'),
    'avatar-restart': ('tests/test_avatar_restart.gd', r'\[avatar-restart\] \d+ checks, 0 failures'),
    'onboarding': ('tests/test_onboarding.gd', r'\[onboarding\] \d+ checks, 0 failures'),
    'first-days': ('tests/test_first_days.gd', r'\[first-days\] [1-9]\d* checks, 0 failures'),
    'shore-stride': ('tests/test_shore_stride.gd', r'\[shore-stride\] [1-9]\d* checks, 0 failures'),
    'visual-shore-stride': ('tests/test_shore_stride.gd', r'\[shore-stride\] [1-9]\d* checks, 0 failures'),
    'visual-avatar': ('tools/capture_avatar.gd', r'\[avatar-render\] \d+ checks, 0 failures'),
    'visual-avatar-stage': ('tools/capture_avatar_stage.gd', r'\[avatar-stage-render\] [1-9]\d* checks, 0 failures'),
    'save-reset': ('tests/test_save_reset.gd', r'\[save-reset\] \d+ checks, 0 failures'),
    # 重置存档的两屏：暂停菜单入口 + 确认页。只抓图，确认那一下归 save-reset。
    'visual-save-reset': ('tools/capture_save_reset.gd', r'\[save-reset-render\] 0 failures'),
})
TESTS.update({
    'visual-first-dive': ('tests/test_first_dive.gd', r'\[reef-trip\] [1-9]\d* checks, 0 failures'),
    'minimal-main': ('tests/test_minimal_main.gd', r'\[minimal-main\] [1-9]\d* checks, 0 failures'),
    'visual-minimal-main': ('tests/test_minimal_main.gd', r'\[minimal-main\] [1-9]\d* checks, 0 failures'),
    'visual-surface-camera-compare': ('tests/probe_surface_camera.gd', r'\[surface-camera\] done'),
    'minimal-main-launch': (None, r'Godot Engine v'),
    'minimal-skiff': ('tests/test_minimal_skiff.gd', r'\[minimal-skiff\] [1-9]\d* checks, 0 failures'),
    'visual-minimal-skiff': ('tests/test_minimal_skiff.gd', r'\[minimal-skiff\] [1-9]\d* checks, 0 failures'),
    'visual-minimal-surface-reuse': ('tests/test_surface_visual_reuse.gd', r'\[surface-visual-reuse\] [1-9]\d* checks, 0 failures'),
    'visual-legacy-surface-reference': ('tests/test_surface_visual_reuse.gd', r'\[surface-visual-reuse\] [1-9]\d* checks, 0 failures'),
    'legacy-main-restore': ('tests/test_legacy_main_restore.gd', r'\[legacy-main-restore\] [1-9]\d* checks, 0 failures'),
    'coffehouse-import': ('tools/verify_coffehouse_import.gd', r'\[coffehouse-import\] errors=0'),
    'coffehouse-scene': ('tools/verify_coffehouse_scene.gd', r'\[verify-cfh\] checks=[1-9]\d* errors=0'),
    'coffehouse-blocking': ('tools/verify_coffehouse_blocking.gd', r'\[verify-cfh-blocking\] checks=[1-9]\d* errors=0'),
    'coffehouse-main': ('tools/verify_coffehouse_main.gd', r'\[verify-cfh-main\] checks=[1-9]\d* errors=0'),
    'coffehouse-gameplay': ('tests/test_coffehouse_gameplay.gd', r'\[coffehouse-gameplay\] [1-9]\d* checks, 0 failures'),
    'visual-coffehouse': ('tools/capture_coffehouse.gd', r'\[capture-cfh\] checks=[1-9]\d* errors=0'),
})


def write_project_config(path, text):
    """Windows 隔离副本中 project.godot 偶发不能原地覆盖，使用临时文件原子替换。"""
    temp = path.with_name(path.name + '.tmp')
    temp.write_text(text, encoding='utf-8')
    os.replace(temp, path)


def inspect_log(name, code, text, marker):
    expected = []
    errors = []
    for line in text.splitlines():
        if re.search(r'SCRIPT ERROR|SHADER ERROR|ERROR:|\bFAIL\b', line):
            errors.append(line)
    completion = re.search(r'\[minimum-loop\]\s+(\d+)\s+checks,\s+(\d+)\s+failures', text)
    removed_nodes = [line.split('] ', 1)[1] for line in text.splitlines()
                     if line.startswith('[visual-baseline-removed] ')]
    failure_labels = [line.split('FAIL ', 1)[1] for line in errors if 'FAIL ' in line]
    ok = code == 0 and not errors and len(expected) <= 1 and re.search(marker, text) is not None
    result = {'exit_code': code, 'passed': ok, 'expected_errors': expected,
              'unexpected_errors': errors, 'completion_marker': bool(re.search(marker, text))}
    if completion:
        result['checks'] = int(completion.group(1))
        result['failures'] = int(completion.group(2))
    result['failure_labels'] = failure_labels
    result['removed_nodes'] = removed_nodes
    return result


def derive_check_config(full_config, name):
    """每项检查从完整配置独立派生，避免工坊配置污染后续游戏检查。"""
    config_source = full_config
    # Whitebox checks explicitly select the whitebox in their isolated copy.
    # F5/default launch checks still inherit the real project configuration.
    if name in MINIMAL_MAIN_CHECKS:
        config_source = re.sub(r'^run/main_scene=.*$', 'run/main_scene="res://scenes/main_minimal.tscn"', full_config, flags=re.M)
        config_source = re.sub(r'\[autoload\].*?(?=\n\[|\Z)', '', config_source, flags=re.S)
    elif name != LEGACY_MAIN_CHECK and 'run/main_scene="res://scenes/main_minimal.tscn"' in full_config:
        profile = (GODOT_ROOT / 'profiles/legacy_main.cfg').read_text(encoding='utf-8')
        legacy_entry = re.search(r'^run/main_scene=.*$', profile, flags=re.M).group()
        autoloads = re.search(r'^\[autoload\].*\Z', profile, flags=re.M | re.S).group()
        config_source = re.sub(r'^run/main_scene=.*$', legacy_entry, full_config, flags=re.M)
        config_source += '\n' + autoloads
    if name in ['plant-authoring', 'plant-performance', 'plant-canopy', 'plant-canopy-preview', 'plant-integration', 'workshop-adjustment', 'workshop-random', 'workshop-damage']:
        config_source = re.sub(r'\[autoload\].*?(?=\n\[|\Z)', '', config_source, flags=re.S)
        config_source = re.sub(r'^theme/custom_font=.*\n?', '', config_source, flags=re.M)
    config = re.sub(r'\[autoload\].*?(?=\n\[|\Z)', '', config_source, flags=re.S) if name in ['workshop-union','workshop-shell','workshop-samples','workshop-rules','workshop-deep','visual-workshop','modules','framework-modules','building','kit-safety','npc-shop','npc-people','npc-profile-ui','npc-shop-site','npc-rules','shop-rules','npc-performance','npc-world','visual-npc-world','npc-appearance','visual-npc-appearance','residence','visual-residence','flower-crops','npc-careers'] else config_source
    if name in ['workshop-union', 'workshop-rules', 'workshop-shell', 'workshop-architecture', 'workshop-deep']:
        config = re.sub(r'^theme/custom_font=.*\n?', '', config, flags=re.M)
    if name in ['editor-workshop', 'editor-workshop-upgrade', 'editor-workshop-switch', 'editor-plant', 'editor-scene-assembly']:
        config = re.sub(r'\[autoload\].*?(?=\n\[|\Z)', '', config, flags=re.S)
        config = re.sub(r'^run/main_scene=.*$', 'run/main_scene=""', config, flags=re.M)
        editor_plugins = 'PackedStringArray("res://addons/building_workshop/plugin.cfg", "res://addons/plant_editor/plugin.cfg")' if name in ['editor-plant', 'editor-workshop-switch', 'editor-scene-assembly'] else 'PackedStringArray("res://addons/building_workshop/plugin.cfg")'
        if name == 'editor-scene-assembly':
            editor_plugins = editor_plugins[:-1] + ', "res://addons/scene_assembly/plugin.cfg")'
        config = re.sub(r'(\[editor_plugins\]\s*)enabled=.*', lambda m: m.group(1) + 'enabled=' + editor_plugins, config)
    if name in ATTACHMENT_CHECKS:
        config = re.sub(r'\[autoload\].*?(?=\n\[|\Z)', '', config, flags=re.S)
        config = re.sub(r'^run/main_scene=.*$', 'run/main_scene=""', config, flags=re.M)
        config = re.sub(r'^theme/custom_font=.*\n?', '', config, flags=re.M)
        plugins = ('PackedStringArray("res://addons/building_workshop/plugin.cfg", '
                   '"res://addons/plant_editor/plugin.cfg", "res://addons/scene_assembly/plugin.cfg")') if name in ['editor-building-attachments', 'editor-workshop-attachments', 'editor-workshop-surface'] else 'PackedStringArray()'
        config = re.sub(r'(\[editor_plugins\]\s*)enabled=.*', lambda m: m.group(1) + 'enabled=' + plugins, config)
    return config


ATTACHMENT_CHECKS = {'verify-attachment-library', 'building-attachments', 'build-attachment-library', 'visual-building-attachments', 'editor-building-attachments', 'workshop-attachments', 'editor-workshop-attachments', 'surface-paint', 'workshop-camera', 'editor-workshop-surface'}


def attachment_source_hashes(base):
    paths = [base / 'project.godot']
    for rel in ['src/building_attachments', 'data/building_attachments', 'src/workshop',
                'src/plant_authoring', 'addons/building_attachments', 'addons/scene_assembly',
                'addons/building_workshop', 'addons/plant_editor', 'assets/materials/solar_cabin',
                'assets/textures/shared', 'assets/textures/vegetation', 'assets/materials/vegetation', 'shaders', 'scenes/workshop_buildings/shell_rect_1794338160_71001671/revision_0001',
                'scenes/components/facilities/building_attachments/v002']:
        paths.extend(path for path in (base / rel).rglob('*') if path.is_file() and path.suffix != '.uid')
    paths.extend(base / rel for rel in ['tools/build_attachment_library.gd', 'tests/test_building_attachments.gd',
                 'tests/test_building_attachments_visual.gd', 'tests/test_building_attachments_editor.gd',
                 'tests/test_scene_assembly_editor.gd', 'tests/test_building_attachments_library.gd',
                 'tests/test_workshop_attachments.gd', 'tests/test_surface_paint.gd', 'tests/test_workshop_camera.gd'])
    return {str(path.relative_to(base)): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in sorted(set(paths)) if path.is_file()}


def run_minimum_loop_baseline(exe, project, full_config, run_dir, user_name, args):
    cases = [
        ('minimum-loop', 'tests/test_minimum_loop.gd'),
        ('minimum-loop-visual-baseline', 'tests/test_minimum_loop_without_seabed_fauna.gd'),
    ]
    results = {}
    for name, script in cases:
        config = re.sub(r'^config/custom_user_dir_name=.*$',
                        'config/custom_user_dir_name="' + user_name + '/' + name + '"',
                        derive_check_config(full_config, name), flags=re.M)
        write_project_config(project / 'project.godot', config)
        cmd = [exe, '--path', str(project), '--headless', '--script', 'res://' + script,
               '--', '--skip-title']
        log = run_dir / (name + '.log')
        with log.open('w') as output:
            try:
                code = subprocess.run(cmd, stdout=output, stderr=subprocess.STDOUT,
                                      timeout=args.timeout).returncode
            except subprocess.TimeoutExpired:
                code = 124
        text = log.read_text(errors='replace')
        result = inspect_log(name, code, text, TESTS[name][1])
        result['log'] = str(log)
        result['command'] = cmd
        results[name] = result
        print(name, 'PASS' if result['passed'] else 'FAIL', 'exit=' + str(code), flush=True)
        if not result['passed']:
            print('\n'.join(text.splitlines()[-18:]), flush=True)
    current = results['minimum-loop']
    baseline = results['minimum-loop-visual-baseline']
    farm_plot = GODOT_ROOT / 'src/farming/farm_plot.gd'
    report = {
        'passed': (current['unexpected_errors'] == baseline['unexpected_errors']
                   and current.get('checks') == baseline.get('checks') == 141
                   and current.get('failures') == baseline.get('failures') == 10
                   and current.get('failure_labels') == baseline.get('failure_labels')
                   and baseline.get('removed_nodes') == [
                       'World/SunkenSeabed',
                       'World/Environment/Animals/SolarCabinFishSchools',
                       'World/Zones/Zone1HomeHarbor/Models/太阳能木屋/SolarCabinGulls',
                       'World/SeaStructures/rooftop_ranch/RooftopRanchGulls',
                   ]),
        'current_result_passed': current['passed'],
        'baseline_result_passed': baseline['passed'],
        'labels_equal': current.get('failure_labels') == baseline.get('failure_labels'),
        'checks_equal': current.get('checks') == baseline.get('checks'),
        'failures_current': current.get('failures'),
        'failures_baseline': baseline.get('failures'),
        'reportpath': str(run_dir / 'report.json'),
        'removednodes': baseline.get('removed_nodes', []),
        'farm_plot_current_sha256': hashlib.sha256(farm_plot.read_bytes()).hexdigest(),
        'head_diff_evidence': subprocess.check_output(
            ['git', 'diff', '--no-ext-diff', '--unified=20', 'HEAD', '--',
             'godot/src/farming/farm_plot.gd'], cwd=ROOT, text=True),
    }
    (run_dir / 'minimum_loop_baseline.json').write_text(
        json.dumps(report, ensure_ascii=False, indent=2))
    return results, report


def mount_readonly(target, source):
    """把只读输入挂进隔离工程，尽量不复制。

    Windows 上 `Path.symlink_to` 在没权限时**不抛异常**，而是留下一个空目录 /
    空文件。测试于是读不到 `res://assets/...`，全线报错却看着像代码回归
    （2026-10-24 踩到：ocean 测试挂在 `Cannot call method
    'get_shader_parameter' on a null value`，其实是 water.tres 根本没加载）。
    所以目录优先用目录联接（junction，不需要管理员权限），挂上后必须验一下
    里面有东西，否则退回老实复制。
    """
    if not source.is_dir():
        shutil.copy2(source, target)
        return
    if os.name == 'nt':
        done = subprocess.run(['cmd', '/c', 'mklink', '/J', str(target), str(source)],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if done.returncode == 0 and any(target.iterdir()):
            return
        shutil.rmtree(target, ignore_errors=True)
    else:
        target.symlink_to(source, target_is_directory=True)
        if target.is_dir() and any(target.iterdir()):
            return
        target.unlink(missing_ok=True)
    shutil.copytree(source, target)


def isolated_editor_workshop_project(run_dir, include_plants=False, include_assembly=False, include_attachments=False):
    """Minimal real editor project: no game scripts, Autoload, mutable asset junctions or Main."""
    # 当前工坊主屏静态依赖外挂，再依赖装配和植物；所有最小工程均须闭合此链。
    include_attachments = True
    include_plants = include_plants or include_attachments
    project = run_dir / 'project'
    project.mkdir()
    for rel in ['addons/building_workshop', 'data/workshop']:
        shutil.copytree(GODOT_ROOT / rel, project / rel)
    (project / 'src/workshop').mkdir(parents=True)
    for name in ['recipe', 'catalog', 'generator', 'mesh_builder', 'session', 'store', 'random_recipe', 'generation_adjustment',
                 'shell_geometry', 'shell_generator', 'shell_damage_geometry', 'shell_union_geometry', 'structural_damage',
                 'architecture_config', 'roof_edge_geometry', 'shell_window_geometry']:
        shutil.copy2(GODOT_ROOT / 'src/workshop' / (name + '.gd'), project / 'src/workshop' / (name + '.gd'))
    if include_plants:
        shutil.copytree(GODOT_ROOT / 'addons/plant_editor', project / 'addons/plant_editor')
        shutil.copytree(GODOT_ROOT / 'src/plant_authoring', project / 'src/plant_authoring')
        shutil.copytree(GODOT_ROOT / 'data/vegetation', project / 'data/vegetation')
        (project / 'src/ambient/vegetation').mkdir(parents=True)
        shutil.copy2(GODOT_ROOT / 'src/ambient/vegetation/library.gd', project / 'src/ambient/vegetation/library.gd')
        (project / 'assets/models/vegetation').mkdir(parents=True)
        for name in ['grass_soft.glb', 'mound_soft.glb']:
            shutil.copy2(GODOT_ROOT / 'assets/models/vegetation' / name, project / 'assets/models/vegetation' / name)
        for rel in ['assets/materials/vegetation', 'assets/textures/vegetation', 'shaders/vegetation']:
            shutil.copytree(GODOT_ROOT / rel, project / rel)
    (project / 'tests').mkdir()
    if include_assembly or include_attachments:
        shutil.copytree(GODOT_ROOT / 'addons/scene_assembly', project / 'addons/scene_assembly')
    if include_assembly:
        shutil.copy2(GODOT_ROOT / 'tests/test_scene_assembly_editor.gd', project / 'tests/test_scene_assembly_editor.gd')
    for name in (['test_workshop_adjustment.gd', 'test_workshop_random.gd', 'test_workshop_damage.gd', 'test_plant_authoring.gd', 'test_plant_performance.gd', 'test_plant_canopy.gd', 'test_plant_integration.gd', 'test_host_scene_guard.gd'] if include_plants else ['test_workshop_adjustment.gd', 'test_workshop_random.gd', 'test_workshop_damage.gd']):
        if (GODOT_ROOT / 'tests' / name).exists():
            shutil.copy2(GODOT_ROOT / 'tests' / name, project / 'tests' / name)
    if include_attachments or include_assembly:
        for rel in ['src/building_attachments', 'data/building_attachments']:
            shutil.copytree(GODOT_ROOT / rel, project / rel)
    if include_attachments:
        (project / 'tools').mkdir()
        shutil.copy2(GODOT_ROOT / 'tools/build_attachment_library.gd', project / 'tools/build_attachment_library.gd')
        for name in ['test_building_attachments.gd', 'test_building_attachments_visual.gd', 'test_building_attachments_editor.gd', 'test_building_attachments_library.gd', 'test_workshop_attachments.gd', 'test_surface_paint.gd', 'test_workshop_camera.gd']:
            source = GODOT_ROOT / 'tests' / name
            if source.is_file():
                shutil.copy2(source, project / 'tests' / name)
        if (GODOT_ROOT / 'addons/building_attachments').is_dir():
            shutil.copytree(GODOT_ROOT / 'addons/building_attachments', project / 'addons/building_attachments')
    (project / 'scenes/components').mkdir(parents=True)
    if include_attachments and (project / 'tests/test_building_attachments_library.gd').is_file():
        rel = 'scenes/components/facilities/building_attachments/v002'
        shutil.copytree(GODOT_ROOT / rel, project / rel)
    (project / 'outputs').mkdir()
    if include_attachments:
        fixture = 'scenes/workshop_buildings/shell_rect_1794338160_71001671/revision_0001/building.tscn'
        (project / 'outputs/attachment_fixtures').mkdir()
        shutil.copy2(GODOT_ROOT / fixture, project / 'outputs/attachment_fixtures/house.tscn')
    texture_dir = project / 'assets/textures/shared'
    texture_dir.mkdir(parents=True)
    for filename in ['sea_cabin_timber_8x8_512.png']:
        shutil.copy2(GODOT_ROOT / 'assets/textures/shared' / filename, texture_dir / filename)
        import_config = GODOT_ROOT / 'assets/textures/shared' / (filename + '.import')
        shutil.copy2(import_config, texture_dir / import_config.name)
        imported_match = re.search(r'^path="res://([^\"]+)"', import_config.read_text(), re.M)
        if imported_match:
            imported_rel = imported_match.group(1)
            imported_dest = project / imported_rel
            imported_dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(GODOT_ROOT / imported_rel, imported_dest)
    # 工坊引用正式场景的四材质与shader；隔离副本复制依赖，不用生产目录写入链接。
    shutil.copytree(GODOT_ROOT / 'assets/materials/solar_cabin', project / 'assets/materials/solar_cabin')
    if not (project / 'shaders').is_dir():
        (project / 'shaders').mkdir()
    for filename in ['sunny_palette.gdshader', 'sunny_palette_gloss.gdshader']:
        shutil.copy2(GODOT_ROOT / 'shaders' / filename, project / 'shaders' / filename)
    shutil.copy2(GODOT_ROOT / 'icon.svg', project / 'icon.svg')
    # project.godot 由 Godot 以 UTF-8 写出（含中文名/间隔号）；默认 locale 读取在中文 Windows 上会抛 UnicodeDecodeError。
    text = (GODOT_ROOT / 'project.godot').read_text(encoding='utf-8')
    text = re.sub(r'\[autoload\].*?(?=\n\[|\Z)', '', text, flags=re.S)
    text = re.sub(r'^run/main_scene=.*$', 'run/main_scene=""', text, flags=re.M)
    text = re.sub(r'^theme/custom_font=.*\n?', '', text, flags=re.M)
    text = re.sub(r'(\[editor_plugins\]\s*)enabled=.*', r'\1enabled=PackedStringArray("res://addons/building_workshop/plugin.cfg")', text)
    user_name = 'sea-verification/' + run_dir.name
    text = re.sub(r'^config/(?:use_custom_user_dir|custom_user_dir_name)=.*\n?', '', text, flags=re.M)
    text = text.replace('[application]', '[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="' + user_name + '"')
    write_project_config(project / 'project.godot', text)
    return project, user_name


def isolated_project(run_dir, import_assets=False):
    project = run_dir / 'project'
    project.mkdir()
    for name in ['src', 'scripts', 'scenes', 'tests', 'tools', 'shaders', 'data', 'addons']:
        source = GODOT_ROOT / name
        if source.exists():
            shutil.copytree(source, project / name, ignore=shutil.ignore_patterns('__pycache__'))
    # Assets and imported binary cache are read-only inputs to test scripts.
    if import_assets:
        # Godot's editor writes .import sidecars and imported cache. Never point
        # a writing import run at the live checkout via symlink or junction.
        shutil.copytree(GODOT_ROOT / 'assets', project / 'assets')
    else:
        mount_readonly(project / 'assets', GODOT_ROOT / 'assets')
    mount_readonly(project / 'terrain', GODOT_ROOT / 'terrain')
    mount_readonly(project / 'icon.svg', GODOT_ROOT / 'icon.svg')
    cache = project / '.godot'
    cache.mkdir()
    (cache / '.gdignore').touch()
    if (GODOT_ROOT / '.godot/imported').exists():
        if import_assets:
            shutil.copytree(GODOT_ROOT / '.godot/imported', cache / 'imported')
        else:
            mount_readonly(cache / 'imported', GODOT_ROOT / '.godot/imported')
    classes = GODOT_ROOT / '.godot/global_script_class_cache.cfg'
    if classes.exists():
        shutil.copy2(classes, cache / classes.name)
    uid_cache = GODOT_ROOT / '.godot/uid_cache.bin'
    if uid_cache.exists():
        shutil.copy2(uid_cache, cache / uid_cache.name)
    extension_list = GODOT_ROOT / '.godot/extension_list.cfg'
    if extension_list.exists():
        shutil.copy2(extension_list, cache / extension_list.name)
    text = (GODOT_ROOT / 'project.godot').read_text()
    # Applied BEFORE Godot starts and before any Autoload is constructed.
    user_name = 'sea-verification/' + run_dir.name
    text = re.sub(r'^config/name=.*$', 'config/name="' + user_name + '"', text, flags=re.M)
    text = re.sub(r'^config/(?:use_custom_user_dir|custom_user_dir_name)=.*\n?', '', text, flags=re.M)
    text = text.replace('[application]', '[application]\nconfig/use_custom_user_dir=true\n'
                        + 'config/custom_user_dir_name="' + user_name + '"')
    write_project_config(project / 'project.godot', text)
    (project / 'outputs').mkdir()
    camera_baseline = GODOT_ROOT / 'outputs/uw-standard-web-cameras.json'
    if camera_baseline.is_file():
        shutil.copy2(camera_baseline, project / 'outputs' / camera_baseline.name)
    return project, user_name


def user_data_root(user_name):
    """`custom_user_dir_name` 落在哪个真实目录下（Godot 的系统数据目录）。

    Godot 把 `custom_user_dir_name` 拼在**系统数据目录**后面，而不是工程目录：
    Windows 是 `%APPDATA%`，macOS 是 `~/Library/Application Support`，
    Linux 是 `~/.local/share`。这里只是把它算出来，用于**跑完清理**。
    """
    if os.name == 'nt':
        base = Path(os.environ.get('APPDATA') or (Path.home() / 'AppData/Roaming'))
    elif sys.platform == 'darwin':
        base = Path.home() / 'Library/Application Support'
    else:
        base = Path(os.environ.get('XDG_DATA_HOME') or (Path.home() / '.local/share'))
    return base / user_name


def release_user_data(user_name, run_dir):
    # Verification evidence is retained. Never recursively delete an AppData
    # tree; temporary user slots may be reviewed/removed explicitly by the user.
    (run_dir / 'user-data-retained.txt').write_text(user_name, encoding='utf-8')
    return
    """把这一轮 Godot 的用户目录收掉，只留日志。

    2026-11-07：C 盘被写满的根因就在这里。每跑一次验证，Godot 都会在
    `%APPDATA%/sea-verification/<run>` 下重铺一遍 shader_cache（十几到二十几
    MB），而脚本跑完什么都不删 —— 从 10 月 26 日累积到 **1921 个目录 / 20.5 GB**，
    最后 C 盘 0 字节可用，连 Bash 工具都写不出临时文件。

    shader_cache 是纯缓存，删掉只会让下一轮重新编译；`logs/` 里的
    godot.log 才是有用的证据，先复制到 run_dir 再删。
    """
    root = user_data_root(user_name)
    if not root.exists():
        return None
    if os.environ.get('SEA_KEEP_USER_DATA'):
        # 排查渲染/存档问题时需要保留原始 user:// 目录，显式要才留。
        return root
    logs = root / 'logs'
    if logs.is_dir():
        saved = run_dir / 'godot-user-logs'
        saved.mkdir(parents=True, exist_ok=True)
        for item in logs.glob('*.log'):
            try:
                shutil.copy2(item, saved / item.name)
            except OSError:
                pass
    shutil.rmtree(root, ignore_errors=True)
    return root


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('checks', nargs='*', default=['core'])
    parser.add_argument('--label', default='verification')
    parser.add_argument('--timeout', type=int, default=180)
    parser.add_argument('--visual', action='store_true')
    parser.add_argument('--compile-only', action='store_true', help='仅在隔离工程用 --check-only 编译脚本，不执行断言')
    parser.add_argument('--engine-verbose', action='store_true', help='Include Godot resource lifetime diagnostics in captured logs')
    parser.add_argument('--lighting-profile', type=Path, help='Stage only lighting cfg fixtures for visual atmosphere captures')
    parser.add_argument('--import-assets', action='store_true', help='Import new art in the isolated project before checks')
    parser.add_argument('--source-overlay', type=Path, help='Read-only pre-change src snapshot applied only to the isolated project for paired performance comparisons')
    parser.add_argument('--full-world', action='store_true', help='Explicit legacy/development scope; default is the minimum playable loop')
    args = parser.parse_args()
    checks = CORE if args.checks == ['core'] else args.checks
    title_cases = ['visual-title-screen-day', 'visual-title-screen-night', 'visual-title-screen-dawn']
    if any(name in checks for name in title_cases) and 'title-clock-seed' not in checks:
        checks = list(checks)
        checks.insert(next(i for i, name in enumerate(checks) if name in title_cases), 'title-clock-seed')
    if 'framework-integration' in checks and 'save-seed' not in checks:
        checks = list(checks)
        checks.insert(checks.index('framework-integration'), 'save-seed')
    if 'save-protection' in checks and 'save-corrupt-seed' not in checks:
        checks = list(checks)
        checks.insert(checks.index('save-protection'), 'save-corrupt-seed')
    if 'building-restart' in checks and 'building-seed' not in checks:
        checks = list(checks)
        checks.insert(checks.index('building-restart'), 'building-seed')
    if 'building-open-restart' in checks and 'building-open-seed' not in checks:
        checks = list(checks)
        checks.insert(checks.index('building-open-restart'), 'building-open-seed')
    if 'ninth-picture-restart' in checks and 'ninth-picture-seed' not in checks:
        checks.insert(checks.index('ninth-picture-restart'), 'ninth-picture-seed')
    if 'npc-save-restart' in checks and 'npc-save-seed' not in checks:
        checks = list(checks)
        checks.insert(checks.index('npc-save-restart'), 'npc-save-seed')
    if 'room-decoration-restart' in checks:
        checks = list(checks)
        if 'room-decoration' not in checks:
            checks.insert(checks.index('room-decoration-restart'), 'room-decoration')
        elif checks.index('room-decoration') > checks.index('room-decoration-restart'):
            checks.remove('room-decoration')
            checks.insert(checks.index('room-decoration-restart'), 'room-decoration')
    if 'home-upgrade-restart' in checks:
        checks = [name for name in checks if name != 'home-upgrade-seed']
        checks.insert(checks.index('home-upgrade-restart'), 'home-upgrade-seed')
    unknown = set(checks) - set(TESTS)
    if unknown:
        parser.error('unknown checks: ' + ', '.join(sorted(unknown)))
    switch_check = 'editor-workshop-switch' in checks
    if switch_check and (checks != ['editor-workshop-switch'] or args.source_overlay):
        parser.error('editor-workshop-switch 必须独立运行，且不允许 source-overlay')
    canopy_check = any(name in checks for name in ['plant-canopy', 'plant-canopy-preview'])
    if canopy_check:
        if len(checks) != 1:
            parser.error('plant-canopy/preview 必须单独运行，以保证复制隔离依赖及独立采样')
        for atlas_name in ['workshop_leaf_atlas_512.png', 'workshop_leaf_clusters_512.png']:
            atlas = GODOT_ROOT / 'assets/textures/vegetation' / atlas_name
            if not atlas.is_file():
                parser.error('plant-canopy 依赖未就绪：等待主线程生成 ' + str(atlas))
    exe = os.environ.get('GODOT') or shutil.which('godot') or str(Path.home() / 'Applications/Godot.app/Contents/MacOS/Godot')
    if not Path(exe).is_file():
        parser.error('Godot executable unavailable; set GODOT')
    work = Path(os.environ.get('SEA_WORK_ROOT', str(ROOT.parent / 'sea-work'))).resolve()
    if work == ROOT or ROOT in work.parents:
        parser.error('SEA_WORK_ROOT must be outside the repository')
    label = re.sub(r'[^A-Za-z0-9_-]', '_', args.label)
    run_dir = work / 'verification' / (dt.datetime.now().strftime('%Y%m%d-%H%M%S') + '-' + label + '-' + uuid.uuid4().hex[:6])
    run_dir.mkdir(parents=True)
    minimal_checks = {'editor-workshop', 'editor-workshop-upgrade', 'editor-workshop-switch', 'workshop-adjustment', 'workshop-random', 'workshop-damage', 'host-scene-guard', 'plant-authoring', 'plant-performance', 'plant-canopy', 'plant-canopy-preview', 'plant-integration', 'editor-plant', 'editor-scene-assembly'}
    attachment_regression_checks = ATTACHMENT_CHECKS | {'editor-scene-assembly', 'editor-workshop-upgrade'}
    attachment_checks = bool(set(checks) & attachment_regression_checks)
    if attachment_checks and not set(checks).issubset(attachment_regression_checks):
        parser.error('附件专项须独立批次运行，避免改变既有检查配置')
    source_before = attachment_source_hashes(GODOT_ROOT) if attachment_checks else {}
    minimal_checks |= ATTACHMENT_CHECKS
    attachment_editor = 'editor-building-attachments' in checks
    project, user_name = isolated_editor_workshop_project(
        run_dir,
        include_plants=attachment_editor or any(n in checks for n in ['host-scene-guard', 'plant-authoring', 'plant-performance', 'plant-canopy', 'plant-canopy-preview', 'plant-integration', 'editor-plant', 'editor-workshop-switch', 'editor-scene-assembly']),
        include_assembly=attachment_editor or 'editor-scene-assembly' in checks or 'editor-workshop-attachments' in checks,
        include_attachments=attachment_checks) if set(checks).issubset(minimal_checks) else isolated_project(run_dir, import_assets=args.import_assets)
    if attachment_checks:
        write_project_config(project / 'project.godot', derive_check_config(
            (project / 'project.godot').read_text(encoding='utf-8'), 'building-attachments'))
    if canopy_check:
        preparation_dir = project / 'outputs/plant_canopy_sources'
        preparation_dir.mkdir(parents=True, exist_ok=True)
        for name in ['preparation.json', 'clusters_preparation.json']:
            source = ROOT / 'art_source/plant_editor_leaf_atlas/v001' / name
            if not source.is_file():
                parser.error('plant-canopy 制作来源依赖缺失：' + str(source))
            shutil.copy2(source, preparation_dir / name)
    if 'host-scene-guard' in checks:
        (project / 'outputs/host_scene_guard').mkdir(parents=True, exist_ok=True)
        (project / 'outputs/formal_host').mkdir(parents=True, exist_ok=True)
        shutil.copy2(GODOT_ROOT / 'scenes/workshop_buildings/shell_rect_1794338160_71001671/revision_0001/building.tscn', project / 'outputs/formal_host/building.tscn')
    if any(n in checks for n in ['avatar-proportions','visual-avatar-proportions']):
        reference = ROOT / 'art_source/characters/avatar/v006'
        shutil.copy2(reference / 'shoulder_reference.png', project / 'outputs/avatar-reference.png')
        shutil.copy2(reference / 'shoulder_contract.json', project / 'outputs/avatar-reference-contract.json')
    if args.source_overlay:
        overlay = args.source_overlay.resolve()
        if overlay == ROOT or ROOT in overlay.parents or not (overlay / 'godot/src').is_dir():
            parser.error('--source-overlay must be an external snapshot containing godot/src')
        shutil.copytree(overlay / 'godot/src', project / 'src', dirs_exist_ok=True)
    full_config = (project / 'project.godot').read_text()
    if LEGACY_MAIN_CHECK in checks and checks != [LEGACY_MAIN_CHECK]:
        parser.error('legacy-main-restore must run alone (project override)')
    if checks == [LEGACY_MAIN_CHECK]:
        shutil.copy2(GODOT_ROOT / 'profiles/legacy_main.cfg', project / 'override.cfg')
    report = {'label': label, 'run_dir': str(run_dir), 'user_data_name': user_name,
              'head': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
              'working_tree': subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT, text=True),
              'renderer': 'per check; visual-* always use real renderer', 'results': {},
              'source_overlay': str(args.source_overlay.resolve()) if args.source_overlay else None}
    if attachment_checks:
        report['source_hashes_before'] = source_before
        report['runner_sha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
        report['isolated_source_hashes'] = attachment_source_hashes(project)
        report['source_copy_mismatches'] = [rel for rel, digest in report['isolated_source_hashes'].items()
                                            if rel != 'project.godot' and source_before.get(rel) != digest]
        report['isolated_copy_types'] = sorted({str(path.relative_to(project).parts[0]) for path in project.iterdir()})
        report['library_dir'] = str(user_data_root(user_name + '/build-attachment-library') / 'building_attachments/library/v002')
        report['library_output_uri'] = 'user://building_attachments/library/v002'
        library_rel = 'scenes/components/facilities/building_attachments/v002'
        report['production_library_hashes_before'] = {str(p.relative_to(GODOT_ROOT / library_rel)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted((GODOT_ROOT / library_rel).rglob('*')) if p.is_file()}
        report['isolated_library_hashes_before'] = {str(p.relative_to(project / library_rel)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted((project / library_rel).rglob('*')) if p.is_file()}
        report['library_copy_identical'] = report['production_library_hashes_before'] == report['isolated_library_hashes_before']
    print('Evidence:', run_dir, flush=True)
    if attachment_editor and '--building-attachments-verify' not in (project / 'addons/scene_assembly/plugin.gd').read_text(encoding='utf-8'):
        report['results']['editor-building-attachments'] = {
            'passed': False, 'executed': False, 'exit_code': None,
            'reason': 'UI插件尚未接入--building-attachments-verify；未启动引擎，不伪报Editor通过',
            'unexpected_errors': [], 'completion_marker': False}
        (run_dir / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
        print('editor-building-attachments NOT RUN: 缺少插件验证flag入口', flush=True)
        release_user_data(user_name, run_dir)
        return 1
    if checks == ['minimum-loop', 'minimum-loop-visual-baseline']:
        results, baseline_report = run_minimum_loop_baseline(
            exe, project, full_config, run_dir, user_name, args)
        report['results'].update(results)
        report['minimum_loop_baseline'] = baseline_report
        (run_dir / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
        evidence_path = ROOT.parent / 'sea-work' / 'sunken_city' / 'v005' / 'import' / 'minimum_loop_baseline.json'
        evidence_path.parent.mkdir(parents=True, exist_ok=True)
        evidence_path.write_text(json.dumps(baseline_report, ensure_ascii=False, indent=2))
        release_user_data(user_name, run_dir)
        return 0 if all(x['passed'] for x in report['results'].values()) else 1
    if args.import_assets or canopy_check or switch_check:
        import_log = run_dir / 'asset-import.log'
        import_cmd = [exe, '--headless', '--editor', '--path', str(project), '--import']
        with import_log.open('w', encoding='utf-8') as output:
            try:
                import_code = subprocess.run(import_cmd, stdout=output, stderr=subprocess.STDOUT, timeout=args.timeout).returncode
            except subprocess.TimeoutExpired:
                import_code = 124
        import_text = import_log.read_text(encoding='utf-8', errors='replace')
        import_errors = [line for line in import_text.splitlines() if re.search(r'SCRIPT ERROR|SHADER ERROR|ERROR:', line)]
        report['asset_import'] = {'exit_code': import_code, 'log': str(import_log), 'unexpected_errors': import_errors}
        print('asset-import', 'PASS' if import_code == 0 and not import_errors else 'FAIL', 'exit=' + str(import_code), flush=True)
        if import_code != 0 or import_errors:
            (run_dir / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
            print('\n'.join(import_text.splitlines()[-20:]), flush=True)
            release_user_data(user_name, run_dir)
            return 1
    if attachment_checks:
        report['isolated_post_import_hashes'] = attachment_source_hashes(project)
        report['isolated_import_changes'] = {rel: digest for rel, digest in report['isolated_post_import_hashes'].items()
            if rel != 'project.godot' and report['isolated_source_hashes'].get(rel) != digest}
        if any(not rel.endswith('.import') for rel in report['isolated_import_changes']):
            report['import_source_error'] = '隔离导入改变了非import源文件，停止执行'
            (run_dir / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
            return 1
    for name in checks:
        config = derive_check_config(full_config, name)
        is_editor_workshop = name in ['editor-workshop', 'editor-workshop-upgrade', 'editor-workshop-switch', 'editor-plant', 'editor-scene-assembly', 'editor-building-attachments', 'editor-workshop-attachments', 'editor-workshop-surface']
        if is_editor_workshop and attachment_checks:
            # 保留同一最小工程，但将前项候选库归档，保留旧装配初始空库门禁。
            for rel in ['scenes/workshop_buildings', 'scenes/workshop_plants', 'scenes/workshop_attachments']:
                candidate_dir = project / rel
                if candidate_dir.is_dir():
                    shutil.move(str(candidate_dir), str(run_dir / (name + '-prior-' + candidate_dir.name)))
        if is_editor_workshop:
            # 编辑器主屏/打开场景不属于user://；串行专项不能继承上一项的UI状态。
            editor_state = project / '.godot/editor'
            if editor_state.is_dir():
                shutil.move(str(editor_state), str(run_dir / (name + '-prior-editor-state')))
        # Only intentional cross-process cases share a slot. Every other check starts fresh.
        group = ('ninth-picture-restart' if name in ['ninth-picture-seed','ninth-picture-restart'] else
                 'npc-save-restart' if name in ['npc-save-seed','npc-save-restart'] else
                 'avatar-restart' if name in ['avatar','avatar-restart'] else
                 'building-open-restart' if name in ['building-open-seed','building-open-restart'] else
                 'building-restart' if name in ['building-seed','building-restart'] else
                 'room-decoration' if name in ['room-decoration', 'room-decoration-restart'] else
                 'home-upgrade-restart' if name in ['home-upgrade-seed', 'home-upgrade-restart'] else
                 'title-clock' if name == 'title-clock-seed' or name in title_cases else
                 'restart' if name in ['save-seed', 'framework-integration'] else
                 'protection' if name in ['save-corrupt-seed', 'save-protection'] else name)
        check_user_name = user_name + '/' + group
        config = re.sub(r'^config/custom_user_dir_name=.*$',
                        'config/custom_user_dir_name="' + check_user_name + '"', config, flags=re.M)
        if name == 'editor-workshop-switch':
            switch_token = uuid.uuid4().hex
            config += '\n[verification]\nworkshop_switch_token="' + switch_token + '"\n'
        write_project_config(project / 'project.godot', config)
        script, marker = TESTS[name]
        cmd = [exe, '--path', str(project)]
        if args.engine_verbose:
            cmd.append('--verbose')
        is_visual = args.visual or name.startswith('visual-') or is_editor_workshop or name in ['surface-paint', 'workshop-camera', 'plant-performance', 'plant-canopy', 'plant-canopy-preview']
        if not is_visual:
            cmd.append('--headless')
        else:
            if name not in {'visual-formal-default-launch', 'visual-formal-surface-handoff'}:
                cmd += ['--resolution', '1280x800']
            # 性能专项需要真实wall-clock帧间隔，不能用固定步长模拟帧率。
            if name not in ATTACHMENT_CHECKS and name not in ['plant-performance', 'plant-canopy', 'plant-canopy-preview']:
                cmd += ['--fixed-fps', '24' if name in ('visual-wild', 'visual-cape', 'visual-voyage', 'visual-fleet', 'visual-sea-weather', 'visual-submerged-city', 'visual-offshore', 'visual-tideward', 'visual-sunroom-600m', 'visual-reef-trip', 'visual-tide-interface', 'visual-first-dive', 'visual-dive-entry-video', 'visual-keepsake-story-video', 'visual-tide-post-video', 'visual-story-opening-video', 'visual-story-duals-video', 'visual-surface-fish-video', 'visual-gull-flocks-video', 'visual-surface-ripple-off-video', 'visual-journey-unlock-video', 'visual-ranch-life-video', 'visual-home-projects-video', 'visual-estate', 'visual-courtyard-house', 'visual-harbor-home', 'visual-canopy', 'visual-round-home', 'visual-four-seasons') else '60']
        if args.compile_only and name == 'editor-workshop-surface':
            cmd = [exe, '--headless', '--path', str(project), '--check-only', '--script', 'res://addons/building_workshop/surface_paint_verification.gd']
            marker = r'Godot Engine v'
        elif is_editor_workshop:
            editor_flag = '--workshop-surface-verify' if name == 'editor-workshop-surface' else '--workshop-attachments-verify' if name == 'editor-workshop-attachments' else '--building-attachments-verify' if name == 'editor-building-attachments' else '--scene-assembly-verify' if name == 'editor-scene-assembly' else '--plant-editor-verify' if name == 'editor-plant' else '--workshop-upgrade-verify' if name == 'editor-workshop-upgrade' else '--workshop-editor-verify'
            if name == 'editor-workshop-switch':
                cmd += ['--editor', '--', '--plant-editor-verify', '--workshop-switch-verify']
            else:
                cmd += ['--editor', '--', editor_flag]
        elif name in {'minimal-main-launch', 'visual-formal-default-launch'}:
            cmd += ['--quit-after', '120']
        elif script:
            if args.compile_only:
                cmd.append('--check-only')
                marker = r'Godot Engine v'
            cmd += ['--script', 'res://' + script]
        if 'title-screen' not in name and name not in {'visual-formal-default-launch', 'visual-formal-surface-handoff', 'visual-first-dive', 'visual-story-opening-video'}:
            if '--' not in cmd: cmd.append('--')
            cmd.append('--skip-title')
        if name == 'visual-story-opening-video' and '--' not in cmd:
            cmd.append('--')
        if name in ('ninth-picture', 'ninth-picture-seed', 'ninth-picture-restart'):
            cmd += ['--nosave', '--picture-phase=' + name]
        if name in ('visual-wild', 'visual-cape', 'visual-voyage', 'visual-fleet', 'visual-sea-weather', 'visual-offshore', 'visual-legacy-surface-reference', 'visual-coffehouse', 'visual-fishing-scene', 'visual-fish-codex', 'visual-dive-entry-video', 'visual-keepsake-story-video', 'visual-tide-post-video', 'visual-seabed-polish-video', 'visual-story-opening-video', 'visual-story-duals-video', 'visual-surface-fish-video', 'visual-gull-flocks-video', 'visual-surface-ripple-off-video', 'visual-journey-unlock-video', 'visual-ranch-life-video', 'visual-home-projects-video', 'visual-estate', 'visual-courtyard-house', 'visual-harbor-home', 'visual-canopy', 'visual-round-home', 'visual-four-seasons'):
            if '--' not in cmd: cmd.append('--')
            cmd.append('--nosave')
        if name == 'build-attachment-library':
            if '--' not in cmd: cmd.append('--')
            cmd.append('--attachment-library-out=user://building_attachments/library/v002')
        if name == 'plant-canopy-preview':
            if '--' not in cmd: cmd.append('--')
            cmd.append('--preview-only')
        if name in title_cases:
            if '--' not in cmd: cmd.append('--')
            cmd.append('--title-fixture=' + name.rsplit('-', 1)[-1])
        if name == 'room-decoration-restart':
            cmd.append('--room-decoration-restart')
        if name in ['home-upgrade-seed', 'home-upgrade-restart']:
            cmd.append('--home-upgrade-phase=' + name.rsplit('-', 1)[-1])
        if name == 'home-upgrade-restart':
            cmd.append('--load=user://home-upgrade-restart.json')
        if name == 'building-seed':
            if '--' not in cmd: cmd.append('--')
            cmd.append('--building-seed')
        if name == 'building-open-seed':
            if '--' not in cmd: cmd.append('--')
            cmd.append('--building-open-seed')
        if name in ['workshop-integration','npc-conversation','visual-npc-conversation','npc-integration','npc-relocation','npc-save','npc-save-seed','npc-save-restart','visual-npc-release','visual-npc-people']:
            if '--' not in cmd: cmd.append('--')
            cmd.append('--nosave')
            if name in ['npc-save-seed','npc-save-restart']:
                cmd.append('--npc-save-phase=' + ('seed' if name == 'npc-save-seed' else 'restart'))
        if args.full_world:
            if '--' not in cmd: cmd.append('--')
            cmd.append('--full-world')
        log = run_dir / (name + '.log')
        with log.open('w') as output:
            try:
                check_env = os.environ.copy()
                if name == 'editor-workshop-switch':
                    check_env['SEA_WORKSHOP_SWITCH_TOKEN'] = switch_token
                    check_env['SEA_WORKSHOP_SWITCH_PROJECT'] = str(project.resolve())
                    check_env['SEA_WORKSHOP_SWITCH_USER'] = str(user_data_root(check_user_name).resolve())
                if args.lighting_profile:
                    check_env['SEA_CAPTURE_LIGHTING_PROFILE'] = str(args.lighting_profile.resolve())
                if name in ('botanical-library-extract', 'coffehouse-import'):
                    # 隔离工程的只读源计划/账本由主工程提供。
                    check_env['SEA_SOURCE_ROOT'] = str(ROOT)
                    check_env['SEA_WORK_ROOT'] = str(work)
                code = subprocess.run(cmd, stdout=output, stderr=subprocess.STDOUT, timeout=args.timeout, env=check_env).returncode
            except subprocess.TimeoutExpired:
                code = 124
        text = log.read_text(errors='replace')
        result = inspect_log(name, code, text, marker)
        result['compile_only'] = args.compile_only
        if args.compile_only:
            result['scope'] = '仅编译预检；未执行逻辑断言或GUI验收'
        if name == 'editor-workshop-switch':
            inner_path = project / 'outputs/workshop_switch/report.json'
            result['artifacts'] = [str(path) for path in sorted(inner_path.parent.glob('*'))
                                   if path.suffix in ['.png', '.json']]
            try:
                inner = json.loads(inner_path.read_text(encoding='utf-8'))
                result['checks'] = inner['checks']
                result['failures'] = inner['failures']
                result['not_tested'] = inner['not_tested']
                result['passed'] = result['passed'] and inner['passed'] and inner['checks'] > 0 and any(
                    path.endswith('.png') for path in result['artifacts'])
            except (OSError, ValueError, KeyError, TypeError) as error:
                result['passed'] = False
                result['evidence_error'] = str(error)
        if name in ['surface-paint', 'workshop-camera', 'editor-workshop-surface'] and not args.compile_only:
            inner_name = {'surface-paint': 'surface_paint_report.json', 'workshop-camera': 'workshop_camera_report.json', 'editor-workshop-surface': 'workshop_surface_editor_report.json'}[name]
            inner_path = project / 'outputs' / inner_name
            result['inner_report'] = str(inner_path)
            try:
                inner = json.loads(inner_path.read_text(encoding='utf-8'))
                result['checks'] = inner['checks']
                result['failures'] = len(inner['failures'])
                result['not_tested'] = inner.get('not_tested', inner.get('unexecuted', []))
                result['passed'] = result['passed'] and inner['passed'] and inner['checks'] > 0
            except (OSError, ValueError, KeyError, TypeError) as error:
                result['passed'] = False
                result['evidence_error'] = str(error)
                result['not_tested'] = ['验证入口未完成，业务断言及GUI截图未执行；详见日志']
        if name == 'plant-canopy-preview':
            result['scope'] = 'visual_only'
            result['full_suite_passed'] = False
        result['log'] = str(log)
        result['warnings'] = [line for line in text.splitlines() if 'WARNING:' in line]
        result['user_data_name'] = check_user_name
        result['renderer'] = 'real' if is_visual else 'headless'
        result['command'] = cmd
        if attachment_checks:
            summary = re.search(r'\[(?:attachment-library|building-attachments-visual|building-attachments-editor|scene-assembly|workshop-upgrade|workshop-attachments|workshop-attachments-editor|surface-paint|workshop-camera|workshop-surface-editor|plant-editor)\] (\d+) checks, (\d+) failures', text)
            for prefix in ['BUILDING_ATTACHMENTS_RESULT ', 'ATTACHMENT_LIBRARY_RESULT ']:
                for line in text.splitlines():
                    if line.startswith(prefix):
                        result['test_summary'] = json.loads(line[len(prefix):])
            if summary:
                result['checks'], result['failures'] = map(int, summary.groups())
            result['artifacts'] = [str(path) for path in sorted((project / 'outputs').rglob('*')) if path.suffix in ['.png', '.json']]
            report['source_hashes_after'] = attachment_source_hashes(GODOT_ROOT)
            report['source_changed_during_run'] = report['source_hashes_after'] != source_before
            result['source_consistent'] = not report['source_changed_during_run'] and not report['source_copy_mismatches']
            result['isolated_source_hashes_after'] = attachment_source_hashes(project)
            result['isolated_source_changed'] = {rel: digest for rel, digest in result['isolated_source_hashes_after'].items()
                                                 if rel != 'project.godot' and report['isolated_post_import_hashes'].get(rel) != digest}
            result['source_consistent'] = result['source_consistent'] and not result['isolated_source_changed']
            result['passed'] = result['passed'] and result['source_consistent']
            if name in ['workshop-attachments', 'editor-workshop-attachments']:
                inner_path = project / 'outputs' / ('workshop_attachments_logic_report.json' if name == 'workshop-attachments' else 'workshop_attachments_editor_report.json')
                result['inner_report'] = str(inner_path)
                result['full_source_hashes'] = report['isolated_source_hashes']
                try:
                    inner = json.loads(inner_path.read_text(encoding='utf-8'))
                    result['checks'] = inner['checks']
                    result['failures'] = len(inner['failures'])
                    result['scope'] = inner['scope']
                    result['automatic_gui'] = inner['automatic_gui']
                    result['direct_call'] = inner['direct_call']
                    result['not_tested'] = inner.get('not_tested', [])
                    result['passed'] = result['passed'] and inner['passed'] and inner['checks'] > 0
                except (OSError, ValueError, KeyError, TypeError) as error:
                    result['passed'] = False
                    result['evidence_error'] = str(error)
            library_rel = 'scenes/components/facilities/building_attachments/v002'
            report['production_library_hashes_after'] = {str(p.relative_to(GODOT_ROOT / library_rel)): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in sorted((GODOT_ROOT / library_rel).rglob('*')) if p.is_file()}
            report['isolated_library_hashes_after'] = {str(p.relative_to(project / library_rel)): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in sorted((project / library_rel).rglob('*')) if p.is_file()}
            result['library_bytes_unchanged'] = (report['production_library_hashes_before'] == report['production_library_hashes_after']
                and report['isolated_library_hashes_before'] == report['isolated_library_hashes_after'] and report['library_copy_identical'])
        report['results'][name] = result
        print(name, 'PASS' if result['passed'] else 'FAIL', 'exit=' + str(code), flush=True)
        if not result['passed']:
            print('\n'.join(text.splitlines()[-18:]), flush=True)
        (run_dir / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
        if attachment_checks and not result['passed']:
            report['not_executed'] = checks[checks.index(name) + 1:]
            (run_dir / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
            break
    release_user_data(user_name, run_dir)
    return 0 if all(x['passed'] for x in report['results'].values()) else 1


if __name__ == '__main__':
    raise SystemExit(main())
