# [작업지시서] 상단 미니 전광판 → 환격전 편액 리스킨

> **이 문서는 그대로 Codex에 붙여넣는 실행 지시서다.**
> 설계 근거·실측 원본·비율표 전문은 `docs/scoreboard_top_mini_hwangyeok_board_restyle_codex_handoff.md`
> (rev3, 이하 **[SPEC]**). 이 문서는 그 SPEC에서 **실행에 필요한 것만** 뽑고,
> 재유도하면 틀리기 쉬운 상수를 전부 인라인했다. **상수를 다시 계산하지 마라.**
>
> 작업 디렉터리: `d:\main\bosspong` / 대상: `godot/` (Godot 4)
> 결정 3건은 전부 확정됨 — 물어보지 말고 진행할 것(§1).

---

## 1. 확정 사항 (질문 금지)

- **한국화 확정.** 중국 매듭 → **노리개 매듭**, 붉은 술 → **절제된 오방색 술**
  (주朱 주조 + 2색 악센트, 5색 나열 금지), 칠보 당초문 → **단청 머리초(연화·주화문)**,
  여의두 캡 → **궁궐 현판식 초각(草刻)**.
  **봉황 피니얼 + 놋쇠·옻칠·청적 팔레트는 유지.**
- **콜론(`:`) 제거 확정.** 중앙 오너먼트 컬럼이 대체한다.
- **듀스 = 기존 화염/엠버 오버레이 재사용 확정.** 듀스 전용 프레임 아트는 만들지 마라.
- **최우선 제약: 실치수 212x59에서 읽혀야 한다.** 미적 완성도보다 §3 예산표가 우선.

---

## 2. 산출물

**신규 에셋 3장** (전부 `godot/assets/ui/hud/`)

| 파일 | 크기 | 내용 |
|---|---|---|
| `scoreboard_top_mini_hwangyeok_frame_v1.png` | 1176 x 328 | 프레임 크롬 전체(정적) |
| `scoreboard_top_mini_hwangyeok_glow_v1.png` | 1176 x 328 | A에서 금속 부위만 딴 발광 마스크 |
| `scoreboard_top_mini_hwangyeok_digits_v1.png` | 1280 x 256 | 숫자 아틀라스 10칸 x 2행(몸통/코어) |

**변경 파일**

```
godot/scripts/core/battle_core_texture_paths.gd          경로 상수 3개 추가
godot/scripts/core/battle_resources.gd                   텍스처 스펙 등록
godot/scripts/core/battle_pso_prewarmer.gd               프리웜 등록
godot/scripts/hud/scoreboard_renderer.gd                 상태 키에 texture_ready 추가
godot/scripts/hud/scoreboard_top_mini_renderer.gd        BOARD_ASPECT + 박스 147x41 + 밴드 클램프
godot/scripts/hud/scoreboard_top_mini_normal_chrome_renderer.gd   절차 드로우 → A/B 텍스처
godot/scripts/hud/scoreboard_top_mini_normal_renderer.gd          레이아웃 비율화 + 콜론 제거
godot/scripts/hud/scoreboard_top_mini_normal_decoration_renderer.gd  절차 핍 제거(스파클만 유지)
godot/scripts/hud/scoreboard_top_mini_deuce_renderer.gd  A/B 공유 + 숫자만 아틀라스로 교체
godot/scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd     [신규]
godot/scripts/hud/scoreboard_top_mini_text_renderer.gd   ⚠️건드리지 말 것(폴백으로 존치)
godot/tests/scoreboard_top_mini_hwangyeok_restyle_smoke.gd        [신규] 씰 4종
```

⚠️ **`scoreboard_top_mini_text_renderer.gd`(7세그먼트)를 삭제하지 마라.** 텍스처
미준비 프레임용 폴백이다.

---

## 3. 인라인 상수 (재계산 금지)

### 3.1 박스 지오메트리

```gdscript
# scoreboard_top_mini_renderer.gd
const BOARD_ASPECT := 3.585          # 레퍼런스 1277x356 실측
# 현행 146x38(=3.842) → 147x41(=3.585)로 교체
box_height = max(30.0, floor(41.0 * scale_factor))
box_height = min(box_height, game_offset.y * 0.86)      # ⚠️신규 밴드 클램프
box_width  = box_height * BOARD_ASPECT
# scale_factor = game_size.x / 760.0 (gameplay_width)
# 게이트 유지: game_offset.y < 20.0 이면 return
```

