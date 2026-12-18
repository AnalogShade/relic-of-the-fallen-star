"""Rebuild the playable world's wood only. Requires numpy, scipy and Godot 4.6.
Set RELIC_WOOD_WORK to an absolute scratch directory. Use a separate test user dir.
Run godot --headless --path godot -s res://tests/bake_tree_wood.gd
then python tools/bake_tree_wood.py --grids, same Godot script with -- --terrain,
python tools/bake_tree_wood.py, finally Godot script with -- --pack.
"""
import json
import os
import sys
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

WORK = Path(os.environ["RELIC_WOOD_WORK"])
ROWS = json.loads((WORK / "raw.json").read_text(encoding="utf8"))
TAU = 2 * np.pi
UP = np.array([0., 1., 0.])
norm = np.linalg.norm
stats = Counter()


def unit(v):
    return v / np.maximum(norm(v, axis=-1, keepdims=True), 1e-8)


def parts(row):
    # Only referenced vertices count. Clearance leaves the unused positions in place.
    with (WORK / ("raw" + row["id"])).open("rb") as f:
        n = int.from_bytes(f.read(4), "little")
        v = np.fromfile(f, "<f", n*3).reshape(-1, 3)
        ix = np.fromfile(f, "<i")
    if not len(ix):
        ix = np.arange(n)
    u, idx = np.unique(v[ix], axis=0, return_inverse=True)
    other = np.roll(idx.reshape(-1, 3), 1, axis=1).ravel()
    graph = coo_matrix((np.ones(len(idx)), (idx, other)), shape=(len(u), len(u)))
    count, group = connected_components(graph, directed=False)
    order = np.argsort(group[idx[::3]])
    groups = np.split(order, np.cumsum(np.bincount(group[idx[::3]]))[:-1])
    assert len(groups) == count
    for g in groups:
        ids, local = np.unique(idx.reshape(-1, 3)[g].flatten(), return_inverse=True)
        yield u[ids].astype(float), local.reshape(-1, 3)


class Tree:
    def __init__(self, row, rings, kind):
        self.row = row
        self.kind = kind
        self.giant = "/TreeVariants/" in row["path"]
        self.c = rings.mean(axis=1)
        self.rad = norm(rings-self.c[:, None], axis=-1).mean(axis=1)
        self.top = rings[:, :, 1].max()
        self.base = self.c[0]
        self.roots = []
        self.transform = np.array(row["t"][3:]).reshape(3, 3)
        self.origin = np.array(row["t"][:3])
        self.center = self.base @ self.transform + self.origin
        self.steps = 22 if self.giant else 11
        self.step = (8 if self.giant else 4.5 if kind == "oak" else 1.5) / self.steps
        self.grid = [*self.center, self.step, self.steps]
        key = np.rint(self.center[[0, 2]] * 100).astype(int)
        self.seed = int((key[0]*73856093 ^ key[1]*19349663) & 0xffffffff)
        stats[kind] += 1

    def read_grid(self, f):
        size = self.steps*2+1
        y = np.fromfile(f, "<f", size*size).reshape(size, size)
        bad = ~np.isfinite(y)
        if bad.all():
            print("No terrain", self.center)
            y.fill(self.center[1])
        elif bad.any():
            y = y[tuple(distance_transform_edt(bad, return_distances=False, return_indices=True))]
        self.heights = y

    def ground(self, p):
        delta = (p-self.base) @ self.transform
        coords = delta[..., [2, 0]].reshape(-1, 2).T / self.step + self.steps
        h = map_coordinates(self.heights, coords, order=1, mode="nearest")
        return ((h-self.origin[1])/self.transform[1, 1]).reshape(p.shape[:-1])


