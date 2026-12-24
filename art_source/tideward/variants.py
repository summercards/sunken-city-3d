"""Urban expansion variant modules (v0..v11) for the 600m-diameter sunken city.

Shares the exact Salt Enamel trim sheet, geometry Builder, bevel standards and
coral encrustation as the core Tideward kit, while providing:
- Low-rise courtyard villas & colonnade rowhouses (v0, v1)
- Stepped mid-rise terraced apartment blocks (v2)
- Open civic park pavilions for breathable plazas (v3)
- High-pier coastal viaduct spans, interchange hubs & collapsed spans (v4, v5, v11)
- Subsiding / leaning apartments & half-sheared / pancaked outer ruins (v6, v7, v8, v9)
- Stepped embankment terraces for outer depth transitions (v10)
"""
from math import sin, cos, pi
from random import Random
from roof_coral import colony as grow, overgrowth


VARIANT_BOUNDS = {
    "v0": {"lo": [-9.0, 0.0, -8.0], "hi": [9.0, 10.6, 8.0], "key": "courtyard_villa", "role": "city_structure"},
    "v1": {"lo": [-11.0, 0.0, -6.6], "hi": [11.0, 15.2, 6.6], "key": "arcade_rowhouse", "role": "city_structure"},
    "v2": {"lo": [-9.6, 0.0, -8.6], "hi": [9.6, 24.6, 8.6], "key": "stepped_midrise", "role": "city_structure"},
    "v3": {"lo": [-11.0, 0.0, -11.0], "hi": [11.0, 8.2, 11.0], "key": "civic_pavilion", "role": "city_structure"},
    "v4": {"lo": [-14.0, 0.0, -5.0], "hi": [14.0, 22.0, 5.0], "key": "viaduct_high_span", "role": "city_bridge"},
    "v5": {"lo": [-14.0, 0.0, -5.6], "hi": [14.0, 22.0, 5.6], "key": "viaduct_collapsed_span", "role": "city_bridge"},
    "v6": {"lo": [-9.2, 0.0, -8.6], "hi": [9.2, 21.2, 8.6], "key": "leaning_apartment", "role": "city_structure"},
    "v7": {"lo": [-9.6, 0.0, -9.0], "hi": [9.6, 17.6, 9.0], "key": "sheared_corner_ruin", "role": "city_structure"},
    "v8": {"lo": [-10.6, 0.0, -9.6], "hi": [10.6, 10.4, 9.6], "key": "pancake_ruin_hall", "role": "city_structure"},
    "v9": {"lo": [-10.0, 0.0, -10.0], "hi": [10.0, 5.2, 10.0], "key": "sunken_foundation_court", "role": "city_structure"},
    "v10": {"lo": [-13.0, 0.0, -13.0], "hi": [13.0, 8.6, 13.0], "key": "subsided_terrace_slope", "role": "city_road"},
    "v11": {"lo": [-8.5, 0.0, -8.5], "hi": [8.5, 22.0, 8.5], "key": "viaduct_interchange_pier", "role": "city_bridge"},
    "v12": {"lo": [-9.8, 0.0, -9.2], "hi": [9.8, 54.0, 9.2], "key": "stepped_sky_tower", "role": "city_structure"},
    "v13": {"lo": [-9.4, 0.0, -8.8], "hi": [9.4, 47.0, 8.8], "key": "fractured_highrise_tower", "role": "city_structure"},
}


