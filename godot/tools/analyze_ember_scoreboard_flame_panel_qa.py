"""Measure native Vulkan receipts and export a 30-frame review GIF, no art edits."""
import json
import argparse
import hashlib
import colorsys
import os
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

# Control-tower verdict 2026-09-12 (landing): the rev2 5:2 capture was accepted by eye.
# The colour gates in analyze_colors are the accepted values. The earlier spec assumed a
# white boss core and a chroma-raising blue haze; both contradict the prescribed
# BOSS_CORE (1.0, .67, .43) and MIX compositing over yellow hanji. Rim depth, ring hue
# and ring chroma delta stay recorded as diagnostics, not gates. Ring visibility is the
# median RGB distance between the full frame and the paper-only frame over the 4-14px ring.
RING_DELTA_E_MIN = 0.03
# A re-analysis of preserved captures must never clobber a candidate's own evidence:
# EMBER_PANEL_ANALYSIS_OUT redirects every derived file (per-folder metrics, GIF, 2x crop,
# aggregate metrics) into <dir>/<capture folder name>/ and <dir>/, reading captures only.
ANALYSIS_OUT = os.environ.get("EMBER_PANEL_ANALYSIS_OUT", "")
METRICS_NAME = os.environ.get("EMBER_PANEL_METRICS_NAME", "pixel_metrics.json")
# v3 (painted atlas, 2026-09-12): flames are authored bitmaps with a baked glow, so the
# procedural colour gates do not apply. Body boxes use a 35% alpha isocontour to exclude
# the glow, and the burn-out only has to lift the silhouette (ribbons rise top-first).
PAINTED_REVISIONS = ("v3", "v4")


def is_painted(receipt):
    return receipt.get("revision") in PAINTED_REVISIONS


def out_path(folder, name):
    if not ANALYSIS_OUT:
        return folder / name
    target = Path(ANALYSIS_OUT) / folder.name
    target.mkdir(parents=True, exist_ok=True)
    return target / name


