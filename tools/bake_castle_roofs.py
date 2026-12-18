"""Bake periodic courses of cleft slate and fired clay for the castle towers."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

OUT = Path(__file__).resolve().parents[1] / "godot/assets/environment/castle"
ROWS, COLUMNS = 4, 8
H, W = 512, 1024


def ramp(x):
    t = np.clip(x, 0, 1)
    return t * t * (3 - 2 * t)


def bake(name, clay):
    rng = np.random.default_rng(701 + int(clay))

    def noise(cols, rows):
        src = rng.standard_normal((rows, cols), dtype=np.float32)
        return zoom(src, (H / rows, W / cols), order=3, grid_mode=True, mode="grid-wrap")

    def save(channel, pixels):
        data = np.clip(pixels, 0, 255).astype(np.uint8)
        Image.fromarray(data).save(OUT / f"{name}_{channel}.png")

    # Each tile extends behind the course above it. The lower lip follows a
    # shallow arc on terracotta, clipped corners on split slate.
    y, x = np.indices((H, W), dtype=np.float32)
    grain = noise(510, 253) + 0.47 * noise(997, 477)
    stone = noise(36, 29) + 0.54 * noise(88, 77)
    fracture = np.abs(noise(14, 52) + 0.4 * noise(40, 96) + 0.16 * grain)
    x += 0.7 * noise(33, 31) + 0.36 * grain
    y += 0.9 * noise(56, 22) + 0.46 * grain
    if not clay:
        y += 1.1 * noise(115, 57)
    row = np.floor(y / 128).astype(int)
    shifts = rng.uniform(-3, 3, (ROWS, COLUMNS))
    tones = rng.uniform(-1, 1, (ROWS, COLUMNS))
    shades = rng.uniform(-1, 1, (ROWS, COLUMNS))

    def tile(r):
        u = x / 128 + 0.5 * (r % 2)
        idx = (r % ROWS, np.floor(u).astype(int) % COLUMNS)
        lateral = (u % 1 - 0.5) * 2
        cut = 24 * lateral**2 if clay else np.maximum(0, abs(lateral) - 0.53) * 48
        # Course boundaries must meet after the triangle strip changes width.
        joint = r % ROWS == ROWS - 1
        bottom = 128 * (r + 1) - np.where(joint, 1.0 + cut * 0.10, cut - shifts[idx] + 4)
        return lateral, bottom, tones[idx], shades[idx]

    _, bottom, _, _ = tile(row)
    row = row + (y > bottom)
    u, lip, tone, shade = tile(row)
    above = tile(row - 1)[1]
    top = y - above
    side = (1 - abs(u)) * 64
    edge = np.minimum(lip - y, side)
    face = ramp(edge / 5)
    ridge = np.cos(u * np.pi) if clay else 0
    step = ramp(top / 11)
    weather = 0.7 * stone + 0.4 * noise(22, 12)
    fleck = ramp((grain - 1.1) * 1.27)
    value = (1.0 + 0.14 * tone + 0.075 * weather + 0.05 * grain
             - 0.08 * fleck - 0.04 * fracture + 0.045 * ridge)
    # Narrow contact shadow under each overlapping course and a worn lip.
    value *= (0.44 + 0.56 * face) * (0.44 + 0.56 * ramp(top / 24))
    value += 0.1 * ramp(1 - abs(edge - 6) / 5) * step
    base = [114, 65, 46] if clay else [49, 72, 86]
    hue = [9, 8, 4] if clay else [-4, 4, 10]
    save("albedo", np.stack([(b + h * shade) * value for b, h in zip(base, hue)], axis=2))
    relief = (4.3 * face + 3.5 * ramp(edge / 12) + 1.5 * tone + 0.36 * weather
              - (0.19 if clay else 0.74) * fracture + 0.23 * grain + 6.0 * ridge)
    relief += top * 0.042
    height = gaussian_filter(relief, 1.06, mode="wrap")
    du = 0.5 * (np.roll(height, 1, 1) - np.roll(height, -1, 1))
    dv = 0.67 * (np.roll(height, -1, 0) - np.roll(height, 1, 0))
    strength = 127.5 / np.sqrt(1 + du**2 + dv**2)
    save("normal", 127.5 + np.stack([du * strength, dv * strength, strength], axis=2))
    rough = (176 if clay else 146) + 17 * shade - 12 * tone + 11 * weather + 9 * grain
    save("roughness", rough + 58 * (1 - face * step) + 15 * fleck)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    bake("slate", False)
    bake("terracotta", True)
