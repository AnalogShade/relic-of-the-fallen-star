"""Build full Diablo IV-inspired 1024x1024 PBR texture sets for the Evil Forest
(Forêt Maléfique) from generated base albedo maps.

Outputs (saved to both environments/VEGETATION FORET MALÉFIQUE/textures/
and godot/assets/environment/vegetation_corrompue/textures/):
  - corrupt_bark_dark_{albedo,normal,roughness}.png
  - corrupt_bark_ash_{albedo,normal,roughness}.png
  - corrupt_wood_heart_{albedo,normal,roughness}.png
  - corrupt_rock_dark_{albedo,normal,roughness}.png
  - corrupt_rock_ember_{albedo,normal,roughness,emission}.png
  - corrupt_leaves_litter_{albedo,normal,roughness}.png
  - corrupt_leaves_atlas_{albedo,normal,roughness}.png  (RGBA alpha cutout with edge bleed)
  - corrupt_ground_soil_{albedo,normal,roughness,relief}.png
  - corrupt_ground_leaves_{albedo,normal,roughness,relief}.png  (dead leaves litter ground layer)
"""

from __future__ import annotations

import glob
import os
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter

ROOT = Path(__file__).resolve().parent.parent
ARTIFACT_DIR = Path(r"C:\Users\Utilisateur\.gemini\antigravity\brain\9b8efffd-5dd2-4b12-b99b-1d6687915646")
OUT_DIRS = [
    ROOT / "environments" / "VEGETATION FORET MALÉFIQUE" / "textures",
    ROOT / "godot" / "assets" / "environment" / "vegetation_corrompue" / "textures",
]
TARGET_SIZE = 1024


def find_latest(pattern: str) -> Path:
    matches = sorted(ARTIFACT_DIR.glob(pattern), key=lambda p: p.stat().st_mtime, reverse=True)
    if not matches:
        raise FileNotFoundError(f"No file matching {pattern} in {ARTIFACT_DIR}")
    return matches[0]


def load_rgb(path: Path, size: int = TARGET_SIZE) -> np.ndarray:
    img = Image.open(path).convert("RGB")
    if img.size != (size, size):
        img = img.resize((size, size), Image.Resampling.LANCZOS)
    return np.asarray(img, dtype=np.float32) / 255.0


