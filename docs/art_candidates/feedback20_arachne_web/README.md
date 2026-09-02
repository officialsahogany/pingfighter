# Feedback20 DD1 거미줄 텍스처 후보

- 상태: `approval_pending`
- 런타임 연결: `false`
- 생성 방식: Codex 내장 ImageGen (`stylized-concept`)
- 후보 파일: `arachne_web_texture_candidate_v1.png`
- 크기: 1254x1254 RGBA PNG
- SHA-256: `24AAC2CC23D58A0F09A9932CD89773B1ABEA276E3009060B820740052DF573E6`
- 알파 QA: `Format32bppArgb`, 네 모서리 alpha `0,0,2,0`

현재 production의 붉은색/노란색 동심원 거미줄 캡처는 편집 대상이 아니라 피해야 할
형태를 고정하는 anti-reference로만 사용했다. 후보는 자연스러운 비대칭 방사실과
처진 나선실을 목표로 했으며, 승인 전에는 import, renderer, shader, collision 경로에
연결하지 않는다. 내부 실 사이의 옅은 막 밀도는 미감 승인 시 함께 확인해야 한다.

불투명 checkerboard가 픽셀에 구워진 시안은 alpha QA에서 탈락시켜 저장소 후보에서
제외했다.

## 최종 생성 프롬프트

```text
Use case: stylized-concept
Asset type: transparent 2D game VFX texture for a spiderweb floor hazard
Primary request: one high-quality natural orb spiderweb, seen perfectly top-down, with irregular radial anchor threads and gently sagging spiral capture threads; organic hand-spun asymmetry and subtle strand thickness variation; believable intersections and tension, not a geometric diagram
Scene/backdrop: genuinely transparent background with preserved alpha; no surface, no shadow plate, no checkerboard
Subject: a single complete circular-ish spiderweb centered in the square canvas, filling about 84% of the canvas with generous transparent margin; all strands connected and readable at small game size
Style/medium: painterly-realistic game VFX texture, fine silk fibers with a bright silver-white core and restrained cool-blue pearlescent highlights; tiny sparse dew glints that add texture without becoming beads
Composition/framing: top-down orthographic, centered, balanced overall silhouette but visibly organic and imperfect; the web must remain legible when scaled to roughly 100 pixels diameter
Lighting/mood: subtle spectral sheen suitable for additive glow on a dark Korean-fantasy arena; luminous thread cores without a baked halo disk
Color palette: neutral ivory and silver-white with very restrained pale blue highlights; no red, no yellow, no gold
Materials/textures: delicate fibrous silk, occasional split filaments, varied opacity along strands, clean soft antialiased alpha edges
Constraints: actual transparent PNG alpha; no text; no watermark; no spider; no insects; no frame; no background; no floor; no circular plate; no cropped strands; no disconnected decorative marks
Avoid: perfect concentric circles, evenly spaced rings, eight identical spokes, radar-target geometry, mandala symmetry, thick rope, cartoon icon, neon disc, radial HUD reticle, red or yellow strands
```
