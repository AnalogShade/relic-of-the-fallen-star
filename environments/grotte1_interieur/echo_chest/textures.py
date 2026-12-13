"""Generate the shared chest atlas. Run with Python, NumPy, SciPy and Pillow."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[3] / "godot/assets/environment/world"
rng = np.random.default_rng(724)
atlas = {name: Image.new("RGB", (2048, 2048)) for name in ("albedo", "normal", "orm")}


def noise(x, y, sx, sy=None):
    sy = sy or sx
    grid = rng.normal(size=(int(y.max() / sy) + 8, int(x.max() / sx) + 8)).astype("f")
    return map_coordinates(grid, (y / sy + 3, x / sx + 3), order=3, mode="reflect")


def clamp(t):
    return np.clip(t, 0, 1)


def blend(a, b, t):
    return a + (np.array(b) - a) * clamp(t)[..., None]


def patch(u, v, rgb, height, rough, metallic, ao):
    dy, dx = np.gradient(height)
    n = np.stack((-dx, dy, np.ones_like(dx)), axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    orm = np.stack(np.broadcast_arrays(ao, rough, metallic), axis=2)
    for key, data in (("albedo", rgb), ("normal", 127.5 * (n + 1)), ("orm", 255 * orm)):
        atlas[key].paste(Image.fromarray(np.clip(data, 0, 255).astype("uint8")), (u, v))


def walnut():
    y, x = np.indices((1024, 2048), dtype="f")
    wave = noise(x, y, 270, 95) * 10 + noise(x, y, 75, 25) * 1.6
    t = y + wave
    knots = np.zeros_like(y)
    for i in range(16):
        cx, cy = rng.uniform(0, 2048), rng.uniform(0, 1024)
        d = np.hypot((x - cx) * 0.36, y - cy)
        t += (y - cy) * 1.45 * np.exp(-d * d / 1350)
        knots += np.exp(-d * d / 160) * (1 + 0.32 * np.sin(0.9 * d))
    t += noise(x, t, 28, 8) * 0.5
    rings = np.sin(t * 0.35 + noise(x, t, 190, 41) * 1.9) * 0.5 + 0.5
    grain = noise(x, t, 110, 4.5)
    pores = clamp((noise(x, t, 16, 1.2) - 0.84) * 1.3)
    fine = noise(x, t, 26, 1.65)
    split = clamp((noise(x, t, 100, 1.5) - 1.38) * 2)
    dust = noise(x, y, 4)
    light = 0.48 + 0.12 * grain + 0.09 * fine - 0.19 * rings**4 - 0.18 * pores - 0.5 * knots - 0.6 * split
    light += 0.12 * noise(x, y, 310, 55) + 0.042 * dust + 0.032 * noise(x, y, 1)
    rgb = blend(np.array([72, 32, 23]), [189, 111, 60], light)
    h = 0.23 * grain + 0.065 * fine - 0.25 * pores - 0.54 * split - 0.20 * rings**4 + 0.035 * dust
    patch(
        0,
        0,
        rgb,
        h * 0.65,
        0.62 + 0.09 * grain + 0.1 * pores + 0.13 * split,
        0,
        1 - 0.28 * split - 0.14 * pores,
    )


def forged(bronze):
    size = (1024 if bronze else 512, 1024)
    y, x = np.indices(size, dtype="f")
    hammer = noise(x, y, 13)
    etch = noise(x, y, 3)
    fine = noise(x, y, 1.25)
    stains = 0.62 * noise(x, y, 60) + 0.34 * hammer + 0.23 * etch + 0.14 * fine
    pits = clamp((fine + 0.43 * etch - 1.52) * 1.6)
    oxide = clamp((stains - 0.59) * 2.2)
    img = Image.new("L", size[::-1])
    draw = ImageDraw.Draw(img)
    for i in range(650):
        a, b = rng.uniform(0, 1024), rng.uniform(0, size[0])
        draw.line((a, b, a + rng.normal() * 26, b + rng.normal() * 16), int(rng.uniform(50, 245)))
    cuts = gaussian_filter(np.asarray(img) / 255.0, 0.58)
    tint = 0.55 - 0.24 * stains + 0.06 * fine - 0.22 * pits + 0.38 * cuts
    if bronze:
        rgb = blend(np.array([166, 81, 31]), [255, 218, 125], tint)
        rgb = blend(rgb, [54, 107, 93], oxide * 0.8)
    else:
        rgb = blend(np.array([19, 23, 37]), [105, 123, 136], tint)
        rgb = blend(rgb, [96, 55, 39], oxide * 0.65)
    h = 0.37 * hammer + 0.10 * etch + 0.048 * fine - 0.32 * pits - 0.3 * cuts
    patch(
        0 if bronze else 1024,
        1024,
        rgb,
        h,
        0.37 + 0.07 * stains + 0.065 * etch + 0.29 * oxide - 0.14 * cuts,
        0.54 - 0.36 * oxide,
        1 - 0.23 * pits - 0.15 * oxide,
    )


def lining():
    y, x = np.indices((512, 1024), dtype="f")
    d = np.minimum(abs(np.sin((x + y) * np.pi / 126)), abs(np.sin((x - y) * np.pi / 126)))
    seam = np.exp(-d * 15)
    nap = noise(x, y, 1.2)
    rgb = blend(np.array([13, 18, 35]), [59, 104, 116], 0.45 + 0.28 * d - 0.39 * seam + 0.08 * nap)
    patch(1024, 1536, rgb, 3.8 * d - 0.75 * seam + 0.07 * nap, 0.86 + 0.06 * nap, 0, 1 - 0.36 * seam)


walnut()
forged(True)
forged(False)
lining()
for name, img in atlas.items():
    img.save(OUT / f"echo_chest_{name}.png")


# Crystal inclusions and branching fractures. Top half is the exposed core.


y, x = np.indices((1024, 1024), dtype="f")
warp = noise(x, y, 60) * 8 + noise(x, y, 14) * 1.7 + noise(x, y, 3) * 0.46
coords = np.stack((x + warp, (y + warp * 0.48) * 0.65), axis=-1)
fracture = np.zeros_like(x)
for count, width, amount in ((90, 2.3, 1), (390, 1, 0.53)):
    seeds = rng.uniform((-40, -40), (1060, 710), size=(count, 2))
    distances, indices = cKDTree(seeds).query(coords, k=2)
    vein = np.exp(-(distances[:, :, 1] - distances[:, :, 0]) / width)
    fracture += amount * vein * clamp(0.58 + 0.42 * noise(x, y, 46))
cloud = (
    0.48 + 0.18 * noise(x, y, 90) + 0.13 * noise(x, y, 32) + 0.074 * noise(x, y, 9) + 0.05 * noise(x, y, 3)
)
spark = clamp((noise(x, y, 1.5) - 1.95) * 2)
intensity = clamp(cloud + fracture * 0.93 + spark)
core = blend(np.array([1, 51, 104]), [61, 255, 216], intensity)
core = blend(core, [235, 255, 249], clamp((intensity - 0.68) * 2.9))
shell = blend(np.array([18, 13, 47]), [152, 102, 197], cloud * 0.88)
shell = blend(shell, [254, 195, 113], clamp(fracture * 1.3 + spark * 0.68))
atlas = {name: Image.new("RGB", (1024, 1024)) for name in atlas}
h = 0.18 * cloud - 0.34 * fracture
patch(0, 0, np.where((y < 512)[..., None], core, shell), h, 0.21 + 0.12 * cloud + 0.18 * fracture, 0.28, 1)
for name, img in atlas.items():
    img.save(OUT / f"first_echo_{name}.png")