### 3.2 보드 내부 비율 (bbox 0~1) — 레이아웃 단일 소스

| 요소 | x 범위 | y 범위 |
|---|---|---|
| 좌측 외곽 크롬 | 0.000 ~ 0.133 | — |
| **좌 패널 내부** | **0.133 ~ 0.422** | **0.225 ~ 0.789** |
| 중앙 오너먼트 컬럼 | 0.422 ~ 0.577 | — |
| **우 패널 내부** | **0.577 ~ 0.865** | **0.225 ~ 0.789** |
| 우측 외곽 크롬 | 0.865 ~ 1.000 | — |
| 상단 레일 | — | 0.059 ~ 0.194 |
| 하단 레일 | — | 0.817 ~ 1.000 |

숫자: **캡 높이 = 패널 내부 높이 x 0.88**  (초판 0.80 → 정정, SPEC §3.1), 폭/높이 = 0.74, 패널 내부 rect 중심 정렬.
2자리 총폭은 패널 내부 폭 x 0.88 이내(검산: 여유 있게 통과).

### 3.3 런타임 실치수 = 아트 가독 예산 ⚠️

| 요소 | @212x59 (기본 창) | @366x102 (4K) |
|---|---|---|
| 보드 전체 | 212 x 59 | 366 x 102 |
| **머리초 띠(한쪽)** | **13 x 33** | 23 x 58 |
| 패널 내부(잠금 기준) | 61 x 33 | 106 x 58 |
| 중앙 오너먼트 컬럼 | 33 x 59 | 57 x 102 |
| **노리개 매듭 메달리온** | **지름 10** | 지름 17 |
| 상단 레일 | 212 x **8.0** | 366 x 13.8 |
| **하단 레일**(회문 브래킷) | 212 x **10.8** | 366 x 18.7 |
| 숫자 캡 높이(0.88) | 28 | 49 |

**여기서 나오는 강제 규칙:**
1. **소스 최소 획 두께 12px** (1176→212 축소배율 1/5.55, 화면 2px 보장선 11.1px).
2. 머리초 띠 = 소스 74x185px 안에 **굵은 연화 1모티프**(최대 2단). 반복 당초문 금지.
3. 노리개 매듭 = 화면 지름 10px → 내부 꼬임 버리고 **굵은 실루엣 + 하이라이트 1~2획**.
4. 회문 브래킷 = 세로 10px → 굴곡 3~4회, 획 2px 상한.
5. 오방색 술 = 13px 폭 → 주朱 주조 + 악센트 2색까지.
6. **판정은 소스가 아니라 212x59 축소본으로 한다.**

### 3.4 팔레트

```
놋쇠 금       #c9973f ~ #e8c66a   (하이라이트 #f2cd71)
옻칠 목재     #1c1b20 / #1b1617
패널 바탕     #0f1015 ~ #101015
단청 청록     #185f6c
단청 주(朱)   #98270a
청 숫자       코어 #ffffff / 몸통 #90e0f0~#d0f0f0
적 숫자       몸통 #f0b0b0~#f0d0d0 / 엣지 #ed4c4c / 심부 #802020
```

---

## 4. 실행 순서

### S1. 에셋 A 생성 (프레임 크롬)

도구 = Gemini MCP `mcp__gemini__gemini-generate-image`.
⚠️ **장변 2048 금지** — 다음 요청이 many-image로 실패한다(세션 히스토리 트랩).
`1536` 이하로 뽑을 것. 권장 캔버스 `1536 x 428`.

프롬프트 **그대로 사용**:

