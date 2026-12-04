import math
import bmesh
from mathutils import Euler, Matrix, Vector

from geometry import Model


IVORY = ('plaster', 'sand', 'stone', 'plaster', 'cream', 'sand')
STONE = ('stone', 'sand', 'lightgray', 'stone', 'cloud', 'sand')
GREEN = ('sage', 'moss_light', 'moss', 'sage', 'mint_white', 'sage')
RED = ('coral', 'red', 'peach', 'coral', 'red_dark', 'coral')
PINK = ('pink', 'pink_light', 'rose', 'pink', 'blush', 'pink_light')
BLUE = ('blue', 'sky', 'solar', 'blue', 'ice', 'sky')
WOOD = ('wood', 'honey', 'wood_mid', 'wood', 'wood_light', 'wood_mid')
DARK = ('darkwood', 'wood_mid', 'wood_edge', 'darkwood', 'bark', 'wood_edge')
IRON = ('slate', 'steel', 'rubber', 'slate', 'gray', 'slate')
STEEL = ('steel', 'silver', 'slate', 'steel', 'gray', 'silver')
GLASS = ('wood_mid', 'gold', 'ochre', 'honey', 'peach', 'ochre')
AQUA = ('sage_gray', 'seafoam', 'teal', 'sage_gray', 'ice', 'aqua')
GAP = .008


def rgb_face_colors(color):
    return tuple(color[i % len(color)] for i in range(6))


class Kit(Model):
    def __init__(self, collection, materials, swatches, name):
        super().__init__(collection, materials, swatches)
        self.part = name
        self.contacts = []
        self.relief = 0

    def box(self, name, center, size, color, *, bevel=.036, rho=.022, role='Matte',
            kind='vertical_structure', tilt=0, rotation=None, taper_axis=None, one_axis=False):
        # Keep load-bearing faces level when a wide floor member tapers in plan.
        axis = max(range(3), key=lambda i: size[i]) if taper_axis is None else taper_axis
        cross = [i for i in range(3) if i != axis]
        change = max(cross, key=lambda i: size[i])
        matrix = rotation or Matrix.Identity(3)
        verts = []
        for end in (-1, 1):
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                coords = [0.] * 3
                coords[axis] = end * size[axis] / 2
                for side, dimension in zip((a, b), cross):
                    shrink = end == 1 and (dimension == change or not one_axis)
                    coords[dimension] = side * size[dimension] / 2 * (1-rho if shrink else 1)
                verts.append(matrix @ Vector(coords) + Vector(center))
        faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
                 (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        if axis == 1:
            faces = [face[::-1] for face in faces]
        name = f'{self.part}.{name}'
        row = {'id': name, 'kind': kind, 'bottom': size[change], 'top': size[change]*(1-rho),
               'extent': size, 'taper_along': 'xyz'[axis], 'tilt_deg': tilt}
        # Openings and masonry are keyed vertically to preserve their planar interfaces.
        if taper_axis is not None and size[axis] < max(size):
            row['source_extent_m'] = row.pop('extent')
            row.pop('taper_along')
            row['axis_exception'] = 'vertical opening or masonry cross section'
        self.form.append(row)
        obj = self.mesh(name, verts, faces, rgb_face_colors(color), role=role,
                        bevel=min(bevel, min(size)*.44))
        obj['form_id'] = name
        return obj

    def beam(self, name, a, b, width, color, *, depth=None, bevel=.016, role='Matte',
             kind='vertical_structure'):
        a, b = Vector(a), Vector(b)
        delta = b-a
        return self.box(name, (a+b)/2, (width, depth or width, delta.length), color,
                        rotation=delta.to_track_quat('Z', 'Y').to_matrix(), bevel=bevel, role=role, kind=kind)

    def round(self, name, a, b, r0, r1, color, **kwargs):
        name = f'{self.part}.{name}'
        obj = super().round(name, a, b, r0, r1, color, **kwargs)
        obj['form_id'] = name
        return obj

    def prism(self, name, front, back, color, *, bottom, top, kind='shell', bevel=.036, role='Matte'):
        n = len(front)
        faces = [tuple(range(n)), tuple(reversed(range(n, 2*n)))]
        faces += [((i+1) % n, i, i+n, (i+1) % n+n) for i in range(n)]
        name = f'{self.part}.{name}'
        self.form.append({'id': name, 'kind': kind, 'bottom': bottom, 'top': top})
        obj = self.mesh(name, front+back, faces, color, role=role, bevel=bevel)
        bm=bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(obj.data)
        bm.free()
        obj['form_id'] = name
        return obj

    def rotate(self, objects, xyz, angles):
        p = Vector(xyz)
        rotate = Matrix.Translation(p) @ Euler(tuple(map(math.radians, angles))).to_matrix().to_4x4()
        rotate @= Matrix.Translation(-p)
        for obj in objects:
            obj.data.transform(rotate)

    def clearance(self, a, b, gap=GAP):
        self.contacts.append({'a': a.name, 'b': b.name, 'relation': 'clearance', 'gap_m': gap})

    def within(self, name, x0, x1, y0, y1, z0, z1, color, **kwargs):
        return self.box(name, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2),
                        (x1-x0, y1-y0, z1-z0), color, **kwargs)
