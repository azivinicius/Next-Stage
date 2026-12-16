"""Renders the avatar sheet used by the app: mannequin.webp.

Each column has more body fat and each row has more muscle.

    pip install pillow
    python3 render_mannequin.py

Body shape, clothes and colours are in mannequin.c. Needs gcc.
"""

import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

WIDTH, HEIGHT = 280, 560  # size of one body, in pixels
FAT_STEPS, MUSCLE_STEPS = 13, 7
TURN = 22  # degrees the body is turned to the side

here = Path(__file__).parent
program = here / "mannequin"
subprocess.run(
    ["gcc", "-O3", "-march=native", "-ffast-math", here / "mannequin.c", "-o", program, "-lm"],
    check=True,
)


def render(cell):
    fat, muscle = cell
    args = [fat / (FAT_STEPS - 1), muscle / (MUSCLE_STEPS - 1), WIDTH, 2, TURN]
    pixels = subprocess.run([program, *map(str, args)], capture_output=True, check=True).stdout
    return cell, Image.frombytes("RGBA", (WIDTH, HEIGHT), pixels)


cells = [(fat, muscle) for muscle in range(MUSCLE_STEPS) for fat in range(FAT_STEPS)]
sheet = Image.new("RGBA", (WIDTH * FAT_STEPS, HEIGHT * MUSCLE_STEPS))
with ThreadPoolExecutor() as pool:
    for (fat, muscle), body in pool.map(render, cells):
        sheet.paste(body, (fat * WIDTH, muscle * HEIGHT))
sheet.save(here / "mannequin.webp", quality=86)
program.unlink()