def collect():
    trees, limbs, loose = [], [], []
    for r in ROWS:
        path = r["path"]
        if path.endswith("/OasisFoliage"):
            continue  # old low-poly wristbands are now part of the palm itself
        if path.endswith("/OasisPalmWood"):
            # Rejoin the individual logs by their shared centreline endpoints.
            segments = []
            for v, _ in parts(r):
                assert len(v) == 14
                segments.append(v[v[:, 1].argsort()].reshape(2, 7, 3))
            segments.sort(key=lambda a: a[0, :, 1].mean())
            while segments:
                chain = list(segments.pop(0))
                while segments:
                    dist = [norm(a[0].mean(0)-chain[-1].mean(0)) for a in segments]
                    if min(dist) > .06:
                        break
                    chain.append(segments.pop(np.argmin(dist))[1])
                assert len(chain) == 10
                trees.append(Tree(r, np.array(chain), "palm"))
            continue
        for v, idx in parts(r):
            if path.endswith("Sapin alpha • Tronc"):
                trees.append(Tree(r, v[v[:, 1].argsort()].reshape(13, 12, 3), "fir"))
            elif "Racine" in path:
                limbs.append((r, v, idx))
            elif len(v) == 88:
                trees.append(Tree(r, v[v[:, 1].argsort()].reshape(8, 11, 3), "oak"))
            elif len(v) == 21:
                limbs.append((r, v, idx))
            else:
                loose.append((r, v, idx))

    # Keep branch endpoints and root bearings associated with their own tree,
    # including where the original artist used different materials for each one.
    stands = defaultdict(list)
    for t in trees:
        if t.kind == "oak":
            stands[t.row["path"].split("/TEST_Wood_")[0]].append(t)
    axes = {k: cKDTree(np.concatenate([t.c for t in items])) for k, items in stands.items()}
    branches = []
    for r, v, idx in limbs:
        key = r["path"].split("/TEST_Wood_")[0]
        d, match = axes[key].query(v)
        i = match[d.argmin()]
        t = stands[key][i//8]
        if "Racine" in r["path"]:
            t = next(a for a in stands[key] if int(a.row["id"])+1 == int(r["id"]))
        if min(d) > 1.8 and "Racine" not in r["path"]:
            loose.append((r, v, idx))
        elif v[:, 1].mean() < t.base[1]+1.9 or "Racine" in r["path"]:
            base = t.c[1] if t.giant else t.base
            end = v[np.argsort(norm((v-base)[:, [0, 2]], axis=1))[-7:]].mean(0)
            t.roots.append((r, end))
        else:
            branches.append((r, v, t))
    print(stats, "root counts", Counter(len(t.roots) for t in trees if t.kind == "oak"),
          "branches", len(branches), "other wood", len(loose))
    return trees, branches, loose


def main():
    trees, branches, loose = collect()
    grids = json.dumps([t.grid for t in trees])
    path = WORK / "grids.json"
    if "--grids" in sys.argv:
        path.write_text(grids)
        return
    assert path.read_text() == grids
    with (WORK / "terrain.bin").open("rb") as f:
        for t in trees:
            t.read_grid(f)
    sculpt(trees, branches, loose)


def ease(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)


def direction(a):
    return np.stack([np.cos(a), np.zeros_like(a), np.sin(a)], axis=-1)


def field(a, shape):
    return np.broadcast_to(a, shape)


class Mesh:
    """Sweeps use the same seam vertices for smooth normals and split UVs.
    The two coarser index buffers share vertices with the full-detail surface.
    """
    def __init__(self):
        self.data = []
        self.lods = [[], [], []]
        self.n = 0

    def append(self, p, n, tangent, colors, uv, cut, levels):
        assert np.isfinite(p).all()
        self.data.append([a.reshape(-1, a.shape[-1]) for a in (p, n, tangent, colors, uv, cut)])
        for target, faces in zip(self.lods, levels):
            target.append(faces.ravel()+self.n)
        self.n += p.size//3

    def sweep(self, p, tint, moss, u, v, cut=None, *, closed=True, small=False):
        shape = p.shape[:2]
        if closed:
            p[:, -1] = p[:, 0]
            around = np.roll(p[:, :-1], -1, axis=1)-np.roll(p[:, :-1], 1, axis=1)
            around = np.concatenate([around, around[:, :1]], axis=1)
        else:
            around = np.gradient(p, axis=1)
        down = np.gradient(p, axis=0)
        n = unit(np.cross(down, around))
        tangent = np.concatenate([unit(around), np.ones((*shape, 1))], axis=-1)
        color = np.concatenate([field(tint, p.shape), field(moss, shape)[..., None]], axis=-1)
        uv = np.stack([field(u, shape), field(v, shape)], axis=-1)
        if cut is None:
            cut = np.full_like(uv, 8.)
        levels = []
        for step in (1, 2, 4):
            h, w = shape
            x = np.linspace(0, w-1, max(4 if closed else 2, round((w-1)/step))+1).round().astype(int)
            y = np.linspace(0, h-1, max(1, round((h-1)/step))+1).round().astype(int)
            grid = y[:, None]*w+x
            a, b, c, d = grid[:-1, :-1], grid[:-1, 1:], grid[1:, :-1], grid[1:, 1:]
            faces = np.stack([a, b, c, b, d, c], axis=-1)
            levels.append(faces if not small or step < 4 else np.empty(0, int))
        self.append(p, n, tangent, color, uv, cut, levels)
        if closed and not small:
            # Close branch tips and trunk tops under the unchanged canopy.
            # The same ring is used at each level of detail.
            k = shape[1]-1
            for level, step in enumerate((1, 2, 4)):
                ring = np.linspace(0, k, max(4, round(k/step))+1).round().astype(int)[:-1]
                cap = np.stack([np.zeros(len(ring)-2, int), ring[1:-1], ring[2:]], axis=-1)
                self.lods[level].append(cap.ravel()+self.n-shape[1])

    def preserve(self, v, faces, tint):
        # Clipped wood at the trail boundary and a fallen log. Keep every cut.
        a, b, c = v[faces].transpose(1, 0, 2)
        normals = np.zeros_like(v)
        for col in faces.T:
            np.add.at(normals, col, unit(np.cross(c-a, b-a)))
        n = unit(normals)
        n[norm(n, axis=1) < .5] = UP
        axis = np.linalg.svd(v-v.mean(0), full_matrices=False)[2][0]
        t = np.cross(n, axis)
        pole = norm(t, axis=1) < .01
        t[pole] = np.cross(n[pole], np.roll(axis, 1))
        tangents = np.column_stack([unit(t), np.ones(len(v))])
        uv = np.column_stack([v @ unit(np.cross(axis, [0., .2, 1.])), -v @ axis])*.5
        self.append(v, n, tangents, field([*tint, 0], (len(v), 4)), uv, np.full_like(uv, 8.), [faces]*3)

    def write(self, file):
        with file.open("wb") as f:
            f.write(self.n.to_bytes(4, "little"))
            for arrays in zip(*self.data):
                a = np.concatenate(arrays)
                assert len(a) == self.n and np.isfinite(a).all()
                a.astype("<f").tofile(f)
            previous = 1 << 30
            for i, buffers in enumerate(self.lods):
                ids = np.concatenate(buffers)
                if len(ids) >= previous:
                    ids = np.empty(0, int)
                previous = len(ids)
                stats[f"triangles {i}"] += len(ids)//3
                f.write(len(ids).to_bytes(4, "little"))
                ids.astype("<i").tofile(f)


def trunk(t, meshes):
    rng = np.random.default_rng(t.seed)
    rand = rng.uniform
    oak, palm = t.kind == "oak", t.kind == "palm"
    c, r = t.c.copy(), t.rad[0]
    if t.giant:
        # The large stream trees have deliberately offset feet.
        c[0] = c[0]*.62 + c[1]*.38
        c[0, 1] = t.base[1]
    base = c[0]
    h = t.top - base[1]
    axis = PchipInterpolator(c[:, 1]-base[1], c, axis=0)
    radius = PchipInterpolator(c[:, 1]-base[1], t.rad)
    phase, turn = rand(0, TAU, 2)
    if not oak:
        count = rng.integers(5, 9) if palm else rng.integers(4, 7)
        for a in np.arange(count)*TAU/count+phase:
            reach = 1.32 if t.kind == "fir" else 1.0
            t.roots.append((t.row, base + direction(a+rand(-.2, .2))*r*rand(2.1, 3.2)*reach))
    root_angles = [np.arctan2(*(end-base)[[2, 0]]) for _, end in t.roots]
    # Individual gesture: directional lean, counter-curve and a winding flute.
    # Return exactly to the source axis below the first canopy junction.
    bend = rand(.10, .52) if oak else rand(.05, .18)
    if palm:
        bend = rand(.28, .78)
    arc = rand(-.35, .35) if oak else rand(-.10, .10)
    if t.giant:
        bend, arc = .16, .1
    twist = rand(-.95, .95)
    ancient = oak and (t.row["col"][0] < .37 or rand() < .39)
    t.u = 8 if ancient else 0
    t.pitch = rand(2.65, 3.95) if oak else rand(1.5, 2.2)
    if t.kind == "fir":
        t.pitch *= .63
    t.offset = rand(0, 1)
    source = np.array(t.row["col"])
    if palm:
        source = np.array([.575, .395, .245])
    elif oak:
        source = source*.58 + np.array([.45, .31, .225])*.42
    shift = rand(-.037, .037)
    t.tint = source * rand(.92, 1.10) + np.array([shift, shift*.25, -shift*.5])
    damp = 0 if palm else rand(.15, .89)
    if t.giant:
        damp = .78
    stats["lichen" if ancient else "ribbons"] += int(oak)
    near = int(round(t.center[0]))
    # A weathered cut on the trail-facing side of the leaning stream oak.
    trail = t.giant and near == 12
    scar = trail or (oak and not t.giant and rand() < .068)
    if scar:
        stats["axe"] += 1
        bearing = 3.04 if trail else rand(-np.pi, np.pi)
        mark = (1.32 if trail else rand(.94, 1.55)) + float(t.ground(base))-base[1]
        width = min(.27, .48*r)*rand(.84, 1.08)
        tilt = rand(-.91, .91)
        if trail:
            tilt = .84
    else:
        bearing = phase
    sides = 48 if t.giant or scar else 24 if oak or palm else 16
    a = np.linspace(-np.pi, np.pi, sides+1)[None, :] + bearing
    if palm:
        # Uneven frond scars rise slightly off the stem, in rhythm with the paint.
        bands = int(rng.integers(25, 34))
        heights = np.arange(bands*3+1) / (bands*3)*h
    else:
        heights = np.r_[np.array([0, .23, .55, .96, 1.48, 2.15, 2.94])*r,
                        np.linspace(3.72*r, h, 16 if t.giant else 11)]
        if scar:
            heights = np.sort(np.r_[heights[np.abs(heights-mark) > .23],
                                    mark+np.array([-.22, -.11, -.045, 0, .05, .12, .22])])
    y = heights[:, None]
    frac = y/h
    anchors = ease(frac/(.98 if palm else .38 if oak else .28))
    curve = np.sin(np.pi*anchors)
    center = axis(heights)[:, None, :]
    center += (r * curve)[..., None] * (direction(turn)*bend +
              direction(turn+1.57)*arc*np.cos(np.pi*anchors)[..., None]*2)
    alpha = a + twist*ease(frac/.8)
    wind = a + phase + np.sin(frac*10+phase)*.32
    swell = .055*np.cos(2*wind) + .042*np.sin(3*wind+turn) + .031*np.cos(5*wind+turn)
    swell += rand(.026, .082)*np.sin(y/r*1.37+phase)*(1-ease(frac/.46))
    lobes = np.zeros_like(a)
    for angle in root_angles:
        lobes += np.exp((np.cos(a-angle)-1)*17)*rand(.24, .48)
    flare = (lobes+.16)*(1-ease(y/(r*rand(1.85, 3.4))))**1.7
    if palm:
        swell *= .34
        swell += .044*np.cos(TAU*y/h*bands)
        flare *= .68
    thickness = radius(heights)[:, None]*(1+swell+flare)
    cut = None
    if scar:
        x = (a-bearing)*r/width
        z = (y-mark)/.079 - tilt*x
        dent = np.maximum(1-np.abs(z)-.78*x*x, 0)
        thickness -= .062*dent
        cut = np.stack([field(x, thickness.shape), z], axis=-1)
    p = center + direction(alpha)*thickness[..., None]
    p[..., 1] = base[1]+y
    if palm:
        p[..., 1] += np.sin(a*3+phase+y*3)*.022*np.sin(frac*np.pi)
    # Conform the foot to slopes, keep the upper endpoint at its original height.
    floor = t.ground(p[0])
    contact = np.minimum(0, floor-base[1]-.14)
    p[..., 1] += contact*(1-ease(y/(r*2.4)))
    assert abs(p[..., 1].max()-t.top) < 1e-5
    turns = max(1, round(TAU*r/2.9)) if oak else 1
    u = (a-bearing)/TAU * turns + t.u
    v = -y/t.pitch+t.offset if not palm else -y/h*bands/9+.04
    if oak:
        # Break up repeating rows of knots on the larger stems.
        u = u+.035*np.sin(y*1.6+2*a)
        v = v+.093*np.sin(a+phase+y*.46)+.036*np.cos(a*3+phase)
    ao = .74 + .26*ease(y/(r*1.7)) + .42*swell
    moss = damp*(1-ease(y/(r*2.6)))*(.83+.28*np.sin(3*a+phase+y))
    meshes[t.row["path"]].sweep(p, t.tint*ao[..., None], moss, u, v, cut)
    # Evaluate the same unwrapped grain around the root flare. The winding
    # number stays constant across each root even if it straddles the UV seam.
    t.wrap = (bearing, turns, phase, twist, h, center[:, 0], heights)
    if oak and not scar and (t.giant and near == -7 or not t.giant and rand() < .21):
        # Locate the collar directly on the new fluted section, above head height.
        aim = 1.08 if t.giant else rand(-np.pi, np.pi)
        j = np.argmax(np.cos(alpha[0, :-1]-aim))
        level = min(h*.36, (2.72 if t.giant else rand(2.4, 3.7)) + float(t.ground(base))-base[1])
        contact = np.array([np.interp(level, heights, col) for col in p[:, j].T])
        stub(t, meshes[t.row["path"]], contact, np.interp(level, heights, alpha[:, j]), rng)
    for (row, end), angle in zip(t.roots, root_angles):
        root(t, meshes[row["path"]], base, end, angle, rng, damp)

def root(t, mesh, base, end, angle, rng, damp, fork=False):
    # An arched, asymmetric ridge. Open edges extend below the actual terrain.
    stats["forks" if fork else "roots"] += 1
    rand = rng.uniform
    r = t.rad[0]
    axis = end-base
    axis[1] = 0
    length = norm(axis)
    side = direction(angle + np.pi/2)
    size = .43 if fork else .68 if t.kind == "palm" else 1.
    steps = 18 if t.giant else 6 if fork else 9
    f = np.linspace(1, 0, steps+1)[:, None]
    q = np.linspace(-1, 1, 11 if t.giant else 7)[None, :]
    bend = rand(-.37, .37)
    depth = rand(.95, 1.65) if not fork else rand(.34, .52)
    hump = rand(.05, .24)
    bias = rand(0, TAU)
    width = r*size*rand(.40, .60)*(1-.87*f)*(1+.12*np.sin(f*12+bias))
    curve = np.sin(np.pi*f)*(bend + .14*np.cos(f*9+bias))*r*size
    spine = base+f[..., None]*axis+curve[..., None]*side
    p = spine+(q*width)[..., None]*side
    ground = t.ground(p)
    crest = (depth*(1-f)**2.4 + hump*np.sin(f*np.pi)**2 + .12*(1-f))*size*r
    cross = np.maximum(0, 1-q*q)**1.18
    cross *= 1+.16*np.sin(q*3+bias)
    p[..., 1] = ground+(crest+.135)*cross-.135-.13*ease((f-.81)/.19)
    # Smooth local grade changes under the ridge; bury both cheeks and the end.
    p[1:-1, :, 1] += .19*np.diff(p[..., 1], n=2, axis=0)
    if fork:
        # Sink the inner edge into its parent rather than leaving an open lip.
        p[-1, :, 1] = ground[-1]-.06
        p[-2, :, 1] -= .08*cross[0]
    p[:, [0, -1], 1] = ground[:, [0, -1]]-.18
    u = t.u + .11*q + bias/TAU
    v = f*length/t.pitch+t.offset
    if t.kind == "oak" and not fork:
        bearing, turns, phase, twist, h, centers, levels = t.wrap
        y = p[..., 1]-base[1]
        delta = p - np.stack([np.interp(y, levels, col) for col in centers.T], axis=-1)
        along = delta @ direction(angle)
        a = angle + np.arctan2(delta @ side, np.maximum(.72*r, along))
        a -= twist*ease(y/(.8*h))
        # At the shoulder the grain descends vertically, then follows the
        # length of the root, spreading across its taper as it enters the soil.
        u = t.u + turns*(a-bearing)/TAU + .035*np.sin(y*1.6+2*a)
        u += .058*q*ease((along/r-1.05)/1.6)
        v = t.offset - y/t.pitch + .093*np.sin(a+phase+y*.46)+.036*np.cos(a*3+phase)
        v += np.maximum(0, along-r*1.23)/t.pitch
    ao = .62+.31*cross-.09*f
    moss = damp*(.46+.41*f+.26*np.sin(q*3+bias+f*6))
    mesh.sweep(p, t.tint*ao[..., None], moss, u, v, closed=False, small=fork)
    if not fork and t.kind == "oak" and rand() < (.65 if t.giant else .24):
        sign = rng.choice([-1, 1])
        start = spine[steps*2//3, 0].copy()
        new_angle = angle+sign*rand(.41, .87)
        tip = start+direction(new_angle)*rand(.33, .57)*length
        root(t, mesh, start, tip, new_angle, rng, damp, True)


def stub(t, mesh, contact, angle, rng):
    """Short broken bough with a swollen collar, rough lip and recessed end grain."""
    stats["stubs"] += 1
    radius = min(.225, t.rad[0]*rng.uniform(.22, .32))
    forward = direction(angle)
    side = direction(angle+np.pi/2)
    pitch = rng.uniform(.32, .85)
    up = unit(UP-forward*pitch)
    length = rng.uniform(.8, 2.25)
    s = np.array([-1.47, -.37, .08, .52, length, length+.09, length-.06, length-.21, length-.22])
    center = contact+radius*(s[:, None]*forward + (np.maximum(s, -.35)*pitch)[:, None]*UP)
    a = np.linspace(0, TAU, 17)[None, :]
    uneven = .15*np.cos(5*a)+.12*np.sin(3*a)+.07*np.sin(7*a)
    radial = np.array([1.67, 1.53, 1.24, .92, .81, .72, .61, .38, .001])[:, None]
    ring = np.sin(a)[..., None]*up + np.cos(a)[..., None]*side
    p = center[:, None] + (radius*radial*(1+uneven*.5))[..., None]*ring
    p[4:8] += forward*(uneven*.93*radius)[..., None]
    end = np.stack([radial*np.cos(a), radial*np.sin(a)], axis=-1)
    end[:5] = end[4]*1.25
    end[..., 0] += 20
    mesh.sweep(p, t.tint, 0., a/TAU+t.u, -s[:, None]*.15, end, small=True)


def branch(t, mesh, v):
    # The source limbs were three seven-sided rings. Keep all three anchors.
    axis = np.linalg.svd(v-v.mean(0), full_matrices=False)[2][0]
    rings = v[(v @ axis).argsort()].reshape(3, 7, 3)
    c = rings.mean(axis=1)
    radii = norm(rings-c[:, None], axis=2).mean(axis=1)
    if radii[0] < radii[-1]:
        c = c[::-1]
        radii = radii[::-1]
    u = np.linspace(0., 1., 5)
    center = c[0]+(c[-1]-c[0])*u[:, None]+4*(u-u*u)[:, None]*(c[1]-c.mean(axis=0))*1.5
    tangent = unit(np.gradient(center, axis=0))
    side = unit(np.cross(tangent, [0., 0., 1.]))
    axis2 = np.cross(side, tangent)
    a = np.linspace(0, TAU, 9)[None, :]
    d = np.cos(a)[..., None]*side[:, None]+np.sin(a)[..., None]*axis2[:, None]
    radius = np.interp(u, [0, .5, 1], radii)
    p = center[:, None]+(radius[:, None]*(1+.055*np.sin(3*a+u[:, None])))[..., None]*d
    # Keep the highest point of every individual bough exactly in place too.
    p[-1, :, 1] += v[:, 1].max()-p[-1, :, 1].max()
    p[..., 1] = np.minimum(p[..., 1], v[:, 1].max())
    mesh.sweep(p, t.tint*1.04, 0., a/TAU+t.u, t.offset-u[:, None]*norm(c[2]-c[0])/t.pitch)


def sculpt(trees, branches, loose):
    meshes = defaultdict(Mesh)
    sources = defaultdict(list)
    for row in ROWS:
        sources[row["path"]].append(row)
    for t in trees:
        trunk(t, meshes)
    for r, v, t in branches:
        branch(t, meshes[r["path"]], v)
    for r, v, faces in loose:
        meshes[r["path"]].preserve(v, faces, r["col"])
    manifest = []
    for path, mesh in meshes.items():
        rows = sources[path]
        kind = "palm" if path.endswith("OasisPalmWood") else "fir" if "Sapin alpha" in path else "oak"
        file = f"{kind}_{int(rows[0]['id']):03}"
        mesh.write(WORK / (file+".bin"))
        manifest.append(dict(path=path, file=file, kind=kind, count=rows[0]["count"],
                             indices=[r["indices"] for r in rows]))
    (WORK / "wood.json").write_text(json.dumps(manifest, ensure_ascii=False), encoding="utf8")
    print(len(manifest), "meshes", stats)


if __name__ == "__main__":
    main()