```
A Korean traditional palace plaque (편액) styled horizontal scoreboard frame,
game HUD asset, orthographic front view, perfectly bilaterally symmetric.

Wide horizontal board with a 3.585:1 aspect ratio. Structure, left to right:
gilt bronze phoenix-tail finial protruding beyond the frame — a dancheong
meoricho band (bold single lotus/red-blossom motif, jade-green and vermilion
mineral pigment) — a deep near-black navy panel bay with very faint ink cloud
motifs and a thin gold meander border — a central vertical ornament column —
a mirrored panel bay — mirrored meoricho band — mirrored phoenix finial.

The central ornament column, top to bottom: a carved palace-plaque scroll
crest cap in gilt bronze, a slender gold rod, a bold Korean norigae knot
medallion, a short restrained obangsaek tassel (vermilion dominant with two
small jade and gold accents only), and a small base bracket.

Top and bottom rails are black lacquered wood with brass rims; four bold gold
meander corner brackets on the bottom rail.

CRITICAL — this asset is displayed as small as 212x59 pixels. Every motif must
read at that size: use BOLD, SIMPLE, WIDELY-SPACED ornament. Minimum stroke
width 12 pixels at this canvas resolution. No fine filigree, no dense scrollwork,
no hairline engraving, no tiny repeated patterns.

Palette: brass gold #c9973f to #e8c66a with #f2cd71 highlights, black-brown
lacquer #1c1b20, panel field #0f1015, jade #185f6c, vermilion #98270a.

Background: perfectly flat solid magenta #ff00ff, filling the entire canvas
edge to edge. No wall, no stone, no shadow, no vignette, no gradient, no glow
outside the frame. No numbers, no text, no letters, no characters of any kind.
Even frontal lighting. Sharp, clean, game-ready.
```

**S1 DONE 조건**
- 마젠타 크로마키 누끼 완료, 알파 코너 4곳 투명, 알파 bbox가 캔버스 엣지에서 ≥4px
- 어두운/밝은 배경 양쪽에서 마젠타 프린지 0
- `1176 x 328`로 정규화
- **좌우 미러 대칭** (스코어 좌우 교체 시 위화감 방지)
- 패널 개구부는 **불투명**(먹빛 바탕이 에셋에 포함)
- 숫자·석재 벽·외부 글로우·드롭섀도우 **없음**

### S2. ⛔ 승인 게이트 ① — 축소본 판정

**A를 212x59로 축소한 PNG를 만들어 사용자에게 제시하고 승인받을 것.**
소스 원본을 보고 승인하지 마라.

통과 기준: 축소본에서 **머리초 띠 / 노리개 매듭 / 회문 브래킷 / 봉황 피니얼**이
각각 *형태로* 식별될 것. "금색 얼룩이 보인다"는 **실패** → §3.3 규칙 1~5로 재생성.

승인 전에는 S3 이후로 넘어가지 마라.

### S3. 에셋 B 생성 (발광 마스크)

⚠️ **imagegen으로 독립 생성 금지.** A 확정본에서 파생한다(어긋나면 이중 윤곽).

- 포함: 금 림, 회문 브래킷, 봉황 피니얼, 노리개 매듭, 오너먼트 봉/초각 캡, 패널 금테
- 제외: 옻칠 목재, 패널 먹빛 바탕, **단청 머리초 띠(안료라 금속 아님)**, 오방색 술
- 색: **밝은 금 단색 계열**(`#f2cd71` 기준). ⚠️**어두운 화소를 넣지 마라** —
  가산 성격으로 얹히므로 어두우면 더할 빛이 없어 결과가 0이 된다
  (`docs/godot_runtime_traps.md` "VFX 리브랜드 발광 예산 트랩")
- 알파 = 발광 강도 프로파일(최명부 1.0 → 가장자리 감쇠)
- A와 **픽셀 단위 정합** (같은 1176x328, 같은 rect로 겹쳐 그림)

### S4. 에셋 C 생성 (숫자 아틀라스)

⚠️ **imagegen에 10x2 그리드를 요구하지 마라** — 셀 경계가 픽셀 정렬되지 않는다.
`0`~`9` 자형만 받고, **셀 정렬은 오프라인 결정론적 후처리로** 한다.

프롬프트 **그대로 사용** (권장 캔버스 `1536 x 256`):

