# 지시문 상단 통합 띠(top bar) 크롬 — 금화·무혼 이관 + 불씨 점수판 디자인 승격 (Codex, 배치 5)

발행: 관제탑 2026-09-11. 기준 HEAD `c6a252ede`(배치 4 착지). 격리 워크트리 신규 `codex/ember-top-bar-chrome-20260911`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치 커밋 후 보고. 전투 규칙·판정·이동·스킬 무변경.
레인: 비트맵 생성·누끼·배치·임포트·프리웜·런타임 배선 = Codex. 아트 방향·프롬프트·팔레트·수락 리뷰 = 관제탑(Claude).
스킬 규약 `.claude/skills/ui-hud-generation/SKILL.md` 를 먼저 읽는다(크로마키·누끼·앵커 핸드오프·`.import` 사이드카 게이트).

**두 단계로 진행하고 A 와 B 사이에 관제탑 수락 게이트가 있다.** A 의 후보 PNG 를 보고 관제탑이 수락하기 전에는 B 를 시작하지 않는다
(CLAUDE.md: 후보 아트는 명시적 수락 없이 승격하지 않는다).

## 사용자 요구(레퍼런스 그림 기준)

1. 금화·무혼 HUD 를 상단 미니 불씨 점수판 **왼쪽**에 붙인다(지금은 좌측 필러 위 별도 위치).
2. 점수판 HUD 를 레퍼런스처럼 승격한다 — 통화 명판·불씨 줄·중앙 판이 **한 벌의 가로 띠**로 읽히게.

## 조사 결과 (실제 확인)

- 상단 레터박스 높이 = `battle_view_layout.build_game_layout` 의 `GAME_RENDER_MARGIN_Y_RATIO 0.065`(최소 30).
  1920x1080 → **64px**, 2020x1246 → 74, 760x750 → 45, 2560x1440 → 86. 레퍼런스 띠 높이(약 6.4%)와 일치한다. 띠는 이 밴드를 채운다.
- 좌우 필러 폭 = `game_offset.x`: 1080p 478, 760x750 **46**. 즉 작은 창에서는 필러 위 명판 자리가 없다.
- 현재 미니판 = `scoreboard_top_mini_renderer.draw` 의 `box_rect`(높이 `min(41*scale, offset.y*0.86)`, 폭 = 높이 x `BOARD_ASPECT 3.585`), 크롬은
  `scoreboard_top_mini_normal_chrome_renderer` 가 `scoreboard_top_mini_hwangyeok_frame_v1.png`(1176x328) + glow + `KNOT_SOURCE_RECT` 로 그림.
  숫자는 `scoreboard_top_mini_hwangyeok_digits_v4.png` 붓글씨 아틀라스(절차 배치). 텍스처 준비 판정 `are_hwangyeok_textures_ready()`, 없으면 절차 폴백.
- 불씨 줄 = `ember_top_mini_row_renderer`(받침 레일 + 불꽃, 절차). `box_rect` 좌우로 자란다. 플레이어 최대 12칸.
- 금화·무혼 = `stage1_pillar_ui_renderer.build_currency_hud_layout` → 좌측 필러 `game_offset.x - gap` 우측 정렬, 필러가 좁으면 플레이필드 안(inside).
  드로우 `draw_gold_hud` → `_draw_gold_hud` / `_draw_muhon_hud`. 컨텍스트는 `stage1_pillar_hud_scene_drawer._draw_gold_hud`(:555 부근).
- 미니판은 리테인드 호스트(`scoreboard_top_mini_retained_host`) 안이라 정지 픽셀은 재발행 0. 상태 키에 `texture_ready` 가 이미 들어 있다.
- 폭 계산(1080p): 플레이필드 965, 판 186, 편당 여유 390. 플레이어 12칸 x 피치 28 = 337 → **명판이 플레이필드 폭 안에 들어오면 12칸이 안 맞는다.**
  따라서 통화 명판은 **플레이필드 바깥(좌측 필러 위 레터박스)** 에 둔다. 레퍼런스도 그렇게 그려져 있다.

## 아트 방향 (관제탑, 레퍼런스에서 가져올 것과 버릴 것)

가져온다: 한 줄로 이어진 어두운 칠기 띠, 금 필리그리 테두리, 좌측 통화 명판(어두운 홈 + 얇은 세로 구분선), 명판과 줄 사이 사슬 고리 장식,
중앙 판 위 매듭/방울 장식, 우측 부적 명판(장식), 양 끝 모서리 명판. 색 = 배경 칠기 흑갈, 금박 테두리, 진사(주홍) 매듭, 청옥 점 소량.
버린다: 레퍼런스의 불꽃 5개(런타임 절차 드로우가 그린다), 숫자 8/5(붓글씨 아틀라스가 그린다), 금화·무혼 숫자와 아이콘(런타임이 그린다),
고양이 상·양쪽 필러 벽·하단 HUD(범위 밖). **비트맵에 글자·숫자·아이콘·불꽃을 넣지 않는다.**
띠는 환격전 언어(칠기·먹·한지·황동·옥·진사)로 그린다. 다른 게임 UI 를 그대로 베끼지 않는다. 네온·SF 금지.

