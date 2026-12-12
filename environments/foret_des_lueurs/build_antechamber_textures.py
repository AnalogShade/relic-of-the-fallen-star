"""Generate seamless PBR textures (Albedo, OpenGL Normal, Roughness) and
the carved weathered French warning signboard texture for the Cave Antechamber
(Grotte du Premier Echo).
"""

from __future__ import annotations

from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
BRAIN_DIR = Path(r"C:\Users\Utilisateur\.gemini\antigravity\brain\ddc5f7d4-c4eb-4953-98de-3dbdee824e4e")
OUT_DIR = Path(__file__).resolve().parent / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)

FONT_DECOR = ROOT / "godot" / "assets" / "ui" / "title" / "CinzelDecorative-Bold.ttf"
FONT_SERIF = ROOT / "godot" / "assets" / "ui" / "title" / "Cinzel.ttf"

SOURCES = {
    "cave_wall": BRAIN_DIR / "cave_wall_albedo_raw_1797032335663.jpg",
    "cave_floor": BRAIN_DIR / "cave_floor_albedo_raw_1797032336972.jpg",
    "cave_flagstone": BRAIN_DIR / "cave_flagstone_albedo_raw_v3_1797032380910.jpg",
    "cave_wood": BRAIN_DIR / "cave_wood_albedo_raw_1797032337488.jpg",
}

SIZE = 1024


def scharr_derivatives(field: np.ndarray, wrap: bool = True) -> tuple[np.ndarray, np.ndarray]:
    mode = "wrap" if wrap else "edge"
    p = np.pad(field, 1, mode=mode)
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


def build_height(rgb: np.ndarray, delight_sigma: float, bands: list[tuple[float, float]], wrap: bool = True) -> np.ndarray:
    mode = "wrap" if wrap else "nearest"
    lin = np.power(np.clip(rgb, 0.0, 1.0), 2.2)
    lum = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]
    low = gaussian_filter(lum, sigma=delight_sigma, mode=mode)
    delighted = lum - low
    height = np.zeros_like(delighted, dtype=np.float32)
    w_sum = 0.0
    for sigma, w in bands:
        b = gaussian_filter(delighted, sigma=sigma, mode=mode) if sigma > 0 else delighted
        std = float(np.std(b))
        if std > 1e-6:
            b = b / std
        height += b * w
        w_sum += w
    height /= max(w_sum, 1e-6)
    return robust_norm(height, 1.5, 98.5).astype(np.float32)


def height_to_normal(height: np.ndarray, scales: list[tuple[float, float]], wrap: bool = True) -> np.ndarray:
    mode = "wrap" if wrap else "nearest"
    du_t = np.zeros_like(height, dtype=np.float32)
    dv_t = np.zeros_like(height, dtype=np.float32)
    for sigma, gain in scales:
        hs = gaussian_filter(height, sigma=sigma, mode=mode) if sigma > 0 else height
        du, dv = scharr_derivatives(hs, wrap=wrap)
        du_t += du * gain
        dv_t += dv * gain
    # OpenGL tangent space: +X right (+u), +Y up (-v), +Z out
    nx = -du_t
    ny = dv_t
    nz = np.ones_like(height, dtype=np.float32)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv
    ny *= inv
    nz *= inv
    rgb = np.stack(
        [
            np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255),
            np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255),
            np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 0, 255),
        ],
        axis=-1,
    ).astype(np.uint8)
    return rgb


def build_ao(height: np.ndarray, r_small: float, r_large: float, strength: float, wrap: bool = True) -> np.ndarray:
    mode = "wrap" if wrap else "nearest"
    loc_s = gaussian_filter(height, sigma=r_small, mode=mode)
    loc_l = gaussian_filter(height, sigma=r_large, mode=mode)
    cav = np.clip(loc_s - height, 0.0, 1.0) * 1.7 + np.clip(loc_l - height, 0.0, 1.0) * 1.3
    valley = np.clip(0.42 - height, 0.0, 0.42) * 0.55
    ao = 1.0 - np.clip((cav + valley) * strength, 0.0, 0.72)
    return np.clip(ao, 0.28, 1.0).astype(np.float32)