```
Ten glowing numerals 0 1 2 3 4 5 6 7 8 9, arranged in a single evenly spaced
horizontal row, all pure white, on a perfectly flat solid magenta #ff00ff
background.

Style: soft rounded brush-drawn numerals with generous even stroke weight —
warm, hand-formed, slightly humanist, NOT a seven-segment LCD, NOT a pixel
font, NOT a sharp geometric sans. Each numeral is a solid filled white shape
with a clean silhouette.

All ten numerals share exactly the same cap height and the same stroke weight.
Uniform baseline. Generous spacing so no two numerals touch. Wide empty margin
around the whole row.

No color, no gradient, no glow, no bloom, no outline, no shadow, no texture,
no background elements, no decorations.
```

후처리(오프라인 파이썬):
1. 누끼 → 자형 10개 분리 → 각 셀 `128x128`에 **중심 정렬 + 캡 높이 96px 정규화**
   → 몸통 행(y 0..127) 완성. 흰색 단색 + 알파만.
2. **코어 행(y 128..255)은 몸통 행에서 파생** — imagegen으로 따로 그리지 마라:
   ```
   몸통 알파 이진화 → distance transform(내부 거리)
   → 코어 = 내부거리 >= (글리프 평균 획두께 x 0.30)
   → 가장자리 2px 가우시안 페더
   → 몸통과 같은 셀 좌표에 그대로 배치 (재정렬 금지)
   ```
3. 최종 `1280 x 256`.

**S4 DONE 조건**: 코어 rect == 몸통 rect (픽셀 단위), 셀 엣지 미접촉, 색 미포함.

### S5. 배선

**S5-a. 경로 상수 → 스펙 → 프리웜 (이 순서로)**
```
battle_core_texture_paths.gd   상수 3개 (단일 소스)
battle_resources.gd            그 상수를 읽어 텍스처 스펙 등록
battle_pso_prewarmer.gd        프리웜 목록 등록
```
⚠️ 프리웜 미등재 = 스테이지 진입 히치(S6 선례 ~180ms).
⚠️ `_draw` 안에서 lazy load 금지 — non-instantiating peek 유지.

**S5-b. 드로우 순서** (`scoreboard_top_mini_normal_chrome_renderer` + 신규 아틀라스 렌더러)
```
1) 프레임      A, box_rect,        modulate = 흰색 x 스파클 밝기 펄스
2) 발광        B, box_rect,        modulate = 상태색, 저알파 다중 패스
3) 외부 글로우 B, box_rect.grow(+), 상태색, 더 낮은 알파 1~2패스 (LOD 0패스)
4) 숫자 글로우 C 몸통행, digit_rect.grow(+), 상태색, 저알파 2~3패스 (LOD 1패스)
5) 숫자 몸통   C 몸통행, digit_rect, 상태색, 알파 1.0
6) 숫자 코어   C 코어행, digit_rect, ★흰색 고정★, 알파 0.85~1.0(펄스 변조)
7) 스파클      기존 decoration_renderer 유지
8) 듀스 화염   기존 deuce_effect/ember_renderer를 프레임 위에, 패널 내부 클립
```
- **API는 `draw_texture_rect()` / `draw_texture_rect_region()`만 쓸 것.**
  `draw_polygon`은 정규화 [0,1] UV를 요구해서 아틀라스 픽셀 rect를 그대로 넣으면
  **쿼드 전체가 무가시**가 된다(에러 없음, 픽셀 QA로만 잡힘 — 재발 2회).
- **`TextureRect` 금지** (이 호스트는 `Node2D._draw()` 즉시 드로우 + min-size 클램프 트랩).
- **프레임 전체를 상태색으로 `modulate`하지 마라** — 놋쇠가 노란 플라스틱이 된다.
  상태색은 B(금속)와 숫자에만.
- 듀스: `DEUCE_DEFAULT_DIGIT_COLOR`가 이미 거의 흰색(255,255,230)이라 코어/몸통
  대비가 사라진다 → 듀스는 몸통을 화염 주황으로 낮추고 코어는 흰색 유지.

**S5-c. B의 블렌드 모드** ⚠️
ADD가 이상적이지만 **immediate `_draw()` 안의 `canvas.material` 스왑은 no-op**이다
(머터리얼은 CanvasItem 단위 속성).
- **1차(기본)**: ADD 없이 **밝은 금색 저알파 다중 패스**로 근사.
- **2차(픽셀 QA에서 부족할 때만)**: 자식 `Sprite2D` + `CanvasItemMaterial(BLEND_MODE_ADD)`.
- ⛔ status dict에 `blend_mode:"add"`를 실어 스모크를 GREEN으로 만들지 마라 —
  화면은 MIX인 **거짓 계약**이 된다.

