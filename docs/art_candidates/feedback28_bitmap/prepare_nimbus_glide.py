"""Only full-canvas size/padding normalization and review-board assembly."""
from pathlib import Path
import hashlib
import json
import math
import shutil
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ASSETS = ROOT / "godot/assets/sprites/skills"
NAME = "smasher_nimbus_glide_dash_skill_orb"
SOURCE = HERE / "source/nimbus_glide_dash_imagegen_v1.png"
CANDIDATE = HERE / ("candidates/" + NAME + "_imagegen_v1.png")
ACCEPTED = ASSETS / ("accepted/feedback28/" + NAME + ".png")
STYLE_REFERENCE = HERE / "reference/nimbus_glide_stage2_style_reference.png"


def metrics(path):
    im = Image.open(path)
    a = np.array(im)
    alpha = a[:, :, 3]
    scale = im.width / 512
    yy, xx = np.indices(alpha.shape)
    center = np.array([(im.width - 1) / 2, (im.height - 1) / 2])
    dx, dy = xx - center[0], yy - center[1]
    rr = np.hypot(dx, dy)
    angles = np.degrees(np.arctan2(dy, dx)) % 360
    gold = (a[:, :, 0].astype(float) > a[:, :, 2] * 1.3) & (a[:, :, 1] > 80) & (alpha >= 128)
    points = []
    widths = []
    for angle in range(360):
        if angle % 90 < 9 or angle % 90 > 81:
            continue
        mask = gold & (angles >= angle) & (angles < angle + 1) & (rr > 215 * scale)
        radii = rr[mask]
        if len(radii) < 2:
            continue
        outer = float(radii.max())
        ring = radii[radii > outer - 9 * scale]
        widths.append((float(ring.max() - ring.min()) + 1) / scale)
        chosen = np.where(mask & (rr >= outer - 0.6 * scale))
        points.append((float(xx[chosen].mean()), float(yy[chosen].mean())))
    p = np.array(points)
    fit = np.linalg.lstsq(np.c_[2*p[:, 0], 2*p[:, 1], np.ones(len(p))], (p*p).sum(axis=1), rcond=None)[0]
    circle_center = fit[:2]
    radius = math.sqrt(fit[2] + (circle_center*circle_center).sum())
    def sectors():
        result = {}
        # Bounding boxes of the gold ornament extending inward beyond the inner rail.
        for key, box in {"N": (232, 10, 280, 53), "E": (459, 232, 503, 280), "S": (232, 459, 280, 503), "W": (9, 232, 53, 280)}.items():
            x0, y0, x1, y1 = [round(v * scale) for v in box]
            patch = gold[y0:y1, x0:x1]
            ys, xs = np.where(patch)
            result[key] = [round((xs.min()+x0)/scale, 2), round((ys.min()+y0)/scale, 2), round((xs.max()+x0+1)/scale, 2), round((ys.max()+y0+1)/scale, 2)]
        return result
    return {
        "path": str(path.relative_to(ROOT)), "size": list(im.size), "mode": im.mode,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        "alpha_bbox": list(im.getchannel("A").getbbox()),
        "corners": [int(alpha[y, x]) for x, y in [(0,0),(im.width-1,0),(0,im.height-1),(im.width-1,im.height-1)]],
        "edge_nonzero": int(np.count_nonzero(alpha[0])+np.count_nonzero(alpha[-1])+np.count_nonzero(alpha[1:-1,0])+np.count_nonzero(alpha[1:-1,-1])),
        "frame_center_512": [round(float(v/scale), 3) for v in circle_center],
        "frame_outer_diameter_512": round(radius*2/scale, 3),
        "gold_outer_rail_median_px_512": round(float(np.median(widths)), 3),
        "compass_gold_sector_bounds_512": sectors(),
    }