def analyze(folder):
    receipt = json.loads((folder / "receipt.json").read_text())
    assert not receipt.get("failures"), ("runtime capture failed", receipt.get("failures"))
    width, height = receipt["resolution"]
    assert receipt["content_scale_mode"] == 0 and receipt["renderer"] == "vulkan"
    painted = is_painted(receipt)
    if painted:
        assert receipt.get("mode") == "atlas", ("painted revision must draw from the atlas", receipt.get("mode"))

    def pixels(name):
        image = Image.open(folder / (name + ".png")).convert("RGBA")
        assert image.size == (width, height)
        return np.array(image)

    legacy_diff = int(np.any(pixels("legacy_candidate") != pixels("legacy_baseline"), axis=2).sum())
    if receipt.get("revision") != "v4":
        assert legacy_diff == 0
    # Same desktop geometry as BattleViewLayout.build_game_layout (0.065 margin).
    scale = min(width / 760, (height - 2 * max(int(height * .065), 30)) / 750)
    offset = np.array([(width - 760 * scale) / 2, (height - 750 * scale) / 2])
    board_size = np.array([700, 700 * 380 / 680])
    board_origin = (np.array([760, 750]) - board_size) / 2
    fields = []
    if receipt.get("revision") == "v4":
        # Geometry comes from the runtime owner, never a second ratio literal.
        fields = [(np.array(field["position"]), np.array(field["size"])) for field in receipt["score_half_rects"]]
    else:
        for x_ratio in (.165, .532):
            position = board_origin + board_size * [x_ratio, .305]
            size = board_size * [.303, .420]
            fields.append((offset + position * scale, size * scale))
    yy, xx = np.mgrid[:height, :width]
    legacy_outside = 0
    if receipt.get("revision") == "v4":
        lo = offset + (board_origin + board_size * [.14, .28]) * scale - 2
        hi = offset + (board_origin + board_size * [.86, .75]) * scale + 2
        edit = (xx >= lo[0]) & (xx <= hi[0]) & (yy >= lo[1]) & (yy <= hi[1])
        legacy_outside = int((np.any(pixels("legacy_candidate") != pixels("legacy_baseline"), axis=2) & ~edit).sum())
        assert legacy_diff > 0 and legacy_outside == 0, ("v4 legacy change confined to edit region", legacy_diff, legacy_outside)
    inside = np.zeros((height, width), dtype=bool)
    for position, size in fields:
        inside |= ((xx + .5 >= position[0]) & (xx + .5 <= position[0] + size[0])
                   & (yy + .5 >= position[1]) & (yy + .5 <= position[1] + size[1]))
    clipping = {}
    content_clipping = {}
    if receipt.get("revision") == "v4":
        # All content (including the subtraction operator in the center gap)
        # stays within the continuous paper between the measured halves.
        lo = fields[0][0]
        hi = fields[1][0] + fields[1][1]
        window = (xx + .5 >= lo[0]) & (xx + .5 <= hi[0]) & (yy + .5 >= lo[1]) & (yy + .5 <= hi[1])
        for name in ("legacy_round_10_9", "legacy_minus_reveal", "legacy_score_mirage", "legacy_deduction_reveal",
                     "ember_7_3_static", "ember_7_3_burn_0_35", "ember_7_3_settled"):
            delta = np.max(np.abs(pixels(name).astype(int) - pixels(name + "_paper").astype(int)), axis=2)
            content_clipping[name] = int(((delta > 3) & ~window).sum())
            assert content_clipping[name] == 0, ("content crossed window paper", name, content_clipping[name])
        transform_delta = np.max(np.abs(pixels("ember_victory_transform").astype(int) - pixels("ember_victory_empty_window").astype(int)), axis=2)
        # The unchanged 7-B host spans the continuous window. Its glow need not
        # fit the smaller knot-safe score halves, but cannot cross the ink frame.
        frame = receipt["score_window_rect"]
        lo = np.array(frame["position"]) + 2
        hi = np.array(frame["position"]) + frame["size"] - 2
        transform_window = (xx + .5 >= lo[0]) & (xx + .5 <= hi[0]) & (yy + .5 >= lo[1]) & (yy + .5 <= hi[1])
        content_clipping["ember_victory_transform"] = int(((transform_delta > 3) & ~transform_window).sum())
        assert content_clipping["ember_victory_transform"] == 0
    for name in ("flames_0.35", "flames_0.85", "maximum_flames", "maximum_14_8_flames"):
        if not (folder / (name + ".png")).is_file():
            continue
        alpha = pixels(name)[:, :, 3]
        clipping[name] = int(((alpha > 4) & ~inside).sum())
        assert clipping[name] == 0, (name, clipping[name])
    bodies = {}
    body_threshold = .35 if painted else .04
    for time in ("0.35", "0.85"):
        if not (folder / f"body_{time}.png").is_file():
            continue
        image = pixels("body_" + time)
        position, size = fields[1]
        if receipt.get("revision") in ("rev1", "rev2") or painted:
            layout = receipt["layouts"]["body_" + time]
            last = [body for body in layout["bodies"] if body["side"] == "boss"][-1]
            center = np.array(last["center"])
            quad = np.array(layout["size"])
            x0, y0 = np.floor(center - quad * [.5, 1.1]).astype(int)
            x1, y1 = np.ceil(center + quad * .5).astype(int)
        else:
            x0, y0 = np.floor(position + size * [.66, 0]).astype(int)
            x1, y1 = np.ceil(position + size).astype(int)
        alpha = image[y0:y1, x0:x1, 3]
        # Normalize to this body's peak to compare the same silhouette isocontour
        # before and during its authored fade.
        y, x = np.where(alpha > alpha.max() * body_threshold)
        bbox = [int(x.min() + x0), int(y.min() + y0), int(x.max() + x0 + 1), int(y.max() + y0 + 1)]
        bodies[time] = dict(bbox=bbox, height_px=bbox[3] - bbox[1], peak_alpha=int(alpha.max()))
    seal_overlap = None
    if (folder / "maximum_flames.png").is_file():
        position, size = fields[0]
        seal_size = min(27, max(21, size[1] / scale * .155)) * scale
        seal_origin = position + [size[0] - seal_size - 13 * scale, 12 * scale]
        # Include the ink bleed outside the seal rect with a conservative 3px guard.
        guard = 3 * scale
        seal_mask = ((xx + .5 >= seal_origin[0] - guard) & (xx + .5 <= seal_origin[0] + seal_size + guard)
                     & (yy + .5 >= seal_origin[1] - guard) & (yy + .5 <= seal_origin[1] + seal_size + guard))
        seal_overlap = int(((pixels("maximum_flames")[:, :, 3] > 4) & seal_mask).sum())
        assert seal_overlap == 0, ("seal_and_3px_guard_overlap", seal_overlap)
        if receipt.get("revision") == "v4":
            maximum_overlap = int(((pixels("maximum_14_8_flames")[:, :, 3] > 4) & seal_mask).sum())
            assert maximum_overlap == 0, ("14:8 seal_and_3px_guard_overlap", maximum_overlap)
    ratio = None
    if bodies:
        ratio = bodies["0.85"]["height_px"] / bodies["0.35"]["height_px"]
        # Painted burn-out: the top ribbons have already lifted at .85, so the box top rises
        # and the silhouette spans more than its resting body.
        assert ratio > (1.05 if painted else 1.20) and bodies["0.85"]["bbox"][1] < bodies["0.35"]["bbox"][1]
    frames = [Image.open(folder / f"motion_{index:02d}.png").convert("RGB") for index in range(30)]
    frames[0].save(out_path(folder, "evaporation_30_frames.gif"), save_all=True, append_images=frames[1:], duration=45, loop=0)
    rev1 = analyze_revision(receipt, pixels, fields) if receipt.get("revision") in ("rev1", "rev2") or painted else None
    rev2 = analyze_colors(pixels, fields) if receipt.get("revision") == "rev2" else None
    if rev2 or painted:
        lower = np.floor(fields[0][0] - 12).astype(int)
        upper = np.ceil(fields[1][0] + fields[1][1] + 12).astype(int)
        crop = Image.open(folder / "reference_5_2.png").crop((*lower, *upper))
        crop.resize((crop.width * 2, crop.height * 2), Image.Resampling.NEAREST).save(out_path(folder, "reference_5_2_panel_2x.png"))
    return dict(folder=folder.name, resolution=[width, height], legacy_diff_pixels=legacy_diff, legacy_outside_edit_pixels=legacy_outside, rev1=rev1,
                rev2=rev2, revision=receipt.get("revision"), mode=receipt.get("mode"),
                drawer_source_sha256=receipt.get("drawer_source_sha256"), cache_source_sha256=receipt.get("cache_source_sha256"),
                outside_field_pixels=clipping, content_outside_window_pixels=content_clipping, seal_overlap_pixels=seal_overlap,
                body_bbox=bodies, body_height_ratio=ratio,
                perf=[dict(arm=arm["arm"], n=len(arm["samples_usec"]), mean_usec=arm["mean_usec"],
                           excluded_first=arm["excluded_first"]) for arm in receipt["perf"]])