**S5-d. 상태 키 확장** ⚠️ (이거 빠뜨리면 화면이 영구히 안 바뀐다)
`scoreboard_renderer._build_top_mini_state_key()`에 **`texture_ready: bool` 추가**.
리테인드 호스트는 상태 키가 안 바뀌면 절대 재드로우하지 않으므로, 텍스처 준비 전
폴백을 그린 뒤엔 **점수가 바뀔 때까지 영원히 폴백 화면**이 남는다.

**S5-e. 콜론 제거의 연쇄**
`COLON_NORMAL_COLOR` / `_get_colon_glow_color()` / `draw_segment_colon` 호출 제거.
이들이 태우던 스파클·스테이크 강도 채널은 **B의 노리개 매듭 부위 글로우**로 이관할 것
(그냥 삭제하면 강도 표현이 사라진다).

### S6. 씰 (신규 4종 + 기존 3종 GREEN 유지)

신규 `godot/tests/scoreboard_top_mini_hwangyeok_restyle_smoke.gd`:

1. **`texture_ready` 상태 키** — 미준비 키 != 준비 키, 전이 시 `redraw_request_count` 증가.
   **반증**: 키에서 `texture_ready`를 빼면 RED가 떠야 한다.
2. **박스 지오메트리** — 종횡비 3.585 ±0.01, 그리고 `box_rect.end.y <= game_offset.y`.
   ⚠️픽스처는 **좁은 밴드**로 잡을 것(넉넉한 밴드는 클램프를 못 태워 변별력 0).
3. **아틀라스 셀 매핑** — 점수 0~10 각각 `source_rect` 정확(몸통 y=0, 코어 y=128),
   2자리 총폭 ≤ 패널 내부 x 0.88, **코어 rect == 몸통 rect**.
4. **코어 흰색 고정** — 상태색을 청/금/적/듀스로 바꿔도 코어 패스 `Color`는 항상 흰색.
   **반증**: 코어 패스를 상태색으로 바꾸면 RED.

기존 GREEN 유지: `scoreboard_top_mini_retained_host_smoke.gd`,
`scoreboard_top_mini_stakes_director_smoke.gd`, `stage1_dalji_commando_hud_layout_smoke.gd`.

⚠️ **반증 검증은 in-place Edit 토글로만.** `git reset`/`checkout`/`stash` 절대 금지
(이 레포는 미커밋 WIP가 대량이라 파괴된다).

⚠️ typed 객체에 미선언 프로퍼티를 대입하면 **그 레그 함수만** 조용히 중단되고
러너는 `ok`를 찍는다(공허 GREEN). 표준 러너 관통으로만 판정할 것.

### S7. ⛔ 승인 게이트 ② — 라이브 픽셀 QA

- 스테이지 **1 / 5 / 7** 각 1판 진입 (밝은/어두운/붉은 배경) — 알파 프린지 확인
- 기본 창(212x59) + 4K 전체화면(366x102) 양쪽 가독
- **A/B 정합** — 발광이 프레임 금속과 정확히 겹치는가(이중 윤곽 0)
- **발광이 실제로 보이는가** — ⚠️**강한 임계 픽셀 카운트**로 판정.
  약한 임계는 버그와 정상이 같은 값을 낸다.
- 매치포인트(플레이어/보스 각각), 득점 스파클, **듀스 진입** 각 1회
- 점수 `10`(2자리) 오버플로 확인
- **최종 보완본 하한 기록(2026-08-07)** — C의 평균 소스 획은 22.0px,
  기본 창 212x59에서 런타임 실획은 **6.5px**다. 현재 크기에서는 통과지만
  보드를 더 줄일 때 가장 먼저 무너지는 항목이므로, 추가 축소는 이 값을
  그대로 비례 적용하지 말고 숫자 아틀라스 재제작 + 축소본 재승인을 거칠 것.