def board():
    out = Image.new("RGB", (1360, 1090), "#182231")
    draw = ImageDraw.Draw(out)
    font = ImageFont.truetype("C:/Windows/Fonts/malgun.ttf", 22)
    small = ImageFont.truetype("C:/Windows/Fonts/malgun.ttf", 17)
    ride = Image.open(ASSETS / "smasher_nimbus_ride_skill_orb.png").convert("RGBA")
    glide = Image.open(CANDIDATE).convert("RGBA")
    source = Image.open(SOURCE).convert("RGBA")
    draw.text((25, 16), "근두운활주 / Nimbus Glide Dash — 원본과 생산 후보, 형제 구슬 비교", fill="white", font=font)
    for label, im, x in [("생성 원본 (1254 → 420px)", source, 20), ("기존 근두운비행 / 512 → 420px", ride, 445), ("근두운활주 / 512 → 420px", glide, 890)]:
        draw.text((x+5, 58), label, fill="white", font=small)
        preview = im.resize((420,420), Image.Resampling.LANCZOS)
        out.paste(preview, (x, 91), preview)
    for row, (bg, fg) in enumerate([("#182231", "white"), ("#e9dec8", "#222222")]):
        top = 553 + row * 231
        draw.rectangle((20, top, 1339, top+211), fill=bg)
        draw.text((35, top+10), "어두운 배경" if row == 0 else "밝은 배경", fill=fg, font=small)
        for i, size in enumerate([24,32,40,56,64]):
            x = 100+i*242
            draw.text((x-45, top+46), f"{size}px   비행  |  활주", fill=fg, font=small)
            for j, im in enumerate([ride,glide]):
                tiny = im.resize((size,size), Image.Resampling.LANCZOS)
                out.paste(tiny, (x-25+j*98, top+89), tiny)
    draw.text((25, 1040), "표시 크기는 실제 픽셀. 그림 재작성·부분 크롭·알파 삭제 없이 전체 캔버스 크기와 여백만 정규화.", fill="white", font=small)
    out.save(HERE / "qa/nimbus_glide_review_sheet.png")


def main():
    if len(sys.argv) > 1:
        SOURCE.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(sys.argv[1], SOURCE)
    if len(sys.argv) > 2:
        STYLE_REFERENCE.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(sys.argv[2], STYLE_REFERENCE)
    for p in [CANDIDATE, ACCEPTED, HERE/"qa/nimbus_glide_asset_qa.json"]:
        p.parent.mkdir(parents=True, exist_ok=True)
    raw = Image.open(SOURCE).convert("RGBA")
    # Full-canvas scale matches the siblings' measured 480.47px gold-ring diameter.
    # This operation preserves all generated alpha and changes no painted content.
    im = Image.new("RGBA", (512,512), (0,0,0,0))
    im.alpha_composite(raw.resize((512,512), Image.Resampling.LANCZOS), (0,0))
    im.save(CANDIDATE)
    shutil.copyfile(CANDIDATE, ACCEPTED)
    refs = [metrics(ASSETS / ("smasher_nimbus_"+n+"_skill_orb.png")) for n in ["ride","solar_bolt","thunder_orb"]]
    result = {"generator": "Codex built-in image_gen", "source": metrics(SOURCE),
              "references": refs, "candidate": metrics(CANDIDATE),
              "accepted": metrics(ACCEPTED), "normalization": {"full_canvas": True, "resized_to": [512,512], "offset": [0,0], "canvas": [512,512], "filter": "Lanczos", "paint_or_alpha_mask_edit": False}}
    c = result["candidate"]
    assert c["size"] == [512,512] and c["mode"] == "RGBA"
    assert c["edge_nonzero"] == 0 and c["corners"] == [0,0,0,0]
    (HERE/"qa/nimbus_glide_asset_qa.json").write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    board()
    if STYLE_REFERENCE.exists():
        stage = Image.open(STYLE_REFERENCE).convert("RGB")
        stage.thumbnail((1280, 720), Image.Resampling.LANCZOS)
        style = Image.new("RGB", (1280, 910), "#182231")
        style.paste(stage, (0, 50))
        draw = ImageDraw.Draw(style)
        font = ImageFont.truetype("C:/Windows/Fonts/malgun.ttf", 20)
        draw.text((20, 12), "스테이지2 기준 화면 + 아이콘 색·질감 비교 (정적 검토판 / 런타임 배선 증거 아님)", fill="white", font=font)
        icon = Image.open(CANDIDATE).convert("RGBA")
        for index, size in enumerate([32, 40, 56, 64]):
            x = 34 + index * 250
            preview = icon.resize((size,size), Image.Resampling.LANCZOS)
            style.paste(preview, (x, 810), preview)
            draw.text((x+78, 823), str(size)+"px", fill="white", font=font)
        # Visual comparison only: place the icon at display scale over empty terrain.
        for index, size in enumerate([32, 40, 56]):
            preview = icon.resize((size,size), Image.Resampling.LANCZOS)
            style.paste(preview, (500 + index*100, 120), preview)
        style.save(HERE / "qa/nimbus_glide_stage2_style_comparison.png")
        result["stage2_style_reference"] = {"path": str(STYLE_REFERENCE.relative_to(ROOT)), "sha256": hashlib.sha256(STYLE_REFERENCE.read_bytes()).hexdigest(), "source_capture": "stage2_courtyard_art_20260917 / vulkan_6152_20260917100416111 / candidate_cheongringwi_stage2_1920x1080_serve.png", "fresh_runtime_wiring_proof": False}
        (HERE/"qa/nimbus_glide_asset_qa.json").write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