def build_roughness(height: np.ndarray, ao: np.ndarray, base_min: float, base_max: float, wet_pockets: bool = True) -> np.ndarray:
    # Raised rock faces slightly smoother/polished by moisture, crevices gritty or damp
    rough = base_max - (height * (base_max - base_min))
    if wet_pockets:
        # Subtle low-frequency moisture patches so specular glints break up across the cave
        yy, xx = np.mgrid[0:SIZE, 0:SIZE] / float(SIZE)
        damp = (
            0.5
            + 0.25 * np.sin(xx * math.tau * 2.0 + np.cos(yy * math.tau * 2.0) * 1.5)
            + 0.25 * np.cos(yy * math.tau * 3.0 - xx * math.tau * 1.0)
        )
        damp = np.clip((damp - 0.35) / 0.65, 0.0, 1.0)
        rough = rough * (1.0 - 0.32 * damp)
    # Deep narrow crevices stay slightly darker/rougher unless wet
    rough = np.clip(rough + (1.0 - ao) * 0.08, 0.28, 0.95)
    return np.clip(np.round(rough * 255.0), 0, 255).astype(np.uint8)


def process_material(
    name: str,
    src_path: Path,
    bands: list[tuple[float, float]],
    normal_scales: list[tuple[float, float]],
    rough_range: tuple[float, float],
    wet_pockets: bool,
    color_tint: tuple[float, float, float] = (1.0, 1.0, 1.0),
    ao_bake_weight: float = 0.28,
) -> None:
    img = Image.open(src_path).convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    rgb = np.asarray(img, dtype=np.float32) / 255.0
    rgb[..., 0] = np.clip(rgb[..., 0] * color_tint[0], 0.0, 1.0)
    rgb[..., 1] = np.clip(rgb[..., 1] * color_tint[1], 0.0, 1.0)
    rgb[..., 2] = np.clip(rgb[..., 2] * color_tint[2], 0.0, 1.0)

    height = build_height(rgb, delight_sigma=76.0, bands=bands, wrap=True)
    normal = height_to_normal(height, scales=normal_scales, wrap=True)
    ao = build_ao(height, r_small=3.5, r_large=22.0, strength=0.92, wrap=True)
    rough = build_roughness(height, ao, rough_range[0], rough_range[1], wet_pockets=wet_pockets)

    # Gently bake subtle cavity AO into albedo so crevices hold depth in dark cavern lighting
    ao_factor = (1.0 - ao_bake_weight) + ao_bake_weight * ao[..., None]
    albedo_out = np.clip(np.round(rgb * ao_factor * 255.0), 0, 255).astype(np.uint8)

    Image.fromarray(albedo_out).save(OUT_DIR / f"{name}_albedo.png", optimize=True)
    Image.fromarray(normal).save(OUT_DIR / f"{name}_normal.png", optimize=True)
    Image.fromarray(rough).save(OUT_DIR / f"{name}_roughness.png", optimize=True)
    print(f"[OK] {name}: albedo, normal, roughness saved.")