def build_variant(g, vid, data):
    idx = int(vid[1:])
    r = Random(710 + idx)
    B, C, R, O = g.box, g.cyl, g.rod, g.ball
    w, H, d = [b - a for a, b in zip(data["lo"], data["hi"])]
    walls = [22, 62, 30, 60, 63, 31, 61]
    wall = walls[idx % len(walls)]
    wall2 = walls[(idx + 3) % len(walls)]
    trim = [10, 0, 13, 2, 6, 5][idx % 6]
    ac = [14, 4, 8, 5, 11, 6][idx % 6]

    if vid == "v0":
        # L-shaped two-story coastal courtyard villa with pergola terrace
        g.group = "Villa"
        B(0, 0.55, 0, w, 1.1, d, 14, b=0.35)
        # Main north wing (2 stories)
        B(-2.1, 4.6, -2.0, w - 4.4, 7.2, d - 4.2, wall, b=0.42)
        B(-2.1, 8.35, -2.0, w - 3.9, 0.34, d - 3.7, 0, b=0.28)
        # Side east wing (1.5 stories)
        B(4.6, 3.3, 1.5, 7.6, 4.6, d - 3.2, wall2, b=0.36)
        B(4.6, 5.75, 1.5, 8.0, 0.30, d - 2.8, trim, b=0.24)
        # Pitched coastal roof over main wing
        for s in (-1, 1):
            B(-2.1, 9.25, -2.0 + s * 1.9, w - 4.2, 0.24, 4.3, 15, rx=s * 0.26, b=0.12)
        B(-2.1, 9.0, -2.0, w - 4.6, 1.15, 3.2, wall, b=0.2)
        C(-5.2, 9.8, -2.6, 0.42, 1.5, 10, 8)
        # Courtyard pergola columns & beams
        for px in (-6.8, -3.4, 0.0):
            B(px, 2.6, 5.8, 0.48, 3.2, 0.48, 11, b=0.08)
        B(-3.4, 4.28, 5.8, 7.8, 0.24, 0.52, trim, b=0.08)
        for i in range(5):
            B(-6.6 + i * 1.6, 4.46, 3.8, 0.22, 0.18, 4.4, 10)
        # Windows & balcony
        for u in (-1, 1):
            B(-2.1 + u * 2.9, 3.1, 1.68, 2.4, 1.6, 0.18, 24 + idx % 6)
            B(-2.1 + u * 2.9, 6.3, 1.68, 2.4, 1.5, 0.18, 25 + idx % 6)
            B(-2.1 + u * 2.9, 5.42, 1.95, 2.7, 0.16, 0.62, 0)
        B(4.6, 3.2, 6.45, 3.6, 1.6, 0.18, 26)
        B(4.6, 4.35, 6.85, 4.1, 0.22, 0.95, 38 + idx % 6, rx=0.18, b=0.1)
        grow(g, 5.8, 5.95, 3.2, 0.95, 0)
        grow(g, -6.2, 8.55, -0.8, 0.78, 1)
        return "villa"

    if vid == "v1":
        # Three-story harbor colonnade rowhouse with rhythmic bays
        g.group = "Rowhouse"
        B(0, 0.6, 0, w, 1.2, d, 14, b=0.35)
        # Ground colonnade piers + recessed shopfront wall
        B(0, 2.65, -0.5, w - 1.2, 3.1, d - 2.2, wall2, b=0.32)
        for k in range(5):
            px = -8.8 + k * 4.4
            B(px, 2.65, d * 0.5 - 0.75, 0.88, 3.1, 0.88, 11, b=0.14)
            if k < 4:
                B(px + 2.2, 3.95, d * 0.5 - 0.75, 3.6, 0.48, 0.82, trim, b=0.1)
                B(px + 2.2, 2.7, d * 0.5 - 1.55, 2.8, 1.75, 0.16, 24 + k % 6)
        # Two upper residential floors
        B(0, 9.1, 0, w - 0.6, 9.6, d - 0.8, wall, b=0.46)
        for floor_y in (4.25, 9.05, 13.95):
            B(0, floor_y, 0, w - 0.2, 0.30, d - 0.3, trim if floor_y < 13 else 0, b=0.22)
        for row, fy in enumerate((6.6, 11.4)):
            for k in range(4):
                bx = -6.6 + k * 4.4
                for s in (-1, 1):
                    B(bx, fy, s * (d * 0.5 - 0.34), 2.5, 1.85, 0.18, 24 + (k + row) % 6)
                    B(bx, fy - 1.02, s * (d * 0.5 - 0.16), 2.8, 0.15, 0.52, 0)
                    if (k + row) % 2 == 0 and s > 0:
                        B(bx, fy - 1.05, d * 0.5 + 0.35, 3.0, 0.20, 1.05, 10, b=0.1)
                        B(bx, fy - 0.42, d * 0.5 + 0.82, 2.95, 0.10, 0.10, 1)
        # Twin roof skylights & parapet
        for sx in (-4.6, 4.6):
            B(sx, 14.55, -0.4, 3.8, 0.95, 3.2, wall2, b=0.18)
            B(sx, 15.08, -0.4, 4.1, 0.18, 3.5, 0, b=0.12)
        grow(g, -8.2, 14.15, 2.2, 0.88, 2)
        overgrowth(g, 6.6, 9.1, d * 0.5 - 0.1, 0.82, r)
        return "rowhouse"

    if vid == "v2":
        # Stepped 5-story setback terraced apartment (bridges low-rise & high-rise heights)
        g.group = "SteppedMidrise"
        B(0, 0.8, 0, w, 1.6, d, 14, b=0.4)
        # Tier 1 podium (2 floors)
        B(0, 5.2, 0, w - 0.6, 7.4, d - 0.6, wall, b=0.48)
        B(0, 9.05, 0, w - 0.2, 0.36, d - 0.2, 0, b=0.28)
        # Tier 2 setback (2 floors, shifted slightly north-west)
        B(-1.1, 13.4, -0.9, w - 4.2, 8.4, d - 3.6, wall2, b=0.44)
        B(-1.1, 17.75, -0.9, w - 3.8, 0.34, d - 3.2, trim, b=0.24)
        # Tier 3 penthouse + stair tower
        B(-2.2, 20.6, -1.6, w - 8.4, 5.4, d - 6.8, wall, b=0.36)
        B(-2.2, 23.45, -1.6, w - 8.0, 0.32, d - 6.4, 0, b=0.22)
        C(3.8, 19.6, -2.2, 1.25, 3.6, 10, 12)
        C(3.8, 21.5, -2.2, 1.38, 0.22, ac, 12)
        R((4.2, 21.6, -2.2), (4.0, 24.5, -2.2), 0.07, 1)
        # Windows across all 3 tiers
        for fy in (3.6, 7.1):
            for u in (-1, 0, 1):
                for s in (-1, 1):
                    B(u * 5.2, fy, s * (d * 0.5 - 0.28), 3.1, 1.9, 0.18, 24 + (u + 2) % 6)
                    B(u * 5.2, fy - 1.05, s * (d * 0.5 - 0.12), 3.4, 0.15, 0.48, 0)
        for fy in (11.4, 15.3):
            for u in (-1, 1):
                for s in (-1, 1):
                    B(-1.1 + u * 3.6, fy, -0.9 + s * (d * 0.5 - 2.08), 3.0, 1.85, 0.18, 25 + (u + 1) % 6)
                    B(-1.1 + u * 3.6, fy - 1.02, -0.9 + s * (d * 0.5 - 1.92), 3.3, 0.15, 0.46, trim)
        for s in (-1, 1):
            B(-2.2, 20.7, -1.6 + s * (d * 0.5 - 3.68), 3.6, 1.9, 0.18, 27)
        # Coral gardens on the generous setback terraces!
        grow(g, 5.4, 9.25, 3.8, 1.18, 0)
        grow(g, 4.8, 9.25, -3.6, 0.92, 2)
        grow(g, 2.8, 17.95, 2.4, 0.96, 1)
        overgrowth(g, -6.2, 9.1, d * 0.5 - 0.2, 0.95, r)
        return "midrise"

    if vid == "v3":
        # Open sunken civic pavilion & plaza square (breathable public space)
        g.group = "Pavilion"
        B(0, 0.32, 0, w, 0.64, d, 31, b=0.45)
        B(0, 0.72, 0, w - 2.4, 0.24, d - 2.4, 22, b=0.35)
        # Central low octagonal reflection basin
        C(0, 1.12, 0, 3.4, 0.62, 14, 8)
        C(0, 1.02, 0, 2.6, 0.42, 4, 8)
        C(0, 1.95, 0, 0.68, 1.65, 10, 8)
        # 8 perimeter columns supporting open coastal ring beams
        for sx in (-7.2, 0.0, 7.2):
            for sz in (-7.2, 0.0, 7.2):
                if sx == 0.0 and sz == 0.0:
                    continue
                C(sx, 3.9, sz, 0.48, 6.2, 11, 10)
                B(sx, 0.98, sz, 1.24, 0.36, 1.24, trim, b=0.1)
                B(sx, 6.95, sz, 1.18, 0.32, 1.18, 0, b=0.1)
        for s in (-1, 1):
            B(0, 7.35, s * 7.2, 16.2, 0.48, 0.92, wall, b=0.14)
            B(s * 7.2, 7.35, 0, 0.92, 0.48, 16.2, wall, b=0.14)
            # Benches along plaza edge
            B(s * 4.8, 1.18, s * 8.9, 3.2, 0.46, 0.85, 10, b=0.08)
        for k in range(5):
            B(-6.4 + k * 3.2, 7.75, 0, 0.32, 0.28, 15.6, trim)
        grow(g, 0, 2.8, 0, 0.95, 0)
        grow(g, 7.2, 7.65, 7.2, 0.85, 1)
        return "plaza"

    if vid == "v4":
        # High-pier coastal viaduct span (28m span, 22m tall for crossing outer valleys)
        g.group = "ViaductHigh"
        deck_y = H - 1.65
        for sx in (-9.2, 9.2):
            # Tapered twin-column portal pier with tie beam
            B(sx, 0.65, 0, 3.6, 1.3, 8.2, 14, b=0.32)
            for sz in (-2.5, 2.5):
                B(sx, deck_y * 0.5, sz, 1.48, deck_y - 0.6, 1.56, 31, b=0.22)
            B(sx, deck_y * 0.48, 0, 1.32, 0.85, 6.4, ac, b=0.14)
            B(sx, deck_y - 0.85, 0, 2.4, 1.15, 8.8, 22, b=0.22)
        # Main box girder + cantilevered sidewalk deck
        B(0, deck_y - 0.62, 0, w, 1.15, 5.4, 30, b=0.16)
        B(0, deck_y + 0.12, 0, w, 0.46, d - 0.4, 22, b=0.12)
        for sz in (-1.65, 1.65):
            B(0, deck_y + 0.40, sz, w, 0.11, 0.16, 11)
        for sz in (-1, 1):
            B(0, deck_y + 0.62, sz * (d * 0.5 - 0.45), w, 0.56, 0.34, trim, b=0.06)
            B(0, deck_y + 1.18, sz * (d * 0.5 - 0.45), w, 0.14, 0.18, 0)
            for k in range(7):
                px = -12.0 + k * 4.0
                B(px, deck_y + 0.92, sz * (d * 0.5 - 0.45), 0.18, 0.62, 0.22, 11)
        # Overhead tram catenary arch at center
        for sz in (-4.2, 4.2):
            R((0, deck_y + 0.35, sz), (0, H - 0.08, sz * 0.88), 0.11, 1)
        R((0, H - 0.12, -3.7), (0, H - 0.12, 3.7), 0.09, 10)
        grow(g, -9.2, 1.4, 3.4, 1.05, 2)
        grow(g, 9.2, deck_y + 0.42, -3.8, 0.76, 0)
        return "bridge"

    if vid == "v5":
        # Fractured outer viaduct span: west half standing, east deck snapped & plunging down
        g.group = "ViaductCollapsed"
        deck_y = H - 1.65
        # Intact west pier
        B(-9.4, 0.65, 0, 3.6, 1.3, 8.2, 14, b=0.32)
        for sz in (-2.5, 2.5):
            B(-9.4, deck_y * 0.5, sz, 1.48, deck_y - 0.6, 1.56, 31, b=0.22)
        B(-9.4, deck_y * 0.48, 0, 1.32, 0.85, 6.4, ac, b=0.14)
        B(-9.4, deck_y - 0.85, 0, 2.4, 1.15, 8.8, 22, b=0.22)
        # Standing west deck stub (-14 to -1.5)
        B(-7.7, deck_y - 0.58, 0, 12.6, 1.1, 5.4, 30, b=0.14)
        B(-7.7, deck_y + 0.12, 0, 12.6, 0.46, d - 0.8, 22, b=0.12)
        for sz in (-1, 1):
            B(-7.9, deck_y + 0.62, sz * 4.25, 12.2, 0.54, 0.34, trim)
        # Snapped east pier stump + rubble pile at seabed
        B(9.2, 0.65, 0, 3.8, 1.3, 8.4, 14, b=0.32)
        B(9.2, 4.2, -2.3, 1.6, 6.8, 1.7, 31, rz=0.08, b=0.2)
        B(9.2, 2.9, 2.3, 1.6, 4.4, 1.7, 31, rz=-0.12, b=0.2)
        # Plunging broken deck slab angling down from fracture to seabed rubble!
        B(5.4, deck_y * 0.52, 0.15, 14.2, 0.95, d - 1.1, 22, rz=-0.46, rx=0.05, b=0.16)
        B(5.2, deck_y * 0.48 - 0.55, 0.15, 13.6, 0.85, 5.0, 30, rz=-0.46, rx=0.05, b=0.14)
        # Exposed bent rebar & fallen blocks at break joint and toe
        for k in range(5):
            zz = -3.2 + k * 1.6
            R((-1.4, deck_y + 0.05, zz), (0.8, deck_y - 1.15, zz + 0.18), 0.065, 1)
            B(10.8 + (k % 2) * 1.4, 1.1 + 0.3 * (k % 3), zz * 0.85, 2.2, 1.1, 1.8, 11, rz=0.35 * (k - 2), ry=0.4 * k, b=0.18)
        grow(g, -2.2, deck_y + 0.4, 2.8, 0.92, 1)
        grow(g, 9.2, 7.7, -2.3, 1.05, 0)
        return "bridge"

    if vid == "v6":
        # Subsiding & leaning 4-story outer-ring apartment (~10.5 deg structural tilt)
        g.group = "LeaningApartment"
        tilt = 0.185
        # Fractured stepped base plinth keeping bottom grounded while upper block tilts
        B(0, 1.1, 0, w, 2.2, d, 14, b=0.45)
        B(2.4, 1.9, 0.8, w * 0.62, 1.8, d * 0.76, 11, rz=-0.08, b=0.3)
        # Tilted 4-story main body
        B(0.8, 10.6, 0.0, w - 2.6, 16.4, d - 2.4, wall, rz=-tilt, rx=0.04, b=0.46)
        for fl in range(4):
            yy = 4.6 + fl * 3.9
            xx = 0.8 + (yy - 10.6) * sin(tilt)
            B(xx, yy, 0, w - 2.1, 0.30, d - 1.9, trim if fl < 3 else 0, rz=-tilt, rx=0.04, b=0.2)
            for u in (-1, 1):
                for s in (-1, 1):
                    B(xx + u * 3.4, yy + 1.85, s * (d * 0.5 - 1.25), 2.6, 1.75, 0.2, 24 + (fl + u + 1) % 6, rz=-tilt, rx=0.04)
        # Sliding rooftop water tank & cracked parapet
        B(2.6, 19.6, -1.2, 4.2, 2.2, 3.8, wall2, rz=-tilt - 0.06, b=0.22)
        C(-1.8, 19.4, 1.8, 1.15, 2.1, 10, 12)
        # Rubble talus at the subsided toe
        for k in range(6):
            B(5.8 - (k % 2) * 1.6, 0.95 + 0.25 * (k % 3), -4.8 + k * 1.9, 2.6, 1.2, 2.1, 11, rz=-0.32, ry=k * 0.5, b=0.22)
        grow(g, -2.4, 18.8, 2.2, 1.05, 0)
        overgrowth(g, 3.6, 11.2, d * 0.5 - 1.1, 1.0, r)
        return "ruin"

    if vid == "v7":
        # Half-sheared corner ruin: west wing standing 3 stories, east diagonal collapsed into stepped slabs
        g.group = "ShearedRuin"
        B(0, 0.75, 0, w, 1.5, d, 14, b=0.4)
        # Standing west wing
        B(-4.2, 8.6, -1.2, w * 0.52, 14.8, d - 2.6, wall, b=0.42)
        B(-4.2, 16.15, -1.2, w * 0.54, 0.34, d - 2.2, 0, b=0.24)
        for fl in range(3):
            yy = 3.8 + fl * 4.2
            for s in (-1, 1):
                B(-4.4, yy + 1.6, -1.2 + s * (d * 0.5 - 1.35), 3.4, 1.8, 0.2, 25 + fl % 6)
                B(-4.4, yy + 0.55, -1.2 + s * (d * 0.5 - 1.18), 3.8, 0.16, 0.5, trim)
        # Sheared stepped eastern floor ledges + diagonal fallen wall slab
        B(2.8, 3.9, 0.4, w * 0.48, 5.2, d - 3.2, wall2, b=0.34)
        B(1.6, 8.1, -0.8, w * 0.38, 3.4, d * 0.58, wall, b=0.28)
        B(4.6, 5.6, 1.6, 7.6, 0.42, 6.8, 22, rz=-0.42, rx=0.18, b=0.18)
        B(5.8, 2.4, -2.6, 6.4, 0.38, 5.8, 31, rz=-0.58, rx=-0.15, b=0.16)
        # Exposed columns & rebar along fracture line
        for sz in (-3.6, 0.4, 4.0):
            B(0.8, 6.8, sz, 0.72, 11.2, 0.72, 11, b=0.1)
            R((0.8, 12.4, sz), (2.1, 13.8, sz + 0.25), 0.06, 1)
        grow(g, 2.4, 9.9, -0.8, 1.12, 2)
        grow(g, -4.8, 16.4, 1.8, 0.95, 0)
        return "ruin"

    if vid == "v8":
        # Heavily collapsed outer-rim pancake ruin hall
        g.group = "PancakeRuin"
        B(0, 0.65, 0, w, 1.3, d, 14, b=0.45)
        # Broken perimeter wall stubs & tilted columns
        B(-6.8, 3.4, -4.2, 5.8, 4.8, 6.4, wall, rz=0.09, b=0.32)
        for sx, sz, hh, tz in [(-7.8, 5.2, 5.6, 0.14), (6.8, -5.4, 4.4, -0.22), (7.2, 4.8, 3.6, -0.18), (-1.2, -6.2, 5.2, 0.11)]:
            B(sx, hh * 0.5 + 0.8, sz, 1.15, hh, 1.15, 11, rz=tz, b=0.16)
        # Two large tilted floor/roof slabs pancaked over rubble
        B(-0.8, 4.8, 0.6, w * 0.74, 0.52, d * 0.72, 22, rz=-0.24, rx=0.14, b=0.24)
        B(1.8, 7.2, -0.8, w * 0.62, 0.48, d * 0.60, 31, rz=-0.34, rx=-0.12, b=0.22)
        # Collapsed gable roof section resting on upper slab
        B(2.4, 8.8, -1.0, 7.8, 0.32, 6.8, 15, rz=-0.48, rx=0.16, b=0.14)
        for k in range(9):
            ang = k * 0.7
            B(cos(ang) * 6.4, 1.35 + (k % 3) * 0.35, sin(ang) * 5.8, 2.5, 1.15, 2.0, [11, wall2, 14][k % 3], rz=0.28 * (k % 3 - 1), ry=ang, b=0.2)
        grow(g, 0.6, 7.9, -0.8, 1.18, 1)
        grow(g, -6.4, 6.0, -3.8, 0.88, 0)
        return "ruin"

    if vid == "v9":
        # Deep-rim silted building foundation court & broken arches
        g.group = "FoundationCourt"
        B(0, 0.42, 0, w, 0.84, d, 31, b=0.48)
        # Low silted stone walls around perimeter with wide gaps for swimming
        B(-6.2, 1.9, -7.8, 6.8, 2.4, 1.1, 14, b=0.22)
        B(5.4, 1.5, -7.8, 7.4, 1.7, 1.1, 14, rz=-0.06, b=0.22)
        B(-7.8, 2.1, 2.4, 1.1, 2.8, 9.6, wall, b=0.22)
        B(7.8, 1.4, -1.8, 1.1, 1.5, 8.2, wall2, rx=0.08, b=0.22)
        # Corner stub columns & fallen lintel beam
        for sx, sz, hh in [(-7.8, -7.8, 4.6), (7.8, -7.8, 3.2), (-7.8, 7.6, 3.8), (7.6, 7.2, 2.1)]:
            C(sx, hh * 0.5 + 0.5, sz, 0.58, hh, 11, 10)
        B(0.6, 1.35, 5.2, 7.4, 0.72, 0.92, trim, rz=0.14, ry=0.28, b=0.14)
        for k in range(6):
            B(-5.5 + k * 2.2, 1.05, -1.5 + (k % 3) * 2.4, 1.9, 0.78, 1.6, 11, ry=k * 0.6, b=0.18)
        grow(g, -7.8, 4.9, -7.8, 0.92, 2)
        return "ruin"

    if vid == "v10":
        # Stepped coastal subsidence embankment & terrace slope (bridges terrain drops)
        g.group = "TerraceSlope"
        steps = 4
        for s in range(steps):
            frac = (s + 1) / steps
            zz = -d * 0.5 + (s + 0.5) * (d / steps)
            hh = H * (1.0 - 0.68 * (s / (steps - 1)))
            B(0, hh * 0.5, zz, w - s * 0.4, hh, d / steps + 0.35, 14 if s % 2 else 22, b=0.36)
            B(0, hh + 0.12, zz + d / (2 * steps) - 0.25, w - s * 0.5, 0.28, 0.52, trim, b=0.1)
        # Side cheek walls with broken balustrade posts
        for sx in (-1, 1):
            B(sx * (w * 0.5 - 0.65), H * 0.44, -2.0, 1.2, H * 0.82, d * 0.78, 31, rx=0.22, b=0.24)
        grow(g, -8.5, H * 0.88, -8.2, 1.02, 0)
        return "street"

    if vid == "v11":
        # Viaduct interchange hub / pier tower with cross-cantilever decks
        g.group = "ViaductHub"
        deck_y = H - 1.65
        B(0, 0.9, 0, w * 0.82, 1.8, d * 0.82, 14, b=0.42)
        C(0, deck_y * 0.5, 0, 3.2, deck_y - 0.8, 31, 12)
        for yy in (4.5, 10.5, 16.2):
            C(0, yy, 0, 3.55, 0.52, ac, 12)
        B(0, deck_y - 0.55, 0, w - 0.8, 1.1, 6.2, 30, b=0.22)
        B(0, deck_y - 0.55, 0, 6.2, 1.1, d - 0.8, 30, b=0.22)
        B(0, deck_y + 0.16, 0, w - 0.2, 0.48, d - 0.2, 22, b=0.45)
        for s in (-1, 1):
            B(s * (w * 0.5 - 0.45), deck_y + 0.68, 0, 0.34, 0.58, d - 2.4, trim)
            B(0, deck_y + 0.68, s * (d * 0.5 - 0.45), w - 2.4, 0.58, 0.34, trim)
        grow(g, 3.8, deck_y + 0.46, 3.8, 0.95, 1)
        return "bridge"

    if vid == "v12":
        # 54m stepped coastal apartment tower (podium + middle shaft + upper belvedere crown)
        g.group = "SteppedSkyTower"
        B(0, 1.4, 0, w, 2.8, d, 14, b=0.45)
        # Podium (y = 2.8 .. 19.6, 4 floors)
        B(0, 11.2, 0, w - 0.8, 16.8, d - 0.8, wall, b=0.52)
        B(0, 19.8, 0, w - 0.3, 0.42, d - 0.3, 0, b=0.30)
        # Mid shaft (y = 20.0 .. 38.8, 5 floors, setback)
        B(-0.6, 29.4, -0.4, w - 3.6, 18.8, d - 3.2, wall2, b=0.48)
        B(-0.6, 39.0, -0.4, w - 3.1, 0.38, d - 2.7, trim, b=0.26)
        # Upper crown tower (y = 39.2 .. 50.4, 3 floors)
        B(-1.2, 44.8, -0.8, w - 7.2, 11.2, d - 6.2, wall, b=0.40)
        B(-1.2, 50.6, -0.8, w - 6.7, 0.36, d - 5.7, 0, b=0.24)
        # Rooftop water tank + mast reaching 54m
        C(2.2, 52.1, -1.6, 1.45, 2.8, 10, 12)
        C(2.2, 53.6, -1.6, 1.58, 0.24, ac, 12)
        R((-3.2, 50.8, 0.0), (-3.0, 54.0, 0.0), 0.08, 1)
        # Rhythmic windows & corner balconies
        for fl in range(4):
            fy = 5.2 + fl * 4.0
            for u in (-1, 0, 1):
                for s in (-1, 1):
                    B(u * 5.4, fy, s * (d * 0.5 - 0.34), 3.1, 2.0, 0.2, 24 + (fl + u + 1) % 6)
                    B(u * 5.4, fy - 1.12, s * (d * 0.5 - 0.16), 3.4, 0.16, 0.52, 0)
        for fl in range(5):
            fy = 22.2 + fl * 3.6
            for u in (-1, 1):
                for s in (-1, 1):
                    B(-0.6 + u * 3.8, fy, -0.4 + s * (d * 0.5 - 1.95), 2.9, 1.85, 0.2, 25 + (fl + u) % 6)
                    if (fl + u) % 2 == 0 and s > 0:
                        B(-0.6 + u * 3.8, fy - 1.05, -0.4 + d * 0.5 - 1.35, 3.3, 0.22, 1.15, trim, b=0.1)
        for fl in range(3):
            fy = 41.2 + fl * 3.4
            for s in (-1, 1):
                B(-1.2, fy, -0.8 + s * (d * 0.5 - 3.45), 4.2, 1.8, 0.2, 26 + fl % 6)
        grow(g, 5.8, 20.1, 4.2, 1.25, 0)
        grow(g, -6.2, 20.1, -4.0, 1.05, 2)
        grow(g, 3.2, 39.3, 2.8, 1.12, 1)
        grow(g, -2.6, 50.9, 1.4, 0.95, 0)
        return "midrise"

    if vid == "v13":
        # 47m weathered outer high-rise with partially sheared upper floors (dramatic at ~25 deg tilt!)
        g.group = "FracturedHighrise"
        B(0, 1.5, 0, w, 3.0, d, 14, b=0.46)
        # Main lower 7-story shaft (y = 3.0 .. 31.0)
        B(0, 17.0, 0, w - 1.0, 28.0, d - 1.0, wall, b=0.50)
        for band_y in (11.5, 20.5, 31.2):
            B(0, band_y, 0, w - 0.5, 0.36, d - 0.5, trim if band_y < 30 else 0, b=0.26)
        # Intact west upper tower wing (y = 31.2 .. 45.2)
        B(-3.4, 38.2, -0.6, w * 0.54, 14.0, d - 2.2, wall2, b=0.42)
        B(-3.4, 45.4, -0.6, w * 0.56, 0.36, d - 1.8, 0, b=0.22)
        B(-3.8, 46.2, -1.4, 3.6, 1.6, 3.2, wall, b=0.18)
        # Sheared east upper ledges + tilted collapsed roof slab + exposed frame columns
        B(3.2, 34.4, 0.4, w * 0.44, 6.2, d - 3.0, wall, b=0.34)
        B(4.4, 38.6, 0.8, 7.4, 0.46, 6.8, 22, rz=-0.38, rx=0.14, b=0.18)
        for sz in (-3.2, 0.6, 3.4):
            B(2.6, 37.5, sz, 0.78, 12.6, 0.78, 11, b=0.12)
            R((2.6, 43.8, sz), (3.8, 45.6, sz + 0.2), 0.07, 1)
        # Windows along shaft & upper wing
        for fl in range(6):
            fy = 5.8 + fl * 4.2
            for u in (-1, 1):
                for s in (-1, 1):
                    B(u * 3.8, fy, s * (d * 0.5 - 0.42), 3.0, 1.95, 0.2, 24 + (fl + u + 1) % 6)
                    B(u * 3.8, fy - 1.12, s * (d * 0.5 - 0.24), 3.3, 0.15, 0.48, trim)
                    if s > 0 and (fl + u) % 3 == 0:
                        B(u * 3.8, fy - 1.15, d * 0.5 + 0.32, 3.4, 0.22, 1.1, 11, rz=0.16 * u, b=0.1)
        for fl in range(3):
            fy = 33.8 + fl * 3.8
            for s in (-1, 1):
                B(-3.4, fy, -0.6 + s * (d * 0.5 - 1.05), 3.6, 1.85, 0.2, 25 + fl % 6)
        grow(g, 3.6, 37.7, -1.2, 1.22, 2)
        grow(g, -4.2, 45.7, 1.6, 1.08, 0)
        overgrowth(g, 4.2, 20.6, d * 0.5 - 0.3, 1.1, r)
        return "ruin"

    raise KeyError(vid)