⚠️ 이 리스킨은 **stage1~8 전 스테이지에 동시 반영**된다. `stage1_pillar_hud_scene_drawer`
이름에 속지 마라 — stage2~8 필러 씬 드로어가 전부 이걸 재사용한다.

---

## 5. 검증 명령

```powershell
# 신규 씰 (⚠️ -Tests 배열이 첫 항목만 먹는 사례가 있었다 — 한 번에 하나씩 돌리고
#            출력에 해당 파일명이 실제로 찍히는지 확인할 것)
powershell -File godot/tools/run_smoke_tests.ps1 -Tests res://tests/scoreboard_top_mini_hwangyeok_restyle_smoke.gd

# 기존 회귀
powershell -File godot/tools/run_smoke_tests.ps1 -Tests res://tests/scoreboard_top_mini_retained_host_smoke.gd
powershell -File godot/tools/run_smoke_tests.ps1 -Tests res://tests/scoreboard_top_mini_stakes_director_smoke.gd
powershell -File godot/tools/run_smoke_tests.ps1 -Tests res://tests/stage1_dalji_commando_hud_layout_smoke.gd

# 로드 체크 / 경고 스캔
powershell -File godot/tools/run_headless_load_check.ps1
powershell -File godot/tools/run_warning_scan.ps1
```

⚠️ 러너는 첫 실패에서 멈춘다 — **배치가 죽으면 뒤 항목을 통과로 세지 마라.**
⚠️ 게임이 실행 중이면 인터랙티브 가드가 막는다(정상 동작). 게임을 닫고 돌릴 것.

---

## 6. 함정 요약 (전부 실제 재발 이력 있음)

| # | 함정 | 방어 |
|---|---|---|
| 1 | 리테인드 호스트 x 텍스처 지연 로드 = **영구 스테일 픽셀** | 상태 키에 `texture_ready` (S5-d) |
| 2 | 예약된-미존재 에셋 **per-frame re-stat**(로더는 성공만 캐시, 경고 dedup으로 조용) | 아트+배선 같은 슬라이스 + `FileAccess.file_exists` 어서트 |
| 3 | `draw_polygon` 비정규화 UV = **쿼드 무가시** | `draw_texture_rect_region()` |
| 4 | immediate `_draw()`의 `material` 스왑 = **no-op** | 저알파 다중패스, 필요시 자식 Sprite2D |
| 5 | 발광 마스크에 **어두운 화소 = 빛 0** | B는 밝은 금 단색만 |
| 6 | 반쪽 랜딩(프레임만 먼저) = 새 개구부에 7세그 숫자 충돌 | **A+B+C 한 슬라이스** |
| 7 | 듀스 경로 누락 = 듀스에서 구 디자인 노출 | `deuce_renderer`도 교체. 진입선은 `MatchScoreState.DEUCE_TRIGGER`(리터럴 4/5 금지) |
| 8 | 콜론 제거로 스파클/스테이크 강도 채널 소실 | 매듭 글로우로 이관 (S5-e) |
| 9 | 스모크 임의 프로퍼티 대입 = **공허 GREEN** | 표준 러너 관통 판정 |

---

## 7. 완료 보고 양식

```
■ 에셋
  A/B/C 각 경로 + 최종 해상도 + 알파 QA 결과
  212x59 축소본 판정 결과 (머리초/매듭/회문/피니얼 각각 식별 O/X)
■ 배선
  변경 파일 목록 + 각 파일에서 한 일 1줄
  프리웜 등록 확인 (경로 상수 → 스펙 → 프리웜 3단 연결)
■ 씰
  신규 4종 결과 + 반증 결과(1번/4번은 RED가 떠야 정상)
  기존 3종 GREEN 유지 확인
  ※ 러너 출력에 각 파일명이 실제로 찍혔는지 명시
■ 라이브 QA
  스테이지 1/5/7 + 창/4K + 매치포인트/스파클/듀스/2자리 각 결과
  발광 판정에 쓴 임계값과 픽셀 카운트
■ 미해결 / 판단 필요
```

⚠️ **커밋하지 마라.** 이 레포는 미커밋 WIP가 대량이라 헝크 분리가 필요하다.
작업 완료 보고까지만 하고 커밋 여부는 사용자 판단에 맡길 것.