def build_warning_sign_textures() -> None:
    """Create a weathered dark oak warning signboard with carved/painted French warning text,
    deep wood grain normal map + engraved lettering normal depth, and realistic roughness map."""
    base_img = Image.open(SOURCES["cave_wood"]).convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    wood_rgb = np.asarray(base_img, dtype=np.float32) / 255.0

    # Deepen slightly & add weathered damp border vignette + plank seams
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / float(SIZE)
    edge_x = np.minimum(xx, 1.0 - xx)
    edge_y = np.minimum(yy, 1.0 - yy)
    border_dist = np.minimum(edge_x * 1.15, edge_y)
    vignette = np.clip(border_dist / 0.14, 0.0, 1.0)
    vignette = 0.56 + 0.44 * np.power(vignette, 0.7)

    # Slight warm-aged dark oak tone so pale carved lettering has awesome readability in the cave
    board = wood_rgb * np.array([0.82, 0.77, 0.72], dtype=np.float32) * vignette[..., None]

    # Wood base height
    wood_height = build_height(
        wood_rgb,
        delight_sigma=68.0,
        bands=[(0.6, 0.22), (2.2, 0.30), (7.0, 0.30), (18.0, 0.18)],
        wrap=False,
    )

    # Create high-resolution mask for carved/painted warning inscription
    text_mask_img = Image.new("L", (SIZE, SIZE), 0)
    accent_mask_img = Image.new("L", (SIZE, SIZE), 0)
    draw_t = ImageDraw.Draw(text_mask_img)
    draw_a = ImageDraw.Draw(accent_mask_img)

    f_title = ImageFont.truetype(str(FONT_DECOR), 104)
    f_sub = ImageFont.truetype(str(FONT_DECOR), 56)
    f_body = ImageFont.truetype(str(FONT_SERIF), 44)
    f_small = ImageFont.truetype(str(FONT_SERIF), 38)

    def center_text(draw: ImageDraw.ImageDraw, text: str, y: int, font: ImageFont.FreeTypeFont, fill: int = 255) -> None:
        bbox = draw.textbbox((0, 0), text, font=font)
        tw = bbox[2] - bbox[0]
        x = (SIZE - tw) // 2 - bbox[0]
        draw.text((x, y), text, font=font, fill=fill)

    # Carved weathered border frame + corner diamond rivets
    pad = 46
    draw_t.rounded_rectangle([pad, pad, SIZE - pad, SIZE - pad], radius=14, outline=190, width=7)
    draw_t.rounded_rectangle([pad + 14, pad + 14, SIZE - pad - 14, SIZE - pad - 14], radius=10, outline=130, width=3)

    # Warning triangle emblem at top center
    cx, cy = SIZE // 2, 138
    tri = [(cx, cy - 52), (cx - 56, cy + 40), (cx + 56, cy + 40)]
    draw_a.polygon(tri, outline=255, width=9)
    draw_a.line([(cx, cy - 22), (cx, cy + 12)], fill=255, width=10)
    draw_a.ellipse([cx - 6, cy + 20, cx + 6, cy + 32], fill=255)

    # Main bold French warning inscription
    center_text(draw_a, "DANGER", 204, f_title, 255)

    # Horizontal carved divider
    draw_t.line([(160, 344), (SIZE - 160, 344)], fill=215, width=5)

    # Body text lines (large, bold, unmistakably legible from gameplay distance!)
    center_text(draw_t, "UN  MAL  RÔDE", 386, f_sub, 255)
    center_text(draw_t, "DANS  CETTE  CAVERNE", 464, f_sub, 255)

    draw_t.line([(230, 562), (SIZE - 230, 562)], fill=175, width=4)

    center_text(draw_t, "SI VOUS FRANCHISSEZ CE SEUIL,", 608, f_body, 250)
    center_text(draw_t, "VOUS RISQUEZ FORT DE NE", 676, f_body, 250)
    center_text(draw_t, "JAMAIS RESSORTIR VIVANT.", 744, f_body, 250)

    # Bottom warning flourish (bright warm ochre/amber for high contrast)
    center_text(draw_a, "—  REBROUSSEZ  CHEMIN  —", 846, f_small, 255)

    # Weathering distress: let deep wood grain & subtle noise chip away tiny bits of paint
    t_arr = np.asarray(text_mask_img, dtype=np.float32) / 255.0
    a_arr = np.asarray(accent_mask_img, dtype=np.float32) / 255.0
    carve_total = np.clip(t_arr + a_arr, 0.0, 1.0)

    # Chipped-paint wear driven by wood crevices
    wear = np.clip((wood_height - 0.16) / 0.32, 0.25, 1.0)
    t_paint = np.clip(t_arr * (0.68 + 0.32 * wear), 0.0, 1.0)
    a_paint = np.clip(a_arr * (0.72 + 0.28 * wear), 0.0, 1.0)

    # Dark charred/shadowed outline around carved grooves for crisp depth
    groove_halo = gaussian_filter(carve_total, sigma=3.2, mode="nearest")
    board *= (1.0 - 0.55 * np.clip(groove_halo - carve_total * 0.5, 0.0, 1.0))[..., None]

    # Painted/chalked ivory-parchment for main text, weathered bright rust-vermilion for DANGER / emblem
    ivory = np.array([0.90, 0.83, 0.68], dtype=np.float32)
    crimson_ochre = np.array([0.90, 0.34, 0.20], dtype=np.float32)

    board = board * (1.0 - t_paint[..., None] * 0.88) + ivory * (t_paint[..., None] * 0.88)
    board = board * (1.0 - a_paint[..., None] * 0.90) + crimson_ochre * (a_paint[..., None] * 0.90)

    # Combine carved depth into heightfield so letters are physically recessed into the wood!
    carved_depth = gaussian_filter(carve_total, sigma=1.1, mode="nearest")
    combined_height = np.clip(wood_height * 0.72 + 0.28 - carved_depth * 0.34, 0.0, 1.0)

    sign_normal = height_to_normal(
        combined_height,
        scales=[(0.0, 4.5), (1.4, 7.5), (5.0, 6.5), (14.0, 4.0)],
        wrap=False,
    )
    sign_ao = build_ao(combined_height, r_small=2.5, r_large=16.0, strength=0.80, wrap=False)
    sign_rough = build_roughness(combined_height, sign_ao, 0.62, 0.92, wet_pockets=False)
    # Paint is slightly more matte chalky
    sign_rough = np.clip(sign_rough.astype(np.float32) + carve_total * 18.0, 120, 245).astype(np.uint8)

    # Bake subtle dark iron nails at four corners
    albedo_u8 = np.clip(np.round(board * 255.0), 0, 255).astype(np.uint8)
    albedo_pil = Image.fromarray(albedo_u8)
    draw_nail = ImageDraw.Draw(albedo_pil)
    for nx_c, ny_c in [(88, 88), (SIZE - 88, 88), (88, SIZE - 88), (SIZE - 88, SIZE - 88)]:
        draw_nail.ellipse([nx_c - 14, ny_c - 14, nx_c + 14, ny_c + 14], fill=(42, 40, 38), outline=(22, 20, 19), width=3)
        draw_nail.ellipse([nx_c - 6, ny_c - 8, nx_c + 3, ny_c + 1], fill=(95, 90, 84))

    albedo_pil.save(OUT_DIR / "cave_sign_albedo.png", optimize=True)
    Image.fromarray(sign_normal).save(OUT_DIR / "cave_sign_normal.png", optimize=True)
    Image.fromarray(sign_rough).save(OUT_DIR / "cave_sign_roughness.png", optimize=True)
    print("[OK] cave_sign: carved French warning signboard albedo, normal, roughness saved.")