def make_seamless(rgb: np.ndarray, border_frac: float = 0.14) -> np.ndarray:
    """Blend opposite edges cleanly using an offset-shift diamond mask so the
    resulting texture tiles seamlessly without losing center sharpness."""
    h, w, _ = rgb.shape
    rolled = np.roll(np.roll(rgb, h // 2, axis=0), w // 2, axis=1)
    y = np.linspace(0.0, 1.0, h, endpoint=False)[:, None]
    x = np.linspace(0.0, 1.0, w, endpoint=False)[None, :]
    # Distance to nearest border in [0, 0.5]
    dy = np.minimum(y, 1.0 - y)
    dx = np.minimum(x, 1.0 - x)
    # Smooth ramp near edges
    wy = np.clip(dy / border_frac, 0.0, 1.0)
    wx = np.clip(dx / border_frac, 0.0, 1.0)
    wy = wy * wy * (3.0 - 2.0 * wy)
    wx = wx * wx * (3.0 - 2.0 * wx)
    # Weight 1 in interior, 0 on border -> pull from shifted copy near border
    keep = (wx * wy)[:, :, None]
    out = rgb * keep + rolled * (1.0 - keep)
    return np.clip(out, 0.0, 1.0)


def scharr_derivatives(field: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    p = np.pad(field, 1, mode="wrap")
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


def robust_norm(arr: np.ndarray, lo_p: float = 1.5, hi_p: float = 98.5) -> np.ndarray:
    lo = float(np.percentile(arr, lo_p))
    hi = float(np.percentile(arr, hi_p))
    return np.clip((arr - lo) / max(hi - lo, 1e-5), 0.0, 1.0)


def derive_pbr(
    rgb: np.ndarray,
    delight_sigma: float = 72.0,
    height_bands: tuple[tuple[float, float], ...] = ((0.7, 0.16), (2.4, 0.28), (8.0, 0.34), (22.0, 0.22)),
    normal_scales: tuple[tuple[float, float], ...] = ((0.0, 4.8), (1.8, 8.2), (6.5, 10.5), (18.0, 7.5)),
    rough_range: tuple[float, float] = (0.76, 0.96),
    ao_strength: float = 0.92,
    height_override: np.ndarray | None = None,
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Return (normal_rgb, roughness_gray, height_gray, relief_rgba) in float32 [0,1]."""
    if height_override is not None:
        height = np.clip(height_override, 0.0, 1.0)
    else:
        luma = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
        base_illum = gaussian_filter(luma, sigma=delight_sigma, mode="wrap")
        delit = luma - base_illum * 0.78
        acc = np.zeros_like(delit)
        wsum = 0.0
        for sigma, w in height_bands:
            band = gaussian_filter(delit, sigma=sigma, mode="wrap") if sigma > 0.0 else delit
            acc += band * w
            wsum += w
        height = robust_norm(acc / max(wsum, 1e-5))

    nx_acc = np.zeros_like(height)
    ny_acc = np.zeros_like(height)
    for sigma, gain in normal_scales:
        f = gaussian_filter(height, sigma=sigma, mode="wrap") if sigma > 0.0 else height
        du, dv = scharr_derivatives(f)
        nx_acc += -du * gain
        ny_acc += dv * gain  # OpenGL Y+ normal

    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx_acc * nx_acc + ny_acc * ny_acc + nz * nz + 1e-8)
    nx = nx_acc * inv_len
    ny = ny_acc * inv_len
    nz = nz * inv_len
    normal_rgb = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], axis=-1)

    # Cavity AO: crevices below local neighborhood are darker
    small_env = gaussian_filter(height, sigma=3.5, mode="wrap")
    large_env = gaussian_filter(height, sigma=22.0, mode="wrap")
    cav = np.clip((small_env - height) * 1.8 + (large_env - height) * 1.1, 0.0, 1.0)
    ao = np.clip(1.0 - cav * ao_strength, 0.18, 1.0)

    # Roughness: deep crevices are rougher/matter, raised plates slightly smoother
    r_lo, r_hi = rough_range
    micro = gaussian_filter(height, sigma=1.2, mode="wrap") - gaussian_filter(height, sigma=6.0, mode="wrap")
    rough = np.clip(r_hi - (height * 0.72 + ao * 0.28) * (r_hi - r_lo) - micro * 0.14, 0.08, 0.99)

    relief_rgba = np.stack([normal_rgb[:, :, 0], normal_rgb[:, :, 1], height, ao], axis=-1)
    return normal_rgb, rough, height, relief_rgba


def save_image(arr: np.ndarray, filename: str) -> None:
    if arr.ndim == 2:
        data = np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
        im = Image.fromarray(data, mode="L")
    elif arr.shape[2] == 3:
        data = np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
        im = Image.fromarray(data, mode="RGB")
    elif arr.shape[2] == 4:
        data = np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
        im = Image.fromarray(data, mode="RGBA")
    else:
        raise ValueError(f"Unexpected shape {arr.shape}")

    for d in OUT_DIRS:
        d.mkdir(parents=True, exist_ok=True)
        im.save(d / filename, optimize=True)
    print(f"  Saved {filename} ({im.size[0]}x{im.size[1]} {im.mode})")


def process_standard(name: str, src_path: Path, **kwargs) -> np.ndarray:
    print(f"[{name}] from {src_path.name}")
    rgb = load_rgb(src_path)
    rgb = make_seamless(rgb, border_frac=0.12)
    darken = kwargs.pop("darken", 1.0)
    sat_scale = kwargs.pop("sat_scale", 1.0)
    write_relief = kwargs.pop("write_relief", False)
    if sat_scale != 1.0:
        l = (0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2])[:, :, None]
        rgb = np.clip(l + (rgb - l) * sat_scale, 0.0, 1.0)
    if darken != 1.0:
        rgb = np.clip(rgb * darken, 0.0, 1.0)
    normal_rgb, rough, _, relief_rgba = derive_pbr(rgb, **kwargs)
    save_image(rgb, f"{name}_albedo.png")
    save_image(normal_rgb, f"{name}_normal.png")
    save_image(rough, f"{name}_roughness.png")
    if write_relief:
        save_image(relief_rgba, f"{name}_relief.png")
    return rgb


def process_ember_rock(src_path: Path, dark_rock_rgb: np.ndarray) -> None:
    """Build volcanic basalt with glowing orange-red ember fissures + soft glow halo."""
    print(f"[corrupt_rock_ember] from {src_path.name}")
    raw = load_rgb(src_path)
    raw = make_seamless(raw, border_frac=0.14)

    r, g, b = raw[:, :, 0], raw[:, :, 1], raw[:, :, 2]
    # Detect hot ember fissures (warm red-orange pixels significantly warmer than neutral basalt)
    warmth = np.clip((r - b * 1.15) * 2.2 + np.maximum(0.0, r - g) * 0.9, 0.0, 1.5)
    hot_core = np.clip((r * 0.65 + g * 0.35 - 0.38) * 2.4, 0.0, 1.0) * np.clip(warmth * 1.6, 0.0, 1.0)
    ember_mask = np.clip((warmth - 0.18) / 0.55, 0.0, 1.0)
    ember_mask = np.power(ember_mask, 1.15)

    # Soft radiant glow spilling slightly onto the immediate dark basalt rims
    glow_near = gaussian_filter(ember_mask, sigma=3.5, mode="wrap")
    glow_wide = gaussian_filter(ember_mask, sigma=14.0, mode="wrap")

    # Emission map: intense incandescent orange-yellow core + fiery orange-red halo around cracks
    em_r = np.clip(ember_mask * 1.35 + glow_near * 0.70 + glow_wide * 0.24, 0.0, 1.0)
    em_g = np.clip(hot_core * 0.92 + ember_mask * 0.42 + glow_near * 0.22 + glow_wide * 0.06, 0.0, 1.0)
    em_b = np.clip(hot_core * 0.24 + ember_mask * 0.05 + glow_near * 0.02, 0.0, 1.0)
    emission_rgb = np.stack([em_r, em_g, em_b], axis=-1)

    # Albedo: keep stone plates deeply dark charred volcanic basalt, cracks scorched/fiery
    stone_luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
    dark_stone = np.clip(raw * 0.72, 0.0, 1.0)
    # Blend in scorched black soot right next to the cracks
    soot_ring = np.clip(glow_near * 1.6 - ember_mask * 1.1, 0.0, 1.0)[:, :, None]
    albedo = dark_stone * (1.0 - soot_ring * 0.45)
    # Keep ember cracks richly colored in albedo too for daytime readability
    ember_col = np.stack([
        np.clip(0.88 + hot_core * 0.12, 0.0, 1.0),
        np.clip(0.28 + hot_core * 0.44, 0.0, 1.0),
        np.clip(0.05 + hot_core * 0.12, 0.0, 1.0),
    ], axis=-1)
    albedo = np.clip(albedo * (1.0 - ember_mask[:, :, None] * 0.75) + ember_col * (ember_mask[:, :, None] * 0.85), 0.0, 1.0)

    # Height: basalt plates are high, ember fissures are deeply recessed cracks!
    plate_luma = np.where(ember_mask > 0.22, np.minimum(stone_luma, 0.08), stone_luma)
    base_illum = gaussian_filter(plate_luma, sigma=72.0, mode="wrap")
    delit = plate_luma - base_illum * 0.72
    h_acc = (
        gaussian_filter(delit, sigma=0.8, mode="wrap") * 0.16
        + gaussian_filter(delit, sigma=2.6, mode="wrap") * 0.28
        + gaussian_filter(delit, sigma=8.5, mode="wrap") * 0.34
        + gaussian_filter(delit, sigma=22.0, mode="wrap") * 0.22
    )
    height = robust_norm(h_acc)
    # Carve cracks deeply downward into the height field
    height = np.clip(height * (1.0 - ember_mask * 0.88) - glow_near * 0.14, 0.0, 1.0)

    normal_rgb, rough, _, _ = derive_pbr(
        albedo,
        height_override=height,
        normal_scales=((0.0, 5.2), (2.0, 9.2), (7.0, 12.0), (18.0, 8.5)),
        rough_range=(0.66, 0.95),
        ao_strength=0.96,
    )
    # Molten ember cracks slightly glossier than matte charred soot
    rough = np.clip(rough * (1.0 - ember_mask * 0.45) + 0.30 * ember_mask, 0.18, 0.98)

    save_image(albedo, "corrupt_rock_ember_albedo.png")
    save_image(normal_rgb, "corrupt_rock_ember_normal.png")
    save_image(rough, "corrupt_rock_ember_roughness.png")
    save_image(emission_rgb, "corrupt_rock_ember_emission.png")


def process_leaf_atlas(src_path: Path) -> None:
    """Extract clean alpha-cutout RGBA atlas of individual dead leaves & twigs
    with mipmap-safe color dilation, plus matching normal & roughness maps."""
    print(f"[corrupt_leaves_atlas] from {src_path.name}")
    rgb = load_rgb(src_path)
    # Pure black background -> extract crisp leaf foreground mask
    max_ch = np.max(rgb, axis=-1)
    luma = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
    # Threshold softly above black floor (0.045..0.11)
    alpha = np.clip((np.maximum(max_ch, luma * 1.15) - 0.055) / 0.065, 0.0, 1.0)
    # Clean tiny background speckles
    fg = alpha > 0.35
    alpha = np.where(binary_dilation(fg, iterations=1), alpha, 0.0)
    alpha = gaussian_filter(alpha, sigma=0.55)
    alpha = np.clip((alpha - 0.12) / 0.78, 0.0, 1.0)

    # Color dilation (edge bleed) into transparent area so bilinear filtering / mipmaps never fringe black
    solid = alpha > 0.55
    _, nearest_idx = distance_transform_edt(~solid, return_indices=True)
    bleed_rgb = rgb[nearest_idx[0], nearest_idx[1]]
    final_rgb = np.where(solid[:, :, None], rgb, bleed_rgb)
    # Slightly deepen tones to fit Diablo IV dark-fantasy palette
    final_rgb = np.clip(final_rgb * 0.88, 0.0, 1.0)

    rgba = np.concatenate([final_rgb, alpha[:, :, None]], axis=-1)
    normal_rgb, rough, _, _ = derive_pbr(
        final_rgb,
        delight_sigma=40.0,
        height_bands=((0.5, 0.28), (1.8, 0.36), (5.5, 0.24), (14.0, 0.12)),
        normal_scales=((0.0, 4.6), (1.4, 6.2), (4.5, 5.0)),
        rough_range=(0.72, 0.94),
        ao_strength=0.65,
    )
    save_image(rgba, "corrupt_leaves_atlas_albedo.png")
    save_image(normal_rgb, "corrupt_leaves_atlas_normal.png")
    save_image(rough, "corrupt_leaves_atlas_roughness.png")


def main() -> None:
    bark_dark = find_latest("charred_dead_tree_bark_albedo_*.jpg")
    bark_ash = find_latest("petrified_dead_tree_bark_albedo_*.jpg")
    wood_heart = find_latest("splintered_dead_heartwood_albedo_*.jpg")
    rock_dark = find_latest("volcanic_basalt_albedo_*.jpg")
    rock_ember = find_latest("*ember*.*")
    ground_soil = find_latest("corrupted_forest_floor_albedo_*.jpg")
    leaves_litter = find_latest("dead_autumn_leaves_albedo_*.jpg")
    leaves_atlas = find_latest("fallen_leaves_atlas_*.jpg")

    process_standard(
        "corrupt_bark_dark",
        bark_dark,
        delight_sigma=68.0,
        normal_scales=((0.0, 5.5), (2.0, 9.5), (7.0, 12.0), (18.0, 8.5)),
        rough_range=(0.78, 0.96),
        darken=0.92,
    )
    process_standard(
        "corrupt_bark_ash",
        bark_ash,
        delight_sigma=68.0,
        normal_scales=((0.0, 5.2), (2.0, 9.0), (7.0, 11.2), (18.0, 8.0)),
        rough_range=(0.74, 0.95),
        darken=0.72,
    )
    process_standard(
        "corrupt_wood_heart",
        wood_heart,
        delight_sigma=64.0,
        normal_scales=((0.0, 5.0), (1.8, 8.4), (6.5, 10.0), (16.0, 7.0)),
        rough_range=(0.76, 0.94),
        darken=0.82,
    )
    dark_rock_rgb = process_standard(
        "corrupt_rock_dark",
        rock_dark,
        delight_sigma=76.0,
        normal_scales=((0.0, 5.4), (2.2, 9.2), (7.5, 12.2), (20.0, 9.0)),
        rough_range=(0.68, 0.95),
        darken=0.82,
    )
    process_ember_rock(rock_ember, dark_rock_rgb)
    process_standard(
        "corrupt_ground_soil",
        ground_soil,
        delight_sigma=72.0,
        normal_scales=((0.0, 4.4), (1.8, 7.6), (6.5, 9.2), (18.0, 7.0)),
        rough_range=(0.74, 0.96),
        darken=0.92,
        write_relief=True,
    )
    process_standard(
        "corrupt_leaves_litter",
        leaves_litter,
        delight_sigma=58.0,
        height_bands=((0.6, 0.24), (2.0, 0.34), (6.0, 0.28), (15.0, 0.14)),
        normal_scales=((0.0, 4.8), (1.6, 7.2), (5.5, 8.0), (14.0, 5.5)),
        rough_range=(0.74, 0.95),
        darken=0.86,
        write_relief=True,
    )
    process_leaf_atlas(leaves_atlas)
    print("ALL_CORRUPTED_FOREST_PBR_DONE")


if __name__ == "__main__":
    main()