def analyze_revision(receipt, pixels, fields):
    assert receipt["legacy_flame_baseline_hash"] == receipt["legacy_flame_candidate_hash"]
    painted = is_painted(receipt)
    measured = {}
    for name in ("body_0.35", "reference_5_2_body"):
        rgba = pixels(name)
        layout = receipt["layouts"][name]
        quad = np.array(layout["size"])
        values = []
        for body in layout["bodies"]:
            center = np.array(body["center"])
            x0, y0 = np.floor(center - quad * .5).astype(int)
            x1, y1 = np.ceil(center + quad * .5).astype(int)
            alpha = rgba[y0:y1, x0:x1, 3]
            mask = alpha > alpha.max() * (.35 if painted else .04)
            y, x = np.where(mask)
            bbox = [int(x.min() + x0), int(y.min() + y0), int(x.max() + x0 + 1), int(y.max() + y0 + 1)]
            solid_y = np.where(alpha > alpha.max() * .35)[0]
            values.append(dict(side=body["side"], index=body["index"], bbox=bbox, height_px=bbox[3]-bbox[1],
                               body_height_alpha35_px=int(solid_y.max() - solid_y.min() + 1)))
        # Compare the same atlas cell across both sides, allowing only raster rounding.
        # Painted cells share one quad size but the blue and red silhouettes are authored
        # separately, so their bodies may differ by a few pixels.
        tolerance = 4 if painted else 1
        first = [value["height_px"] for value in values if value["index"] == 0]
        assert max(first) - min(first) <= tolerance, (name, first)
        solid_first = [value["body_height_alpha35_px"] for value in values if value["index"] == 0]
        assert max(solid_first) - min(solid_first) <= (tolerance if painted else 0), (name, solid_first)
        ratio = min(value["height_px"] for value in values) / fields[0][1][1]
        if name == "reference_5_2_body":
            # Painted cells share the row with .62-cell pitch: five bodies span >= .28H.
            assert ratio >= (.28 if painted else .33), ratio
        measured[name] = dict(bodies=values, first_body_height_difference_px=max(first)-min(first),
                             first_body_alpha35_height_difference_px=max(solid_first)-min(solid_first), min_body_field_height_ratio=ratio)
    if receipt.get("revision") == "rev2" or painted:
        return dict(legacy_flame_hash=receipt["legacy_flame_candidate_hash"], common_size=measured)
    body_alpha = pixels("reference_5_2_body")[:, :, 3]
    body_mask = body_alpha > 4
    distance = distance_transform_edt(~body_mask)
    ring = (distance > 0) & (distance <= 12)
    full = pixels("reference_5_2")[:, :, :3].astype(float) / 255
    paper = pixels("reference_5_2_paper")[:, :, :3].astype(float) / 255
    # Display-referred Rec.709 luminance; compare the exact same paper pixels.
    coefficients = np.array([.2126, .7152, .0722])
    full_luma, paper_luma = full @ coefficients, paper @ coefficients
    xx = np.indices(body_mask.shape)[1]
    glow = {}
    for index, side in enumerate(("player", "boss")):
        position, size = fields[index]
        mask = ring & (xx >= position[0]) & (xx < position[0] + size[0])
        delta = float((full_luma - paper_luma)[mask].mean())
        glow[side] = dict(ring_pixels=int(mask.sum()), paper_mean=float(paper_luma[mask].mean()),
                          glow_mean=float(full_luma[mask].mean()), delta=delta)
        assert delta > 0, (side, glow[side])
    cores = {}
    body_colors = {}
    layout = receipt["layouts"]["reference_5_2_body"]
    quad = np.array(layout["size"])
    for side in ("player", "boss"):
        center = np.array(next(body["center"] for body in layout["bodies"] if body["side"] == side))
        x, y = np.round(center + [0, quad[1] * (.5 - .08 - .82 * .23)]).astype(int)
        cores[side] = float(full_luma[y-1:y+2, x-1:x+2].mean())
        bx, by = np.round(center + [0, quad[1] * (.5 - .08 - .82 * .64)]).astype(int)
        body_rgb = full[by-1:by+2, bx-1:bx+2].mean(axis=(0, 1))
        body_luma = float(body_rgb @ coefficients)
        body_colors[side] = dict(rgb=body_rgb.tolist(), luminance=body_luma,
                                 core_body_contrast=cores[side] - body_luma,
                                 chroma=float(body_rgb.max() - body_rgb.min()))
        assert cores[side] - body_luma >= .03 and body_rgb.max() - body_rgb.min() >= .05, (side, body_colors[side])
    return dict(legacy_flame_hash=receipt["legacy_flame_candidate_hash"], common_size=measured,
                glow_12px_ring=glow, visible_core_luminance=cores, visible_body_color=body_colors)