## A. 자산 생성 (imagegen, 관제탑 수락 게이트까지)

**구역 5개, 한 장으로 설계하고 런타임이 슬라이스한다.** 왼쪽부터:
`[L-plaque 통화 명판] [L-rail 플레이어 불씨 홈] [BOARD 중앙 판] [R-rail 보스 불씨 홈] [R-plaque 부적 명판]`
- L-rail / R-rail 은 **반복 가능한 무늬**로 그린다(가로로 늘려도 깨지지 않게). 안쪽은 불꽃 받침이 앉는 어두운 홈. 핍 개수를 그려 넣지 않는다.
- BOARD 는 현재 미니판 비율(3.585:1)에 맞춘 어두운 숫자창 2개 + 가운데 구분 기둥 + 위 매듭. 숫자창은 완전 투명 또는 균일한 아주 어두운 면.
- L-plaque 안쪽은 어두운 균일 홈(통화 텍스트·아이콘이 위에 올라간다) + 가운데 얇은 세로 구분선. 폭은 BOARD 폭의 약 1.1배.
- R-plaque 는 장식만(부적 문양). 폭은 L-plaque 와 같게(대칭 실루엣, 내용만 다름).
- 소스 해상도 약 **2048 x 384**, 띠 본체는 세로 중앙 약 200px 밴드, 상하좌우 여백 넉넉히. 정확한 해상도는 도구가 허용하는 가장 가까운 값.
- 배경 = 완전 평탄 `#00ff00`. 띠 안에 `#00ff00` 사용 금지. 그림자·바닥면·워터마크 금지.

**프롬프트(관제탑 작성, 그대로 사용하고 변형은 보고):**

```text
Create one wide, single-piece top HUD bar for the game 환격전 on a perfectly flat solid #00ff00 chroma-key background for background removal.

The bar is Korean-fantasy UI chrome: dark lacquer body, thin aged-gold filigree edges, cinnabar knot accents, a few small jade studs, restrained highlights. It must read as one continuous horizontal bar, not separate panels. Original to 환격전, not Diablo, not generic fantasy, no neon, no sci-fi.

Composition from left to right, all joined by the same lacquer body:
1) a left rectangular plaque with a recessed dark inner well and one thin vertical gold divider in its middle;
2) a short chain-link ornament joining the plaque to a long recessed dark channel (a shallow groove where small flames will sit later, leave it empty);
3) a central scoreboard panel about 3.6 times wider than tall, with two recessed dark rectangular number windows separated by a slim gold post, and a small knot or bell ornament rising above its top edge;
4) another long recessed dark channel mirroring the left one, joined by a chain-link ornament;
5) a right rectangular plaque of the same size as the left one, decorated with a talisman motif but with no legible characters.
Small corner plaques at both far ends. Tassel hints are allowed only if they stay inside the bar height.

The two long channels must be simple repeating patterns so they can be stretched horizontally. The number windows and plaque wells must be uniform dark surfaces or fully transparent. No text, no numbers, no icons, no flames, no coins, no characters, no gameplay, no watermark, no cast shadow, no floor plane. Background exactly flat #00ff00 with no gradient. Do not use #00ff00 inside the bar.
```

후보 2~3장 생성 → 스킬 §4 누끼(`chroma_key.py`, green) → `images/ui/hud/top_bar_chrome_imagegen_c0N_source.png` / `_alpha.png` 로 보존.

**A 단계 측정·보고(스킬 §5):** 알파 bbox, 5구역 소스 rect, L/R-rail 의 반복 단위 폭, BOARD 숫자창 2개 rect·구분 기둥 x, L-plaque 홈 rect·구분선 x,
매듭 장식 rect(띠 위로 얼마나 솟는가), 모서리 명판 rect. 검은 배경·밝은 배경 미리보기 각 1장. 관제탑에 후보 파일 경로와 측정표를 보고하고 **멈춘다.**

## B. 런타임 (관제탑 수락 뒤)

원칙: **띠 하나가 시각 정본**이고, 런타임은 반복 구간만 늘린다. 기존 `frame_v1` 조각을 띠 밑에 겹치지 않는다(스킬 §7 문구).

1. 자산 착지 `godot/assets/ui/hud/top_bar_chrome_imagegen_v1.png`, VRAM 압축 임포트, `.import` 사이드카 + `.godot/imported` ctex 확인(스킬 §7 게이트).
   에디터 열려 있으면 headless `--import` 금지 — 파일 교체 후 포커스 재임포트를 폴링(AGENTS).
