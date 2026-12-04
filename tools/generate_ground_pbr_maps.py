"""Non-destructive multi-scale PBR relief generator for ground textures.

Reads existing albedo textures (never modifies or overwrites them) and writes
derived maps into a `derived/` subfolder alongside each texture:
  - <stem>_height.png : grayscale multi-scale height / bump map (1024x1024)
  - <stem>_normal.png : OpenGL Y+ tangent-space normal map (1024x1024, RGB)
  - <stem>_relief.png : shader-ready packed RGBA8 map (1024x1024):
        R = OpenGL normal X (0..1)
        G = OpenGL normal Y (0..1)
        B = normalized height (0..1)
        A = cavity ambient occlusion (0..1)

Usage:
  python tools/generate_ground_pbr_maps.py
"""

from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parent.parent
ENV_DIR = ROOT / "godot" / "assets" / "environment"
TARGET_SIZE = 1024


@dataclass(frozen=True)
class MaterialProfile:
    rel_path: str
    # De-lighting sigma (removes large-scale illumination drift while keeping structure)
    delight_sigma: float
    # Multi-scale band weights: (sigma_small, weight), ...
    height_bands: tuple[tuple[float, float], ...]
    # Multi-scale Scharr normal strengths: (blur_sigma, slope_gain)
    normal_scales: tuple[tuple[float, float], ...]
    # Cavity AO parameters
    ao_radius_small: float
    ao_radius_large: float
    ao_strength: float
    # Invert luminance if dark regions are actually raised? (False for all natural crevices)
    invert_height: bool = False
    # Optional green/detail bias for grass foliage
    foliage_mode: bool = False


PROFILES: tuple[MaterialProfile, ...] = (
    # Grass: macro tuft clumps + crisp individual blades/clover leaves that survive mipmapping
    MaterialProfile(
        rel_path="grass_ground_hybrid/meadow_clover_v1.png",
        delight_sigma=56.0,
        height_bands=((0.6, 0.22), (2.2, 0.30), (6.5, 0.28), (16.0, 0.20)),
        normal_scales=((0.0, 4.2), (1.6, 5.2), (5.0, 5.5), (13.0, 4.2)),
        ao_radius_small=3.0,
        ao_radius_large=16.0,
        ao_strength=0.90,
        foliage_mode=True,
    ),
    MaterialProfile(
        rel_path="grass_ground_hybrid/meadow_fine_v1.png",
        delight_sigma=56.0,
        height_bands=((0.5, 0.25), (2.0, 0.30), (6.0, 0.27), (15.0, 0.18)),
        normal_scales=((0.0, 4.0), (1.5, 5.0), (4.8, 5.2), (12.0, 3.8)),
        ao_radius_small=2.8,
        ao_radius_large=15.0,
        ao_strength=0.88,
        foliage_mode=True,
    ),
    # Granite: bold fractured slabs + deep angular crevices + crisp mineral grit
    MaterialProfile(
        rel_path="mountain_ground/granite_v1.png",
        delight_sigma=84.0,
        height_bands=((0.8, 0.14), (3.0, 0.26), (10.0, 0.34), (28.0, 0.26)),
        normal_scales=((0.0, 5.0), (2.2, 8.5), (8.0, 11.0), (20.0, 8.5)),
        ao_radius_small=4.0,
        ao_radius_large=26.0,
        ao_strength=0.98,
    ),
    # Schist: sharp stepped rock plates and deep scree hollows
    MaterialProfile(
        rel_path="mountain_ground/schist_v1.png",
        delight_sigma=84.0,
        height_bands=((0.8, 0.16), (3.0, 0.26), (10.0, 0.32), (26.0, 0.26)),
        normal_scales=((0.0, 5.4), (2.2, 9.2), (8.0, 12.0), (20.0, 9.0)),
        ao_radius_small=4.0,
        ao_radius_large=26.0,
        ao_strength=1.00,
    ),
    # Snow: bold sculpted wind-drifts with crisp sunlit ridges
    MaterialProfile(
        rel_path="mountain_ground/snow_v1.png",
        delight_sigma=86.0,
        height_bands=((1.2, 0.10), (4.5, 0.26), (14.0, 0.38), (34.0, 0.26)),
        normal_scales=((0.6, 2.2), (3.8, 7.5), (12.0, 12.0), (26.0, 9.5)),
        ao_radius_small=5.0,
        ao_radius_large=28.0,
        ao_strength=0.62,
    ),
    # Desert sand: keep silky wind ripples + crisp quartz micro-grain
    MaterialProfile(
        rel_path="desert_ground/desert_sand_v1.png",
        delight_sigma=78.0,
        height_bands=((0.8, 0.14), (3.5, 0.28), (11.0, 0.36), (26.0, 0.22)),
        normal_scales=((0.4, 2.2), (2.8, 5.2), (9.5, 8.2), (22.0, 6.2)),
        ao_radius_small=4.0,
        ao_radius_large=22.0,
        ao_strength=0.58,
    ),
    # Desert rock: bold arid sandstone strata & sandy cracks
    MaterialProfile(
        rel_path="desert_ground/desert_rock_v1.png",
        delight_sigma=84.0,
        height_bands=((0.8, 0.15), (3.0, 0.27), (10.0, 0.34), (26.0, 0.24)),
        normal_scales=((0.0, 5.0), (2.2, 8.5), (8.0, 11.0), (20.0, 8.5)),
        ao_radius_small=4.0,
        ao_radius_large=24.0,
        ao_strength=0.95,
    ),
    # Forest tree bark: deep longitudinal fissures + rough layered bark plates
    MaterialProfile(
        rel_path="bark/bark_forest_v1.png",
        delight_sigma=76.0,
        height_bands=((0.7, 0.16), (2.5, 0.28), (8.5, 0.34), (22.0, 0.22)),
        normal_scales=((0.0, 5.2), (2.0, 9.0), (7.5, 11.5), (18.0, 8.5)),
        ao_radius_small=3.5,
        ao_radius_large=22.0,
        ao_strength=1.00,
    ),
)


