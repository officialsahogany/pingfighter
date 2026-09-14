# RS-3 아이콘 v2 — 붉은 검기 후보

2026-09-14 사용자 확정: 한국어 초식명은 **검기파**, 비급명은 **검기파 비급**이다.
런타임 식별자와 자산 경로는 `ricochet_slash`를 유지한다.

정정된 RS-3(기력 90 / 쿨타임 7초 / 속도 25.35)의 오브·비급 v2 후보다.
관제탑의 착지 전 육안 검토 대상이며, 아직 최종 아트 승인을 주장하지 않는다.

| 후보 원본 1254×1254 RGBA | 런타임 256×256 RGBA |
| --- | --- |
| `viper_ricochet_slash_skill_orb_imagegen_v2.png` | `godot/assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v2.png` |
| `viper_ricochet_slash_manual_icon_imagegen_v2.png` | `godot/assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v2.png` |

내장 image_gen에 아래 v1 승인 원본을 직접 참조로 넣어 검기·반사 궤적만 주홍~진홍으로
편집했다. 오브의 남색 바탕·청색 테두리, 책의 구조·금색 장정·빈 표찰은 유지했다.
최초 RGB 출력과 후속 배경 제거 요청 모두 체커보드 픽셀을 반환했다. 지시문의
**같은 마스크** 조건에 따라 첫 출력의 RGB에 v1 승인 원본의 알파만 재사용했다.
색 변환이나 새 마스크 생성은 수행하지 않았다. 원본의 알파 바이트가 v1과 정확히
일치하고, 런타임 네 모서리 알파가 모두 0임을 수치로 검증했다.

마스크 결합: `ffmpeg -i generated_rgb.png -i accepted_source.png -filter_complex "[1:v]alphaextract[a];[0:v][a]alphamerge,format=rgba"`.
이후 `godot/tools/prepare_ricochet_slash_icons.ps1`의 기존 Lanczos 규격을 적용했다.
런타임 v1 PNG·`.import`·manifest는 제거했으며 아래 역사적 v1 후보 원본은 마스크/
구도 출처로 보존한다. v2 manifest는 각 PNG 옆에 생성한다.

| 출력 | image_gen 원본 파일 / SHA-256 |
| --- | --- |
| 오브 | `exec-8140487c-8810-48f3-811a-2d2c3bc17e8a.png` / `9d05599f5d16aed6c8dc5e773aef4ad2e34e94b567b12363e11177fe41129175` |
| 비급 | `exec-3743d850-8555-4096-bcb3-8bf071ea53fb.png` / `ab86d644a53b3391871e1e5de0a71c07103144788110b9a0387529cf704f647b` |

생성 파일의 보관 루트는 `C:/Users/woduq/.codex/generated_images/01a09c9d-7e7b-7453-9eca-5af2a391ace1/`이다.
생산 경로 등록·에디터 포커스 재임포트·32/96px v1/v2 비교 및 최종 해시는
`docs/qa_evidence/ricochet_slash_20260914/rs3_report.md`에서 확인한다.

## RS-3 생성 프롬프트

### 오브

Edit the attached existing Korean fantasy game SKILL ORB icon. Deliver a single transparent RGBA square PNG, 1254x1254 if possible. STRICT localized palette edit: preserve the exact circular silhouette, size, framing, blue/cyan metallic outer rim, dark navy inner background, the large curved crescent slash at lower right and the zigzag ricochet trajectory positions. Change ONLY the steel/icy white-blue blade, zigzag trails and their associated small sparks into a vivid vermilion-to-crimson red family: body Color(1.0,0.34,0.26), trails (1.0,0.22,0.18), pale warm red bright cores and red outward glow. Keep the original navy background and cyan outer rim unchanged. Preserve all composition and the existing alpha silhouette. Clear strong red zigzag readable at 32px. No purple, no letters, no numbers, no new object, no checkerboard pixels, no opaque square background; outside the round orb must be genuinely transparent. This is a color revision of an accepted icon, not a redesign.

### 비급

Edit the attached accepted Korean fantasy martial arts MANUAL BOOK icon. Deliver a single transparent RGBA square PNG, 1254x1254 if possible. STRICT localized palette edit: preserve exact book structure, pose, shape, framing, scale, navy textured cover, gold decorative border, gold bindings, gold page edges and fully blank gold title plaque. Change ONLY the central cover emblem's silver/icy-white blade crescent, zigzag ricochet trajectory and its tiny sparks into vivid vermilion-to-crimson red matching blade Color(1.0,0.34,0.26) and trails (1.0,0.22,0.18), warm pale-red core with restrained red outward glow. Keep the emblem geometry and dark blue round emblem ground unchanged. Do not recolor the gold book elements or navy cover. Preserve the same exterior alpha silhouette. No purple, no text, no numerals, no new object, no checkerboard pixels; outside the book must be genuinely transparent. Red ricochet symbol must read at 32px. This is a cover-emblem color revision only, not a redesigned book.

## RS-1 아이콘 v1 — rev1 승인 및 런타임 납품 이력

런타임 id는 `ricochet_slash`, 표시 이름은 `반탄검기(가칭)`이다. 지시문 RS-1 rev1에서 관제탑이 두 v1 후보를 승인했다. 이 폴더의 승인 원본을 보존하고, 코드에 등록된 경로에 256×256 런타임 PNG를 납품한다.

| 후보 | 내용 |
| --- | --- |
| `viper_ricochet_slash_skill_orb_imagegen_v1.png` | 기존 월담야습 오브의 원형 테두리·남색 바탕을 참고한 강철빛 검기와 벽 반사 궤적 |
| `viper_ricochet_slash_manual_icon_imagegen_v1.png` | 기존 세린 비급 책의 각도·금색 장정·빈 표찰을 참고한 같은 검기 문양 |

생성 도구: 내장 imagegen. 승인 원본은 실제 alpha가 있는 RGBA 1254×1254다. `godot/tools/prepare_ricochet_slash_icons.ps1`이 기존 월담야습 manifest의 ffmpeg Lanczos 규격으로 오브를 256×256, 비급을 248×248로 축소해 투명 256×256 캔버스 중앙에 배치한다. 승인된 테두리·그림·alpha를 보존하며 새 그림을 생성하지 않는다. 생성·후처리·해시는 런타임 PNG와 같은 이름의 `_manifest.json`에 기록한다.

오브 프롬프트 요지: 제공된 월담야습 원형 아이콘의 테두리와 남색 바탕을 유지하고, 인물·벽·불꽃 대신 차가운 은백색 초승달 검기 하나와 꺾인 반사 궤적을 그린다. 보라색·글자 없이 바깥은 투명하게 만든다. 최초 RGB 체커보드 출력은 폐기했고, 외부 배경만 실제 투명 alpha로 다시 편집한 결과를 이 폴더에 보관했다.

비급 프롬프트 요지: 제공된 남색·금색 세린 비급 책의 구조와 빈 표찰을 유지하고, 표지 문양만 은백색 검기와 지그재그 반사 궤적으로 바꾼다. 인물·벽·불꽃·글자는 없고 배경은 투명하게 만든다.

납품 목적지:

- `godot/assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v1.png`
- `godot/assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v1.png`

검기·버스트·반사 스파크용 신규 비트맵은 생성하지 않았다. 현재 런타임은 월담야습의 기존 텍스처와 ImpactFlareTextureCache를 재사용한다. 셰이더·파티클 마감은 착지 후 Claude 후속 범위다.
