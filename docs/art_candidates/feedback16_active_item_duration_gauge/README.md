# Feedback16 T5 지속형 액티브 게이지 HUD 아트 후보

Status: **approved / runtime wired (2026-09-01)**.

관제탑 승인에 따라 생산 HUD는 이 후보를 VRAM 압축 텍스처로 프리웜하고,
측정 앵커로 자른 bar/collar 조각을 기존 `150x12` 라이브 채움 위에 그린다.
절차 프레임은 승인 텍스처가 없거나 프리웜되지 않은 경우의 완전한 폴백으로
유지한다.

## Candidate

- Review PNG:
  `images/ui/hud/active_item_duration_gauge_frame_imagegen_v1_candidate.png`
- Mode: built-in `image_gen`, `stylized-concept`
- Layout reference: `D:\tmp\fb16_ref\image5.png`
- Live production owner:
  `godot/scripts/items/active_item_timer_gauge_renderer.gd`
- Preserved live contract: `150x12` timer channel, live remaining-ratio fill,
  active-item icon selected by the existing runtime context, and shared vertical
  stack ownership.

The candidate is a static chrome source only. The circular aperture and the
entire bar channel are transparent so runtime can continue drawing the live icon
and fill independently. Use this HUD PNG as the single visual source after
approval; runtime may slice or scale repeatable regions, but should not mix old
HUD chrome underneath it.

## Alpha and source-anchor QA

- source size: `2103x748`
- alpha bounds: `x=61..2038`, `y=23..656`
- transparent margins: left/right `61/64`, top/bottom `23/91`
- all four corner alpha values: `0`
- icon aperture rect: `x=141, y=209, w=254, h=248`
- icon aperture center: approximately `(267.5, 333.0)`
- timer channel rect: `x=497, y=275, w=1449, h=124`
- uniform preview scale for a `150px` inner width: approximately `0.1035`
- resulting full preview: approximately `218x77`
- resulting icon aperture: approximately `26x26`
- resulting inner channel: approximately `150x12.8`

The approved source remains at review resolution; the runtime uses measured
regions instead of resampling the full 2103x748 canvas.

## Approved runtime promotion

- Runtime PNG:
  `res://assets/ui/hud/active_item_duration_gauge_frame_imagegen_v1.png`
- SHA-256:
  `D26A81B65703FAF6DBC6774B38037311E25391B8800F45729100281C1A1A2FAC`
- Import: `compress/mode=2`, `compress/high_quality=true`, mipmaps disabled,
  `metadata.vram_texture=true`; both BPTC and ASTC `.ctex` destinations were
  materialized by an editor-owned GUI import.
- Bar source region: `Rect2(459, 190, 1580, 290)`. It is non-uniformly scaled
  so the measured source channel maps exactly onto the live `150x12` channel.
- Collar source region: `Rect2(61, 130, 430, 400)`. It is uniformly scaled so
  the measured icon aperture is `22px` high; the live item icon is drawn at
  `18x18` on the measured aperture center.
- Runtime draw order: live channel background and ratio fill, bar slice, collar
  slice, then live item icon. The collar is the seam-covering top layer and no
  legacy procedural chrome is mixed below the accepted PNG.
- At stack row zero, the merged chrome bounds are approximately `202x35.5` at
  `x=551.9..753.6`, `y=709.6..745.1` in the `760x750` playfield.
- Duration gauges reserve a two-row (`36px`) stack pitch. Mixed one-row and
  two-row gauges use the maximum adjacent span, so activation order cannot make
  their bounds overlap.
- Production owner:
  `res://scripts/items/active_item_timer_gauge_renderer.gd`; the seven duration
  paths are magnet field, doping potion, holy barrier, dash boost, vitamin pill,
  strange vial, and long boost.

## Final prompt

```text
Use case: stylized-concept
Asset type: compact game HUD duration-gauge chrome candidate for the Korean-fantasy game 환격전
Input image: Image 1 is the current in-game duration gauge, used only as a layout and scale reference; redesign the chrome rather than reproducing the blue sci-fi style.
Primary request: create one clean, production-ready horizontal duration-gauge frame asset with a circular empty item-icon collar integrated at the left and a long empty recessed bar channel extending to the right. The live game will draw the item icon and time fill separately, so both the circular icon aperture and the entire inner bar channel must remain genuinely transparent/empty.
Style/medium: crisp hand-painted 2D game UI chrome, original 환격전 Korean-fantasy material language: dark black lacquer and ink, warm hanji undertones, aged brass edges, restrained jade and cinnabar seal accents, subtle spirit-light highlights.
Composition/framing: orthographic flat UI asset, roughly 5:1 overall silhouette, compact and legible when downscaled to about 190 by 36 pixels; perfectly horizontal; circular collar on the far left connected seamlessly to a slim rectangular bar frame; symmetric clean bevels; generous transparent padding around the whole asset.
Lighting/mood: restrained premium glow only on the rim, not inside the empty channel.
Constraints: genuinely transparent background; transparent circular icon aperture; transparent inner bar channel; no filled gauge value; no item icon; no ticks covering the fill channel; no text; no numbers; no characters; no gameplay scene; no logo; no watermark; no cast shadow; no floor plane. Keep edges crisp and avoid tiny noisy ornament that disappears at runtime size.
Avoid: cyberpunk, neon sci-fi, blue arcade chrome, Diablo motifs, oversized flourishes, asymmetrical perspective, baked fill, baked icon, opaque background.
```