2. 경로 상수 `battle_core_texture_paths.gd` 에 추가, `ProjectResourceLoader` 캐시 경로로 프리웜(`scoreboard_top_mini_renderer.peek_hwangyeok_textures` 와 같은 사다리).
   `are_hwangyeok_textures_ready()` 에 띠 텍스처를 포함하고, 없으면 **현행 모습으로 폴백**(회귀 0).
3. 띠 rect 계산 — `scoreboard_top_mini_renderer.draw` 가 `box_rect` 를 구한 직후:
   - 높이 = `game_offset.y * 0.92` 내에서 소스 비율 유지, 세로 중심 = 레터박스 중앙(`box_rect` 도 같은 중심으로 재정렬).
   - 중앙 구간(L-rail + BOARD + R-rail) 폭 = `game_size.x`(플레이필드 폭). BOARD 는 `box_rect` 에 맞추고 rail 은 남는 폭으로 **가로 스트레치**.
   - 명판 2개는 플레이필드 바깥(필러 위)으로 뻗는다. **`game_offset.x` 가 명판 폭 + 여백보다 작으면 명판을 그리지 않는다**(760x750 = 46px 는 미달).
   - 그리기 순서(같은 리테인드 호스트): 띠 → 통화 텍스트·아이콘 → 불씨 받침 → 불꽃 → 붓글씨 숫자 → glow.
4. 통화 이관 — `build_currency_hud_layout` 에 새 앵커 입력 `context.top_bar_currency_rect`(L-plaque 홈의 화면 rect). 있으면 금화|무혼을 그 안에
   구분선 기준 좌우 배치. 없으면(명판 미표시·텍스처 부재) **현행 로직 그대로**. `stage1_pillar_hud_scene_drawer._draw_gold_hud` 가 rect 를 넘긴다.
   통화 드로우가 미니판 리테인드 호스트 밖(필러 캔버스)에서 돈다면 매 프레임 드로우다. **현행과 같은 케이던스면 수용**하되, 띠 안에 들어오면서
   호스트로 옮길 수 있으면 옮기고 상태 키에 금화·무혼 값을 추가한다(GRT-020). 옮기지 않기로 하면 근거를 보고.
5. 불씨 줄 — `ember_top_mini_row_renderer` 의 받침 레일(`build_socket_geometry` 의 rail plate 2장 + 끝 캡)은 띠가 있을 때 **끄고** 받침(소켓)과
   실루엣·불꽃은 그대로 띠의 홈 위에 그린다. 띠 없으면 현행 레일 유지. 홈의 세로 중심에 소켓 y 를 맞춘다(`layout.anchor.y` 보정 1곳).
6. 숫자 — 붓글씨 아틀라스는 그대로. 숫자창 rect 를 띠의 측정값에서 파생해 `_get_score_layout` 에 넘긴다.
7. 예산 — 띠는 `draw_texture_rect_region` 5~7회(구역별). 미니판 호스트는 정지 픽셀이라 상시 비용 아님. 줄 예산 40 유지.
   상태 키 추가 입력: 띠 텍스처 준비, 명판 표시 여부, (호스트로 옮기면) 금화·무혼 값.
8. 폴백 3종을 씰로 봉인: (a) 텍스처 부재 → 현행 픽셀과 동일, (b) `game_offset.x` 미달 → 명판 없음 + 통화 inside 폴백, (c) `game_offset.y < 20` → 전부 없음.

## 계약 (깨면 반려)

11인자 위임 고정(`stakes` 확장으로만) · 상태 키 누락 금지(GRT-020) · 정지 재발행 0 · 배치 1 훅 이름·인자 유지 ·
드로우 경로 동기 로드·이미지 스캔 금지(GRT-003) · 큰 시트는 VRAM 압축(AGENTS) · 스크린-공간 호스트가 플레이필드 클립을 받지 않는지 확인(GRT-045; 띠는 레터박스에 그린다).

## 게이트 (B)

스모크 `ember_top_mini_row_smoke`·`ember_round_presentation_smoke`·`ember_scoreboard_currency_smoke` + 리테인드 호스트 씰 + 폴백 씰 3종.
경고 스캔(접촉 전수), 헤드리스 로드, `diff --check`, CI/pre-push 락스텝. 캡처 3해상도 x (7/7·4/7·12/12·8/12·차감·0 도달·통화 표시·명판 미표시 760x750).
**픽셀 정합 캡처**: 띠의 숫자창 안에 숫자가, 홈 안에 소켓이, 명판 홈 안에 통화가 들어가는지 확대 캡처로 증명.

## 범위 밖

좌우 필러 벽 아트, 하단 HUD, 고양이 상 등 레퍼런스의 나머지 요소, 지도 화면, 정산, 새 효과음.

## 보고

A: 후보 PNG 경로(source/alpha)·측정표·미리보기 2장. **여기서 멈추고 수락 대기.**
B: 변경 파일별 이유, 폴백 3종 씰 라인, 상태 키 추가 항목, 캡처, 브랜치 tip SHA.
