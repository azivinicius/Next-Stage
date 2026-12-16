"""Renders the avatar images used by the app into assets/avatar/.

There is one image for each level of body fat and muscle.

    sudo apt install gcc python3-pil
    python3 tool/avatar/render_mannequin.py

Body shape, clothes and colours are in mannequin.c.
"""

import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

WIDTH, HEIGHT = 400, 800
FAT_LEVELS, MUSCLE_LEVELS = 13, 7  # also in lib/data/profile.dart
TURN = 22  # degrees the body is turned to the side

here = Path(__file__).resolve().parent
output = here.parent.parent / "assets" / "avatar"
output.mkdir(parents=True, exist_ok=True)
program = here / "mannequin"
subprocess.run(
    ["gcc", "-O3", "-march=native", "-ffast-math", here / "mannequin.c", "-o", program, "-lm"],
    check=True,
)


def render(level):
    fat, muscle = level
    args = [fat / (FAT_LEVELS - 1), muscle / (MUSCLE_LEVELS - 1), WIDTH, 2, TURN]
    pixels = subprocess.run([program, *map(str, args)], capture_output=True, check=True).stdout
    image = Image.frombytes("RGBA", (WIDTH, HEIGHT), pixels)
    image.save(output / f"fat_{fat}_muscle_{muscle}.webp", quality=86)


levels = [(fat, muscle) for muscle in range(MUSCLE_LEVELS) for fat in range(FAT_LEVELS)]
with ThreadPoolExecutor() as pool:
    for done, _ in enumerate(pool.map(render, levels), start=1):
        print(f"\r{done} of {len(levels)}", end="", flush=True)
print()
program.unlink()