def analyze_colors(pixels, fields):
    """Use isolated layers only as masks; acceptance colors come from the full frame.

    Opaque coverage >= .95 excludes feather compositing from body/core medians.
    The silhouette (alpha > 4/255) defines both the inner 2px band and outer
    4-14px ring. Masks include every flame on each side, never selected swatches.
    """
    full = pixels("reference_5_2").astype(float) / 255
    paper = pixels("reference_5_2_paper").astype(float) / 255
    body = pixels("reference_5_2_body").astype(float) / 255
    core = pixels("reference_5_2_core").astype(float) / 255
    coefficients = np.array([.2126, .7152, .0722])
    silhouette = body[:, :, 3] > 4 / 255
    inward = distance_transform_edt(silhouette)
    outward = distance_transform_edt(~silhouette)
    body_mask = (body[:, :, 3] >= .95) & (core[:, :, 3] <= 4 / 255)
    core_mask = core[:, :, 3] >= .95
    rim = silhouette & (inward <= 2)
    ring = (outward >= 4) & (outward <= 14)
    yy, xx = np.indices(silhouette.shape)
    def stats(rgb, mask):
        samples = rgb[mask, :3]
        return dict(pixels=int(mask.sum()), rgb_median=np.median(samples, axis=0).tolist(),
                    luminance=float(np.median(samples @ coefficients)),
                    chroma=float(np.median(np.ptp(samples, axis=1))),
                    hue=float(colorsys.rgb_to_hsv(*np.median(samples, axis=0))[0] * 360))
    result = {"mask_policy": "all flames, opaque body/core >= .95, silhouette alpha > 4/255, native pixel distances",
              "sides": {}, "failures": []}
    for index, (side, color) in enumerate((("player", (.20, .62, .92)), ("boss", (.80, .17, .12)))):
        position, size = fields[index]
        field = ((xx >= position[0]) & (xx < position[0] + size[0]) &
                 (yy >= position[1]) & (yy < position[1] + size[1]))
        bm, cm, rm, gm = [mask & field for mask in (body_mask, core_mask, rim, ring)]
        b, c, r, g = [stats(full, mask) for mask in (bm, cm, rm, gm)]
        paper_body = stats(paper, bm)
        delta = np.ptp(full[gm, :3], axis=1) - np.ptp(paper[gm, :3], axis=1)
        ring_delta = np.linalg.norm(full[gm, :3] - paper[gm, :3], axis=1)
        target = colorsys.rgb_to_hsv(*color)[0] * 360
        hue_distance = lambda value: abs((value - target + 180) % 360 - 180)
        # The paper has its own hue. Record the isolated halo too, but do not
        # substitute it for the displayed ring gate.
        halo = stats(pixels("reference_5_2_halo").astype(float) / 255, gm)
        metrics = dict(body=b, core=c, inner_2px=r, outer_4_14px=g,
                       paper_body=paper_body, body_paper_contrast=paper_body["luminance"] - b["luminance"],
                       core_area_ratio=float(cm.sum() / (silhouette & field).sum()),
                       rim_body_ratio=r["luminance"] / b["luminance"],
                       halo_chroma_delta_median=float(np.median(delta)), halo_chroma_delta_mean=float(delta.mean()),
                       ring_delta_e_median=float(np.median(ring_delta)),
                       body_hue_delta=hue_distance(b["hue"]), ring_hue_delta=hue_distance(g["hue"]),
                       isolated_body=stats(body, bm), isolated_core=stats(core, cm), isolated_halo=halo)
        # Accepted values (control tower, 2026-09-12). The boss core is the prescribed
        # orange BOSS_CORE tint, so its luminance/chroma gates differ from the player's
        # near-white core. Composite medians include the trailing-side alpha scale.
        low, high, chroma = (.40, .62, .45) if side == "player" else (.28, .48, .45)
        core_luminance_min, core_chroma_max = (.92, .30) if side == "player" else (.60, .60)
        gates = dict(body_chroma=b["chroma"] >= chroma,
                     body_luminance=low <= b["luminance"] <= high,
                     body_contrast=metrics["body_paper_contrast"] >= .25,
                     core_luminance=c["luminance"] >= core_luminance_min,
                     core_chroma=c["chroma"] <= core_chroma_max,
                     core_area=metrics["core_area_ratio"] >= .12,
                     ring_visible=metrics["ring_delta_e_median"] >= RING_DELTA_E_MIN,
                     body_hue=metrics["body_hue_delta"] <= 20)
        metrics["diagnostics_not_gated"] = dict(rim_body_ratio=metrics["rim_body_ratio"],
                                                halo_chroma_delta_median=metrics["halo_chroma_delta_median"],
                                                ring_hue_delta=metrics["ring_hue_delta"])
        metrics["gates"] = gates
        result["sides"][side] = metrics
        result["failures"].extend(f"{side}.{name}" for name, passed in gates.items() if not passed)
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--revision", choices=("batch6", "rev1", "rev2", "v3", "v4"), default="v3")
    parser.add_argument("--folders", nargs="*")
    args = parser.parse_args()
    # The QA wrapper keeps writing capture folders under the rev2 directory; v3 shares it.
    folder_revision = "rev2" if args.revision in PAINTED_REVISIONS else args.revision
    output = Path(__file__).resolve().parents[1] / (".godot/ember_batch6" + ("_" + folder_revision if folder_revision != "batch6" else ""))
    folders = [Path(name) for name in args.folders] if args.folders else [path.parent for path in sorted(output.glob("stutter_f_probe_ember_panel*/receipt.json"))]
    if ANALYSIS_OUT:
        output = Path(ANALYSIS_OUT)
    if args.revision in ("rev1", "rev2", "v3", "v4") and not args.folders:
        project = Path(__file__).resolve().parents[1]
        pins = {key: hashlib.sha256((project / path).read_bytes()).hexdigest() for key, path in (
            ("drawer_source_sha256", "scripts/hud/scoreboard_overlay_ember_panel_renderer.gd"),
            ("cache_source_sha256", "scripts/hud/ember_presentation_texture_cache.gd"))}
        if args.revision == "v4":
            pins["frame_source_sha256"] = hashlib.sha256((project / "scripts/hud/scoreboard_overlay_frame_renderer.gd").read_bytes()).hexdigest()
        admitted, superseded = [], []
        for folder in folders:
            receipt = json.loads((folder / "receipt.json").read_text())
            matches = all(receipt.get(key) == value for key, value in pins.items())
            if args.revision in PAINTED_REVISIONS:
                matches = matches and receipt.get("revision") == args.revision
            (admitted if matches else superseded).append(folder)
        print(json.dumps(dict(admission="exact current drawer and cache source hashes", pins=pins,
                              superseded_retained=[folder.name for folder in superseded])))
        folders = admitted
    assert folders, "No matching runtime captures; run the Vulkan QA wrapper first"
    for folder in folders:
        assert json.loads((folder / "receipt.json").read_text()).get("revision") == args.revision, ("revision mismatch", folder)
    results = [analyze(folder) for folder in folders]
    for folder, result in zip(folders, results):
        out_path(folder, METRICS_NAME).write_text(json.dumps(result, indent=2), encoding="utf-8")
    output.mkdir(parents=True, exist_ok=True)
    (output / METRICS_NAME).write_text(json.dumps(results, indent=2), encoding="utf-8")
    for result in results:
        print(json.dumps(result))
    failed = [result["folder"] for result in results if (result.get("rev2") or {}).get("failures")]
    print(f"EMBER_PANEL_PIXEL_QA_{'RED' if failed else 'OK'} runs={len(results)} failed={failed}")
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    main()