def main() -> None:
    process_material(
        name="cave_wall",
        src_path=SOURCES["cave_wall"],
        bands=[(0.7, 0.16), (2.6, 0.28), (9.0, 0.34), (24.0, 0.22)],
        normal_scales=[(0.0, 5.2), (2.0, 9.0), (7.5, 11.5), (18.0, 8.0)],
        rough_range=(0.46, 0.88),
        wet_pockets=True,
        color_tint=(0.94, 0.99, 1.03),
        ao_bake_weight=0.26,
    )
    process_material(
        name="cave_floor",
        src_path=SOURCES["cave_floor"],
        bands=[(0.7, 0.16), (2.5, 0.28), (8.5, 0.34), (22.0, 0.22)],
        normal_scales=[(0.0, 5.0), (2.0, 8.8), (7.0, 10.5), (18.0, 7.5)],
        rough_range=(0.42, 0.90),
        wet_pockets=True,
        # Gently cool the damp soil toward cavern slate-umber while preserving organic warmth
        color_tint=(0.86, 0.91, 0.97),
        ao_bake_weight=0.24,
    )
    process_material(
        name="cave_flagstone",
        src_path=SOURCES["cave_flagstone"],
        bands=[(0.6, 0.18), (2.4, 0.30), (8.0, 0.32), (20.0, 0.20)],
        normal_scales=[(0.0, 4.5), (1.8, 7.5), (6.5, 9.0), (16.0, 6.5)],
        rough_range=(0.48, 0.84),
        wet_pockets=True,
        color_tint=(1.02, 1.06, 1.10),
        ao_bake_weight=0.22,
    )
    process_material(
        name="cave_wood",
        src_path=SOURCES["cave_wood"],
        bands=[(0.6, 0.22), (2.2, 0.30), (7.0, 0.30), (18.0, 0.18)],
        normal_scales=[(0.0, 4.8), (1.8, 8.0), (6.0, 9.0), (15.0, 6.0)],
        rough_range=(0.64, 0.93),
        wet_pockets=False,
        color_tint=(0.88, 0.84, 0.80),
        ao_bake_weight=0.20,
    )
    build_warning_sign_textures()


if __name__ == "__main__":
    main()
