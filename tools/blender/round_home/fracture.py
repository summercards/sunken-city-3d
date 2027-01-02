"""Localised roof failures, traced over the five original repair masks.

The collision tiles and repair tracks remain in Godot. Units here are metres
in Models space. Only the damaged state uses these non-load-bearing meshes.
"""
from math import ceil, cos, sin, tau, exp
from random import Random
from pathlib import Path
import json

from mathutils import Vector as V
from geo import exterior, chain, cube

LAYOUT = Path('godot/scenes/components/facilities/rooftop_ranch/v012/repair_layout.json')
# Impact sites control falloff, fault density and where debris is deposited.
ZONES = {
    'west': ('West', [(-15.94,1.42), (-8.41,2.98)]),
    'center': ('Center', [(-2.22,.64), (.61,-2.33)]),
    'east': ('East', [(4.94,2.25)]),
    'tower_floor': ('Tower', [(13.86,2.36),(15.32,-4.14)]),
    'greenhouse_floor': ('Greenhouse', [(9.66,-2.55)])
}


def spans(tiles):
    """Dissolve internal tile edges, keeping L-shaped returns in the mask."""
    remaining = set(tiles)
    while remaining:
        l, b = min(remaining)
        r, t = l+1, b+1
        while (r,b) in remaining:
            r += 1
        while all((i,t) in remaining for i in range(l,r)):
            t += 1
        remaining -= {(i,j) for i in range(l,r) for j in range(b,t)}
        yield (l-8)*2.15, (r-8)*2.15, (b-3)*2.29, (t-3)*2.29


def clip(ring, a, b):
    mid = (a+b)*.5
    normal = b-a
    result = []
    for i, p in enumerate(ring):
        q = ring[i-1]
        d, e = (q-mid).dot(normal), (p-mid).dot(normal)
        if (d > 0) != (e > 0):
            result.append(q.lerp(p,d/(d-e)))
        if e <= 0:
            result.append(p)
    return result


def point(q, height):
    return q.x, height, q.y


def chip(part, q, level, size, rng):
    # Irregular pieces break off the slab edges. Oxide and aggregate are
    # visible in a few of the fractures, without sand or airborne debris.
    phase = rng.random()*tau
    ring = []
    for i in range(5):
        a = phase + (i+rng.uniform(-.21,.21))*tau/5
        ring.append(V((cos(a),sin(a)*.63))*rng.uniform(.63,1.)*size)
    verts = [point(q+v,level-size*.13) for v in ring]
    verts.extend(point(q+v*.69, level+size*.36+v.x*.31) for v in ring)
    part.poly(verts,chain(5)+[(4,3,2,1,0),tuple(range(5,10))],rng.choice((1,1,1,2,2,0)))


def slab(part, polygon, center, top, damage, rng):
    # Vary the width of the exposed, chipped lip along the crack. Keep the
    # inner edge below the face of the old paving, even on the raised west side.
    inset = .017 + .11*damage
    angle = rng.random()*tau
    grade = V((cos(angle),sin(angle)))*(.012+damage*.094)
    level = top - .017 - damage*rng.uniform(.18,.56)
    def height(p):
        return min(top+.028, level+grade.dot(p-center))
    ring = []
    for i, q in enumerate(polygon):
        p = polygon[i-1]
        count = ceil((q-p).length/.45)
        for j in range(count):
            v = p.lerp(q, j/count)
            ring.append(v.lerp(center, inset*rng.uniform(.42,1.43)))
    n = len(ring)
    verts = [point(v,top-.74) for v in ring]
    verts.extend(point(v,height(v)-rng.uniform(.016,.069)) for v in ring)
    crown = [v.lerp(center,rng.uniform(.024,.061)) for v in ring]
    verts.extend(point(v,height(v)) for v in crown)
    verts.extend([point(center,top-.74),point(center,height(center))])
    # Fan the two non-convex caps and use different atlas slots for the torn
    # concrete, exposed bevel and intact weathered wearing surface.
    count = len(part.mats)
    faces = chain(n)+[(i+n,j+n,k+n,l+n) for i,j,k,l in chain(n)]
    faces += [(3*n,(i+1)%n,i) for i in range(n)]
    faces += [(3*n+1,2*n+i,2*n+(i+1)%n) for i in range(n)]
    part.poly(verts,faces,1)
    tint = 1 if damage>.51 and rng.random()<.4 else 2
    part.mats[count+3*n:] = [(tint,False)]*n
    # One irregular trail of spalls per stressed edge, concentrated near the fall.
    if damage>.08 or rng.random()<.22:
        fracture = rng.choice(crown)
        for _ in range(rng.randint(2,5)):
            q = fracture.lerp(center,rng.uniform(.12,.72))
            radius = rng.uniform(.04,.112+.15*damage)
            chip(part,q,height(q),radius,rng)


def broken_span(part, bounds, top, impacts, rng):
    l,r,b,t = bounds
    corners = [V((l,b)),V((l,t)),V((r,t)),V((r,b))]
    # An opaque underside closes the view to the ocean through deep fissures.
    part.poly([point(q,h) for h in (top-.82,top-.71) for q in corners],cube,6)
    def stress(q):
        return max(exp(-((q.x-x)**2+(q.y-z)**2)*.24) for x,z in impacts)
    # Larger undisturbed sheets at the perimeter, close fractures around
    # crushed areas and an asymmetrical step down into each break.
    sites = []
    for _ in range(int((r-l)*(t-b)*5)):
        q = V((rng.uniform(l+.14,r-.14),rng.uniform(b+.14,t-.14)))
        radius = 1.92 - 1.33*stress(q)
        if all((p-q).length > radius for p in sites):
            sites.append(q)
    for a in sites:
        ring = corners
        for b_site in sites:
            if b_site is not a:
                ring = clip(ring,a,b_site)
        ring = [q for i,q in enumerate(ring) if (ring[i-1]-q).length>.04]
        assert len(ring)>=3
        center = sum(ring,V((0,0)))/len(ring)
        slab(part,ring,center,top,stress(center),rng)


def build():
    tracks = json.loads(LAYOUT.read_text())['placements']
    for index,(area,(name,impacts)) in enumerate(ZONES.items()):
        pieces = [entry['states'][-1][1] for entry in tracks
                  if entry['area']==area and entry['key'].startswith('deck_tile_')]
        tiles = {(round((x+16.125)/2.15),round((z+5.725)/2.29)) for x,y,z in pieces}
        assert len(tiles)==len(pieces)>0
        assert len({round(y,2) for x,y,z in pieces})==1
        part = exterior('Rupture'+name,0,1,1,'Apron')
        rng = Random(5911+index*239)
        for bounds in spans(tiles):
            broken_span(part,bounds,pieces[0][1]+.2,impacts,rng)
