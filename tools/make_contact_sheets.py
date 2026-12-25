"""Stitch 8 captured PNG frames per clip into 4x2 contact sheets with F0..F7 labels."""
from pathlib import Path
import re
from PIL import Image, ImageDraw

IN_DIR = Path(r"E:\spiele\BlacklightNoir\anim_qa")
OUT_DIR = IN_DIR / "sheets"
OUT_DIR.mkdir(parents=True, exist_ok=True)

groups: dict[str, list[tuple[int, Path]]] = {}
for p in sorted(IN_DIR.glob("*.png")):
    m = re.match(r"^(.*)_(\d\d)\.png$", p.name)
    if not m:
        continue
    name, idx = m.group(1), int(m.group(2))
    groups.setdefault(name, []).append((idx, p))

for name, items in sorted(groups.items()):
    items.sort(key=lambda x: x[0])
    if len(items) < 2:
        continue
    sample = Image.open(items[0][1])
    w, h = sample.size
    cols, rows = 4, 2
    sheet = Image.new("RGB", (w * cols, h * rows), (24, 26, 32))
    draw = ImageDraw.Draw(sheet)
    for idx, img_path in items[:8]:
        im = Image.open(img_path).convert("RGB")
        cx = (idx % cols) * w
        cy = (idx // cols) * h
        sheet.paste(im, (cx, cy))
        draw.rectangle([cx + 6, cy + 6, cx + 44, cy + 28], fill=(0, 0, 0))
        draw.text((cx + 12, cy + 11), f"F{idx}", fill=(255, 220, 80))
    out_path = OUT_DIR / f"{name}_sheet.png"
    sheet.save(out_path)
    print(f"SHEET: {out_path}")
print(f"DONE: {len(groups)} contact sheets")