def scharr_derivatives(field: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Periodic (wrap-around) Scharr gradient along +u (col) and +v (row)."""
    p = np.pad(field, 1, mode="wrap")
    # Scharr kernel: [-3, 0, 3; -10, 0, 10; -3, 0, 3] / 32
    du = (
        3.0 * (p[:-2, 2:] - p[:-2, :-2])
        + 10.0 * (p[1:-1, 2:] - p[1:-1, :-2])
        + 3.0 * (p[2:, 2:] - p[2:, :-2])
    ) / 32.0
    dv = (
        3.0 * (p[2:, :-2] - p[:-2, :-2])
        + 10.0 * (p[2:, 1:-1] - p[:-2, 1:-1])
        + 3.0 * (p[2:, 2:] - p[:-2, 2:])
    ) / 32.0
    return du, dv


def robust_normalize(arr: np.ndarray, low_pct: float = 1.5, high_pct: float = 98.5) -> np.ndarray:
    lo = float(np.percentile(arr, low_pct))
    hi = float(np.percentile(arr, high_pct))
    span = max(hi - lo, 1e-5)
    return np.clip((arr - lo) / span, 0.0, 1.0)


def build_height(rgb: np.ndarray, profile: MaterialProfile) -> np.ndarray:
    # Linearize sRGB approximately before extracting luminance
    lin = np.power(np.clip(rgb, 0.0, 1.0), 2.2)
    if profile.foliage_mode:
        # Sunlit leaf tops are brighter and slightly warmer/greener than deep turf shadows
        base = 0.28 * lin[..., 0] + 0.62 * lin[..., 1] + 0.10 * lin[..., 2]
    else:
        base = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]

    if profile.invert_height:
        base = 1.0 - base

    # De-light: subtract very low-frequency illumination drift using periodic Gaussian
    low_freq = gaussian_filter(base, sigma=profile.delight_sigma, mode="wrap")
    delighted = base - low_freq

    # Multi-scale reconstruction preserves both broad slabs/ripples and crisp crevices
    height = np.zeros_like(delighted, dtype=np.float32)
    weight_sum = 0.0
    for sigma, w in profile.height_bands:
        band = gaussian_filter(delighted, sigma=sigma, mode="wrap") if sigma > 0.0 else delighted
        # Normalize each band's std so no single scale dominates unpredictably
        std = float(np.std(band))
        if std > 1e-6:
            band = band / std
        height += band * w
        weight_sum += w
    height /= max(weight_sum, 1e-6)
    return robust_normalize(height, 1.5, 98.5).astype(np.float32)


def build_normal(height: np.ndarray, profile: MaterialProfile) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Compute multi-scale OpenGL Y+ normal map (nx, ny_gl, nz)."""
    du_total = np.zeros_like(height, dtype=np.float32)
    dv_total = np.zeros_like(height, dtype=np.float32)

    for sigma, gain in profile.normal_scales:
        h_s = gaussian_filter(height, sigma=sigma, mode="wrap") if sigma > 0.0 else height
        du, dv = scharr_derivatives(h_s)
        du_total += du * gain
        dv_total += dv * gain

    # OpenGL tangent space: +X right (+u), +Y up (-v), +Z out
    nx = -du_total
    ny_gl = dv_total
    nz = np.ones_like(height, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny_gl * ny_gl + nz * nz + 1e-8)
    return nx * inv_len, ny_gl * inv_len, nz * inv_len


def build_ao(height: np.ndarray, profile: MaterialProfile) -> np.ndarray:
    """Estimate crevice ambient occlusion from local concavity at two scales."""
    local_small = gaussian_filter(height, sigma=profile.ao_radius_small, mode="wrap")
    local_large = gaussian_filter(height, sigma=profile.ao_radius_large, mode="wrap")

    # Crevices lie below their surrounding neighborhood
    cavity_small = np.clip(local_small - height, 0.0, 1.0)
    cavity_large = np.clip(local_large - height, 0.0, 1.0)
    cavity = cavity_small * 1.8 + cavity_large * 1.4
    # Also gently darken the deepest global valleys
    valley = np.clip(0.45 - height, 0.0, 0.45) * 0.65

    ao = 1.0 - np.clip((cavity + valley) * profile.ao_strength, 0.0, 0.82)
    return np.clip(ao, 0.18, 1.0).astype(np.float32)


def process_profile(profile: MaterialProfile) -> bool:
    src = ENV_DIR / profile.rel_path
    if not src.exists():
        print(f"[SKIP] Missing source: {src}")
        return False

    derived_dir = src.parent / "derived"
    derived_dir.mkdir(parents=True, exist_ok=True)
    stem = src.stem

    img = Image.open(src).convert("RGB")
    if img.size != (TARGET_SIZE, TARGET_SIZE):
        img = img.resize((TARGET_SIZE, TARGET_SIZE), Image.Resampling.LANCZOS)
    rgb = np.asarray(img, dtype=np.float32) / 255.0

    height = build_height(rgb, profile)
    nx, ny_gl, nz = build_normal(height, profile)
    ao = build_ao(height, profile)

    # 1. Grayscale height / bump map
    h_u8 = np.clip(np.round(height * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(h_u8).save(derived_dir / f"{stem}_height.png", optimize=True)

    # 2. Standard OpenGL Y+ normal map (RGB)
    n_rgb = np.stack(
        [
            np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255),
            np.clip(np.round((ny_gl * 0.5 + 0.5) * 255.0), 0, 255),
            np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 0, 255),
        ],
        axis=-1,
    ).astype(np.uint8)
    Image.fromarray(n_rgb).save(derived_dir / f"{stem}_normal.png", optimize=True)

    # 3. Packed shader relief map (RGBA: R=nx, G=ny_gl, B=height, A=ao)
    ao_u8 = np.clip(np.round(ao * 255.0), 0, 255).astype(np.uint8)
    relief_rgba = np.stack([n_rgb[..., 0], n_rgb[..., 1], h_u8, ao_u8], axis=-1)
    Image.fromarray(relief_rgba).save(derived_dir / f"{stem}_relief.png", optimize=True)

    print(
        f"[OK] {profile.rel_path} -> derived/{stem}_{{height,normal,relief}}.png "
        f"(nz_min={float(nz.min()):.3f}, ao_mean={float(ao.mean()):.3f})"
    )
    return True


def main() -> None:
    generated = 0
    for prof in PROFILES:
        if process_profile(prof):
            generated += 1
    print(f"Done: processed {generated}/{len(PROFILES)} ground materials.")


if __name__ == "__main__":
    main()
