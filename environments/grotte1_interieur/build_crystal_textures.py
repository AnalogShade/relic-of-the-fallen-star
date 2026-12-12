"""Build full 1024x1024 PBR texture sets (Albedo, OpenGL Normal, High-Contrast Roughness,
and Non-Uniform Veined Emission) for both Cyan and Amber cave quartz crystals, and copy
them to both environments/grotte1_interieur/textures and environments/foret_des_lueurs/textures.
"""

from __future__ import annotations

import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
BRAIN = Path(r"C:\Users\Utilisateur\.gemini\antigravity\brain\ddc5f7d4-c4eb-4953-98de-3dbdee824e4e")
OUT_DEPTHS = ROOT / "environments" / "grotte1_interieur" / "textures"
OUT_ANTE = ROOT / "environments" / "foret_des_lueurs" / "textures"
OUT_DEPTHS.mkdir(parents=True, exist_ok=True)
OUT_ANTE.mkdir(parents=True, exist_ok=True)

CYAN_SRC = BRAIN / "crystal_cyan_raw_1797035678338.jpg"
AMBER_SRC = BRAIN / "crystal_amber_raw_v2_1797035699218.jpg"
SIZE = 1024


def scharr_xy(field: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    # Wrap horizontally (around hexagonal crystal circumference), clamp vertically (base to tip)
    p = np.pad(field, ((1, 1), (0, 0)), mode="edge")
    p = np.pad(p, ((0, 0), (1, 1)), mode="wrap")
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


def robust_norm(a: np.ndarray, lo_p: float = 2.0, hi_p: float = 98.0) -> np.ndarray:
    lo = float(np.percentile(a, lo_p))
    hi = float(np.percentile(a, hi_p))
    return np.clip((a - lo) / max(hi - lo, 1e-5), 0.0, 1.0)


def build_crystal_set(
    prefix: str,
    rgb: np.ndarray,
    vein_tint: np.ndarray,
    root_tint: np.ndarray,
) -> None:
    # UV v=0 is bottom row (y = SIZE-1 in image coords); v=1 is top row (y = 0)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    v_up = 1.0 - (yy / float(SIZE - 1))  # 0 at crystal base, 1 at crystal tip
    u_wrap = xx / float(SIZE)

    lin = np.power(np.clip(rgb, 0.0, 1.0), 2.2)
    lum = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]

    # Fine horizontal quartz growth striations (subtle realistic mineral bands along shaft)
    striations = (
        0.50 * np.sin(v_up * math.tau * 28.0 + np.sin(u_wrap * math.tau * 2.0) * 0.6)
        + 0.30 * np.sin(v_up * math.tau * 64.0 + lum * 4.5)
        + 0.20 * np.cos(v_up * math.tau * 110.0)
    )
    striations = (striations * 0.5 + 0.5).astype(np.float32)

    # Heightfield: sharp crystalline fractures + micro quartz striations
    low_l = gaussian_filter(lum, sigma=48.0, mode="nearest")
    detail = lum - low_l
    h_fine = gaussian_filter(detail, sigma=1.2, mode="nearest")
    h_mid = gaussian_filter(detail, sigma=5.0, mode="nearest")
    h_broad = gaussian_filter(detail, sigma=16.0, mode="nearest")
    height = robust_norm(h_fine * 0.30 + h_mid * 0.42 + h_broad * 0.28, 1.5, 98.5)
    # Mix subtle horizontal growth striations along the crystal shaft (not on rocky base)
    shaft_mask = np.clip((v_up - 0.14) / 0.16, 0.0, 1.0)
    height_n = np.clip(height * 0.86 + striations * 0.14 * shaft_mask, 0.0, 1.0).astype(np.float32)

    # OpenGL Tangent-Space Normal Map
    du_t = np.zeros_like(height_n)
    dv_t = np.zeros_like(height_n)
    for sigma, gain in [(0.0, 3.8), (1.6, 6.2), (5.5, 7.2), (14.0, 4.5)]:
        hs = gaussian_filter(height_n, sigma=sigma, mode="nearest") if sigma > 0 else height_n
        du, dv = scharr_xy(hs)
        du_t += du * gain
        dv_t += dv * gain
    nx, ny, nz = -du_t, dv_t, np.ones_like(height_n)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    normal_u8 = np.stack(
        [
            np.clip(np.round((nx * inv * 0.5 + 0.5) * 255.0), 0, 255),
            np.clip(np.round((ny * inv * 0.5 + 0.5) * 255.0), 0, 255),
            np.clip(np.round((nz * inv * 0.5 + 0.5) * 255.0), 0, 255),
        ],
        axis=-1,
    ).astype(np.uint8)

    # Edge/fracture detector -> frosted roughness along fractures & striations, glossy mirror on smooth facets!
    grad_mag = np.sqrt(du_t * du_t + dv_t * dv_t)
    fractures = robust_norm(grad_mag, 25.0, 96.0)
    root_mask = 1.0 - np.clip((v_up - 0.06) / 0.20, 0.0, 1.0)  # 1 at base crust, 0 above v=0.26

    # Mirror-glossy polished facets (0.06..0.18), frosted cracks/striations (0.35..0.58), matte rock base (0.76..0.92)
    rough = 0.07 + fractures * 0.34 + (1.0 - striations) * 0.09 * shaft_mask
    rough = rough * (1.0 - root_mask) + (0.74 + fractures * 0.18) * root_mask
    rough_u8 = np.clip(np.round(np.clip(rough, 0.05, 0.94) * 255.0), 0, 255).astype(np.uint8)

    # Albedo: deepen mineral root at base, keep rich jewel depth along shaft, subtle clarity toward tip
    albedo = rgb.copy()
    albedo = albedo * (1.0 - root_mask[..., None] * 0.52) + root_tint * (root_mask[..., None] * 0.52)
    # Subtle micro-brightening along sharp crystal facet creases
    albedo = np.clip(albedo * (0.90 + 0.20 * height[..., None]), 0.0, 1.0)
    albedo_u8 = np.clip(np.round(albedo * 255.0), 0, 255).astype(np.uint8)

    # Non-uniform Veined Emission Map:
    # ONLY bright luminous internal veins + subtle mid-tip translucent heart glow; dark rock base = 0.0!
    vein_high = robust_norm(lum - gaussian_filter(lum, sigma=18.0, mode="nearest"), 52.0, 98.5)
    heart_glow = robust_norm(lum, 38.0, 95.0) * (0.35 + 0.65 * np.clip((v_up - 0.18) / 0.55, 0.0, 1.0))
    emit_mask = np.clip(vein_high * 0.85 + heart_glow * 0.42, 0.0, 1.0) * np.clip((v_up - 0.12) / 0.24, 0.0, 1.0)
    # Soften slightly so inner veins feel genuinely subsurface inside translucent quartz
    emit_soft = gaussian_filter(emit_mask, sigma=1.4, mode="nearest")
    emit_rgb = np.clip(emit_soft[..., None] * vein_tint[None, None, :], 0.0, 1.0)
    emit_u8 = np.clip(np.round(emit_rgb * 255.0), 0, 255).astype(np.uint8)

    outputs = {
        f"{prefix}_albedo.png": Image.fromarray(albedo_u8),
        f"{prefix}_normal.png": Image.fromarray(normal_u8),
        f"{prefix}_roughness.png": Image.fromarray(rough_u8),
        f"{prefix}_emission.png": Image.fromarray(emit_u8),
    }
    for fname, im in outputs.items():
        p1 = OUT_DEPTHS / fname
        p2 = OUT_ANTE / fname
        im.save(p1, optimize=True)
        shutil.copy2(p1, p2)
    print(f"[OK] {prefix}: albedo, normal, roughness, emission saved to both cave folders.")


