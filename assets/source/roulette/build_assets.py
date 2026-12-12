"""Build optimized transparent runtime WebP assets from the source PNGs.

Requires Pillow. Run from the repository root:
  python assets/source/roulette/build_assets.py
"""

import shutil
from pathlib import Path

from PIL import Image


SOURCE_DIR = Path(__file__).resolve().parent
OUTPUT_DIR = SOURCE_DIR.parents[1] / "images" / "roulette"

ASSETS = {
    "roulette_frame_source.png": ("roulette_frame.webp", 1024, 0.94),
    "roulette_disc_source.png": ("roulette_disc.webp", 1024, 0.96),
    "roulette_dice_source.png": ("roulette_dice.webp", 512, 0.88),
    "roulette_pointer_source.png": ("roulette_pointer.webp", 512, 0.90),
}


def build_asset(source_name: str, output_name: str, target: int, fill: float) -> None:
    source_path = SOURCE_DIR / source_name
    with Image.open(source_path) as opened:
        image = opened.convert("RGBA")
        alpha = image.getchannel("A")
        if alpha.getextrema() == (255, 255):
            raise ValueError(f"{source_name} has no transparency")

        bounds = alpha.getbbox()
        if bounds is None:
            raise ValueError(f"{source_name} is fully transparent")
        image = image.crop(bounds)

    scale = min(target * fill / image.width, target * fill / image.height)
    size = (round(image.width * scale), round(image.height * scale))
    image = image.resize(size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target, target), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((target - size[0]) // 2, (target - size[1]) // 2))

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    output_path = OUTPUT_DIR / output_name
    canvas.save(output_path, "WEBP", quality=94, alpha_quality=100, method=6)
    print(f"{output_path}: {size[0]}x{size[1]} on {target}x{target} transparent canvas")


if __name__ == "__main__":
    for source, (output, target, fill) in ASSETS.items():
        build_asset(source, output, target, fill)
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    for asset_name in (
        "roulette_base.png",
        "jungle_foliage_top_left.png",
        "jungle_foliage_top_right.png",
        "jungle_foliage_bottom_left.png",
        "jungle_foliage_bottom_right.png",
        "jungle_foliage_bottom.png",
        "toucan.png",
        "jaguar.png",
    ):
        source_path = SOURCE_DIR / f"{asset_name[:-4]}_source.png"
        output_path = OUTPUT_DIR / asset_name
        shutil.copy2(source_path, output_path)
        print(f"{output_path}: copied transparent illustration")