def main() -> None:
    cyan_img = Image.open(CYAN_SRC).convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    cyan_rgb = np.asarray(cyan_img, dtype=np.float32) / 255.0

    # Slightly enrich jewel saturation & depth on cyan crystal albedo without flattening dark tones
    build_crystal_set(
        prefix="crystal_cyan",
        rgb=np.clip(cyan_rgb * np.array([0.88, 1.06, 1.12], dtype=np.float32), 0.0, 1.0),
        vein_tint=np.array([0.22, 0.88, 0.96], dtype=np.float32),
        root_tint=np.array([0.07, 0.11, 0.13], dtype=np.float32),
    )

    # For amber crystal: use the seamless internal fracture/vein structure of cyan_rgb
    # recolored into rich smoky honey-topaz & burnt gold, blended with amber_raw's warm rocky crust!
    amber_img = Image.open(AMBER_SRC).convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    amber_raw = np.asarray(amber_img, dtype=np.float32) / 255.0

    lum_c = 0.2126 * cyan_rgb[..., 0] + 0.7152 * cyan_rgb[..., 1] + 0.0722 * cyan_rgb[..., 2]
    lum_n = robust_norm(lum_c, 2.0, 98.5)
    # Rich jewel topaz/amber ramp: deep smoky espresso-bronze -> burnt honey -> luminous gold veins
    amber_mapped = np.stack(
        [
            np.clip(0.10 + np.power(lum_n, 0.78) * 0.88, 0.0, 1.0),
            np.clip(0.05 + np.power(lum_n, 1.18) * 0.62, 0.0, 1.0),
            np.clip(0.02 + np.power(lum_n, 2.10) * 0.24, 0.0, 1.0),
        ],
        axis=-1,
    ).astype(np.float32)

    # Blend warm mineral rock crust from amber_raw along bottom 20%
    yy = np.mgrid[0:SIZE, 0:SIZE][0]
    v_up = 1.0 - (yy / float(SIZE - 1))
    base_blend = 1.0 - np.clip((v_up - 0.05) / 0.18, 0.0, 1.0)
    amber_rgb = amber_mapped * (1.0 - base_blend[..., None] * 0.70) + amber_raw * (base_blend[..., None] * 0.70)

    build_crystal_set(
        prefix="crystal_amber",
        rgb=amber_rgb,
        vein_tint=np.array([1.0, 0.58, 0.12], dtype=np.float32),
        root_tint=np.array([0.11, 0.09, 0.07], dtype=np.float32),
    )


if __name__ == "__main__":
    main()
