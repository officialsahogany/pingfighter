# 지시문 NPC 대화창 크롬 v2 — 족자(두루마리) 리디자인 (사용자 목업 2026-09-14)

발행: 2026-09-14 관제탑. 기준선: `bc2de1aa1` 이후 최신 HEAD. 격리 브랜치.
본 트리 편집·통합·푸시 금지. 아트 승인 게이트(관제탑) 통과 전 런타임 배선을
본 트리에 요청하지 말 것. 배선 후보는 같은 브랜치에 이어서 커밋해도 된다
(승인 대기 표시).

레퍼런스 정본(사용자 목업): `D:/tmp/npc_dialogue_v2_ref/mockup_2026_09_14.png`
(산적 노드 위에 얹은 1672x941 RGB 목업, SHA-256
`1914b613dab41511cb2702a7790abd98ea1b1cb0d60313951e2fb39046140432`. 사용자가
"npc 노드에서 대화창 ui 를 이런 식으로 멋있게 리디자인" 으로 확정, 2026-09-14
파일 전달). 작업 시작 시 이 파일을
`docs/art_candidates/npc_dialogue_chrome_v2/references/` 로 복사하고 SHA-256 을
manifest 에 적는다(위 값과 일치해야 한다).

## 0. 현재 상태(실측)

- 현행 크롬 = 피드백16 U1 C01 (`4a9ce12f8`, 2026-09-01). 3층 비트맵:
  `godot/assets/ui/npc_dialogue_chrome/npc_dialogue_{panel,nameplate,advance_marker}_imagegen_v1.png`
  (1796x548 / 768x304 / 256x256). 카탈로그
  `godot/scripts/tower_ascent/tower_rpg_dialogue_chrome_asset_catalog.gd`,
  드로어 `tower_rpg_dialogue_renderer.gd`, 레이아웃 정본
  `tower_rpg_dialogue_state.gd`(760x750 기준, `_scale_rect` = min-scale 중앙 정렬).
- 사용처(전부 같은 크롬을 공유, UI-006): 태극노인, 모닥불 독백(명판 없음),
  스크립트 이벤트(산적 대사·독백·협박), 일반 NPC 노드 대사.
  `tower_event_presentation_renderer.gd:814`, `tower_campfire_presentation_renderer.gd:657`,
  `tower_ascent_flow_renderer.gd:954` 이 번들을 읽는다.
- 현재 라이브 모습: 얇은 금테 검은 직사각 판 + 작은 명판 + 작은 마름모 표식
  (`godot/.godot/codex_captures/tower_scripted_event/sanjeok_revealed_2020x1246.png`).
  목업 대비 차이 = (a) 장식 밀도, (b) 실루엣(직사각 → 족자), (c) 와이드
  화면에서 캔버스 폭(664 base px)에 갇혀 좌우가 비는 것.
- 결정 패널(양피지 판 + 버튼, `sanjeok_decision.png`)은 **이번 범위 밖**.
  건드리지 말 것. 대사 크롬만.
- ⚠️ 본 트리에 `godot/tests/tower_scripted_event_dialogue_line_smoke.gd` 와
  산적 전투/지도 파일이 타 레인 WIP 로 더티다. 그 테스트에 씰을 추가하지
  말고 **새 스모크 파일**을 만든다.

## 1. 아트 방향 (관제탑 확정 — 목업을 그대로 따른다)

전체 인상: 검은 옻칠 족자(두루마리)를 가로로 펼친 판. 프레임은 직사각이
아니라 흐르는 실루엣. 금장은 "선"이 아니라 얇은 금속 세공 띠 + 하이라이트.

레이어는 v1 과 같이 **3층 분리**를 유지하되 판(panel)은 오프라인에서
**3-슬라이스**(좌 캡 / 가운데 신축 띠 / 우 캡)로 자른다.

### 1-A. 판(panel) — 한 장 생성 후 3-슬라이스

- 본체: 매우 어두운 옻칠 흑색(#0b0d12 ~ #151a24) 판. 안쪽에 어두운-위-어두운
  기하 문양(격자·만자 느낌, 대비 8% 이하)이 은은히 깔린다. 본문 텍스트 자리
  (좌·중앙)는 **깨끗한 어둠**이어야 한다: 판 폭의 좌측 60% 는 문양 외 아무
  그림도 없다.
- 우측 40%: 수묵 산수(먼 산 능선·소나무·안개)가 오른쪽에서 왼쪽으로 페이드
  인, 톤은 탈채도 청회색(#1e2733 ~ #3a4656), 최대 밝기는 판 대비 +18% 이내.
  우하단 구석에 붉은 매화 가지 한 줄기(#8e1f24, 작게).
- 프레임: 얇은 금장 세공 테(노쇠 금 #c9a04e, 하이라이트 #f2d98a). 위쪽 테는
  가운데-오른쪽에서 한 번 물결처럼 내려앉는 구름-절단(운문) 실루엣. 양 끝은
  둥글게 말린 족자 끝. 아래 테는 거의 직선.
- 구름 문양(여의운): 좌하단·우상단 모서리에 금선 릴리프의 짙은 구름 뭉치가
  프레임 위로 겹쳐 튀어나온다.
- **메달리온**: 좌상단 모서리에 큰 원형 금장 메달리온(8엽 연꽃/보상화 문양,
  중심은 어두운 옻칠, 테는 금), 지름 ≈ 판 높이의 1.3배, 중심이 판 좌상단
  모서리 근처(판 위로 절반 이상 튀어나옴). 메달리온 아래쪽 테에서 금 고리
  걸이 + 진홍 술(#b8322c, 술 길이 ≈ 판 높이의 0.5배)이 판 아래로 늘어진다.
- 우측 끝: 작은 금 고리 걸이 + 진홍 술 하나 더(대칭이 아니라 작게).
- **가운데 신축 띠 조건(필수)**: 판 중앙에 폭 ≥ 판 폭 12% 의 구간을 두어 그
  구간 안에서는 위·아래 테가 완전한 직선이고, 장식·문양 변화·산수·구름이 전혀
  없다. 이 구간을 오프라인에서 `panel_mid` 로 잘라 가로로만 늘린다. 프롬프트에
  명시하고, 생성물이 이 조건을 못 지키면 수정 편집으로 재생성한다.
- 텍스트·캐릭터·배경 절대 금지. 명판·진행 표식은 이 판에 굽지 않는다(v1 과
  같은 이유: 독백엔 명판이 없고 타이핑 중엔 표식이 없다).

### 1-B. 명판(nameplate) — 진홍 옻칠 띠

- 붉은-검정 옻칠 그라데이션(#8e1f24 → #3a0d10) 띠 위에 아주 옅은 금 필리그리
  결. 금장 테두리. 형태는 왼쪽이 넓고 오른쪽으로 갈수록 좁아져 칼끝처럼
  끝나는 리본. 왼쪽 끝은 메달리온 오른쪽 테에 맞물리는 오목 곡선.
- 안쪽 **콘텐츠 창**(텍스트가 들어갈 어둡고 평평한 부분)은 가로로 길고
  왼쪽 정렬이 가능한 직사각형이어야 한다(UI-009 실측 대상). 한글 14자 보장
  (v1 계약 유지: `NAMEPLATE_SAFE_KOREAN_GLYPH_COUNT`).
- 텍스트 굽기 금지.

### 1-C. 진행 표식(advance marker)

- 금장 마름모(사각 45° 회전) 틀, 안쪽에 아래 방향 이중 쉐브론 금 각인,
  마름모 아래로 작은 진홍 술. 정사각 캔버스, 알파 bbox 중심 정렬.
- 표식은 판 우하단 안쪽 소켓에 앉는다(1-A 판의 우하단은 표식 자리를 비워
  두거나 아주 옅은 문양만).

### 1-D. 공통

- 팔레트: 옻칠 흑 #0b0d12/#151a24, 노쇠 금 #c9a04e, 금 하이라이트 #f2d98a,
  진홍 #8e1f24/#b8322c, 한지 상아(텍스트) #f3ead6, 수묵 청회 #1e2733/#3a4656.
- 생성기: built-in imagegen(Codex). FLUX 금지. 배경은 완전 평면 매젠타
  #FF00FF(금·붉은색과 충돌 없음) 혹은 이미 투명. 누끼는 캐논
  `.claude/skills/sprite-generation/chroma_key.py`, 사방 16px 투명 여백.
- 알파 검사: 모서리 alpha 0, 가장자리 비투명 픽셀 0, 매젠타 번짐 0.
  어둡고 밝은 두 배경에서 프린지 육안 확인.
- GRT-057: 투명 여백 뒤 평면 rect 금지. 금테는 얇은 세공이지 굵은 스트로크
  아웃라인이 아니다(이펙트 "선 금지, 빛으로" 원칙의 UI 판).

### 1-E. 프롬프트 초안(영문, 관제탑 작성 — 그대로 시작해 수정 편집으로 좁힐 것)

panel:

```text
Game UI asset, Korean mythic-wuxia visual novel dialogue box, wide horizontal
"unrolled black lacquer scroll" panel, transparent-ready: single object
centered on a perfectly flat solid pure magenta #FF00FF background, no other
background, no text, no characters, no scenery outside the panel.
Body: very dark black lacquer (#0b0d12 to #151a24) with a barely visible
dark-on-dark geometric lattice pattern. LEFT 60% of the interior is plain dark
lacquer with nothing painted (text area). RIGHT 40% of the interior fades in a
monochrome ink-wash landscape (distant mountain ridges, pine trees, mist) in
desaturated blue-grey, low contrast, plus a small crimson plum blossom branch
in the bottom-right corner. Frame: thin aged-gold filigree metal edging
(#c9a04e with #f2d98a highlights), the top edge dips once in a cloud-cut wave
toward the right third, both ends curl like scroll ends, bottom edge nearly
straight. Auspicious cloud motifs in gold-lined dark relief overlap the frame
at the bottom-left and top-right corners. TOP-LEFT: a large round gold
medallion with an eight-petal lotus/baosanghua pattern and dark lacquer center,
diameter about 1.3x the panel height, centered near the top-left corner so
more than half of it rises above the panel; from its lower rim a gold ring
hanger with a long crimson silk tassel (#b8322c) hangs below the panel. A
smaller gold hanger with a crimson tassel hangs from the right end.
IMPORTANT: the middle 12% of the panel width must be a plain straight
stretch zone: perfectly straight parallel top and bottom gold rails, no
ornaments, no pattern change, no landscape, no clouds there. Bottom-right
interior keeps an empty socket area for a separate advance marker. Clean
vector-like 2D game UI rendering, crisp edges, no photo, no watermark,
no drop shadow outside the object, aspect about 3.6:1 including the medallion
and tassels.
```

nameplate:

```text
Game UI asset, Korean mythic-wuxia visual novel speaker nameplate, single
object on a perfectly flat pure magenta #FF00FF background, no text. A
horizontal crimson lacquer ribbon banner: deep red to near-black lacquer
gradient (#8e1f24 to #3a0d10) with very faint gold filigree veins, thin
aged-gold (#c9a04e) metal edging. Wide on the left, tapering to a blade-like
point on the right; the left end has a concave curve as if it tucks against a
round medallion. The interior is a flat, dark, unobstructed rectangular text
window spanning most of the width. Clean 2D game UI rendering, crisp edges,
aspect about 4:1.
```

advance marker:

```text
Game UI asset, small "continue" indicator, single object centered on a
perfectly flat pure magenta #FF00FF background, square canvas, no text. A
thin aged-gold (#c9a04e, highlights #f2d98a) diamond-shaped metal frame
(square rotated 45 degrees) with a small engraved gold double downward chevron
inside, and a short crimson silk tassel (#b8322c) hanging from the bottom
point. Clean 2D game UI rendering, crisp edges, no glow, no shadow.
```

## 2. 후보 산출물 계약

디렉터리 `docs/art_candidates/npc_dialogue_chrome_v2/` (README·manifest·
prompts.md·source/·candidate/·qa/·references/), v1 후보 폴더 구조 동일.

| 층 | 후보 파일 | 비고 |
| --- | --- | --- |
| 판 전체 | `candidate/npc_dialogue_scroll_panel_c01.png` | 누끼 완료, 사방 16px 여백. 검수용 원본 |
| 판 좌 캡 | `candidate/npc_dialogue_scroll_panel_left_c01.png` | 메달리온·좌 술·좌하 구름 포함 |
| 판 중앙 띠 | `candidate/npc_dialogue_scroll_panel_mid_c01.png` | 폭 ≥ 64px, 위아래 테 직선. 가로 신축 전용 |
| 판 우 캡 | `candidate/npc_dialogue_scroll_panel_right_c01.png` | 산수·우상 구름·우 술·표식 소켓 |
| 명판 | `candidate/npc_dialogue_scroll_nameplate_c01.png` | |
| 진행 표식 | `candidate/npc_dialogue_scroll_marker_c01.png` | 정사각 |

- 3 슬라이스는 한 장에서 x 절단 2회로 만든다(높이 동일, 절단선 좌표를
  manifest 에 기록). 좌 캡+중앙+우 캡을 다시 이으면 원본과 픽셀 동일해야
  한다(qa 스크립트로 증명).
- 실측치(manifest + README): 각 층 크기·알파 bbox·SHA-256, 판의 **본체
  rect**(메달리온·술을 제외한 옻칠 판 자체의 bbox, 클릭 영역과 텍스트
  기준), 명판 콘텐츠 창 rect, 표식 소켓 rect(우 캡 좌표계), 중앙 띠 절단
  x 2개.
- 검수 합성: 760x750 (산적 대사·독백·타이핑), 1440x900, 2020x1246 각
  1장씩 `qa/` 에. 라이브 텍스트를 실제 폰트로 얹은 합성이어야 한다.
- README 상단에 `APPROVAL REQUIRED` 마커. 관제탑 승인 후에만 생산 경로
  `godot/assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_*_imagegen_v2.png`
  로 승격(v1 파일은 삭제하지 않는다 — 카탈로그 교체 커밋이 착지될 때까지
  폴백·스모크 픽스처가 참조).

## 3. 런타임 배선 계약 (아트 승인 후, 같은 브랜치 후속 커밋)

### 3-A. 레이아웃(760x750 base) — `tower_rpg_dialogue_state.gd`

- 판 **본체** 기준 rect 는 v1 과 같은 `DIALOGUE_BOX_RECT (48, 520, 664, 170)`
  을 유지한다. 클릭 입력 rect(`get_input_rect`)와 `feedback23_a` 포인터 계약은
  본체 rect 로 그대로 살아 있어야 한다. 메달리온·술·구름 등 **돌출부는
  크롬 rect 이지 입력 rect 가 아니다**.
- 새 키 `dialogue_chrome_rect`: 본체 rect 에 실측 돌출 여백(위: 메달리온,
  아래: 술, 좌·우: 캡 곡률)을 더한 그리기 rect. 상단 띠 HUD(y < 56 base)와
  겹치면 안 된다(현 배치는 y 520 이라 여유 있음, 씰로 고정).
- **와이드 확장**: `view_size` 의 가로 여유(`view.x / scale - 760`)가 있을
  때 본체 rect 를 좌우 대칭으로 넓힌다. 한 쪽당 최대 `WIDE_EXTENSION_MAX =
  200` base px. 목업 실측(scale 1.2547, 캔버스 x 오프셋 359): 옻칠 본체가
  base x ≈ -123 ~ 957, 즉 v1 본체(48~712) 대비 좌 171 / 우 245 확장이고
  메달리온·술은 그 밖으로 더 나간다. 200 은 그 근사치(대칭). 여유가 없으면
  (760x750, 4:3 근처) 확장 0 = v1 과 같은 자리. 본문 텍스트 rect·입력
  rect·표식 소켓은 확장된 본체를 따라간다. 명판·메달리온은 좌 캡에 붙어
  같이 왼쪽으로 이동.
- `build_visual_model` 반환 키 호환: 기존 키 전부 유지(`nameplate_rect`,
  `nameplate_content_rect`, `nameplate_chrome_rect`, `body_text_rect`,
  `continue_prompt_rect`, `advance_marker_chrome_rect`) + 새 키
  (`dialogue_chrome_rect`, `panel_left_rect`, `panel_mid_rect`,
  `panel_right_rect`, `wide_extension_px`).
- 실측 상수는 에셋 옆(카탈로그)에 두고 텍스처 rect 가 아닌 **실측 안쪽
  창**을 권위로(UI-009, v1 의 `NAMEPLATE_CONTENT_WINDOW_SOURCE_RECT` 방식).

### 3-B. 카탈로그·드로어

- `tower_rpg_dialogue_chrome_asset_catalog.gd`: `ASSET_SPECS` 를 v2 5개 키
  (`panel_left`, `panel_mid`, `panel_right`, `nameplate`, `advance_marker`)로
  교체, `expected_size` 실측값. 임포트는 VRAM 압축(v1 sidecar 계약 복사).
  `prewarm_all` 카운트가 5 가 되도록 번들 ready 조건 갱신. 프리웜은 기존
  부트/스냅샷/맵 진입 훅(`prewarm_rpg_dialogue_chrome_assets`)을 그대로
  타야 한다(GRT-003/042: 첫 표시 프레임 로드 금지).
- `tower_rpg_dialogue_renderer.gd`: 판을 `draw_texture_rect` 3회(좌 캡·우 캡
  = 균일 배율, 중앙 = 가로 신축). 세로 배율 = 본체 높이 / 슬라이스 본체
  높이 로 세 슬라이스 동일. 슬라이스 이음선에 1px 틈·겹침이 없어야 한다
  (캡처 픽셀 씰: 이음선 x 열의 밝기 불연속 ≤ 임계). 필요하면 캡을 1px 안쪽
  겹침으로 그리되 문서화.
- 명판: 이름이 비면 안 그림(모닥불·독백 계약 유지). 표식: 타이핑 중 숨김
  유지. 폴백: 번들 미준비 시 절차 크롬 그대로(v1 레그 유지).
- 리테인드/LOD: `build_lod_contract` 경로 그대로. 드로우 콜 +2 (판 1→3)만
  허용, 그 외 per-frame 할당 0.

### 3-C. 씰(새 파일 `godot/tests/npc_dialogue_scroll_chrome_v2_smoke.gd`)

1. 카탈로그 5키 프리웜·크기 일치·번들 ready / 1개 빠지면 `procedural_fallback`.
2. 760x750: 확장 0, 입력 rect == v1 rect, 본문 rect 가 판 본체 안.
3. 2020x1246·1440x900: 확장 > 0 이고 한 쪽 ≤ 200 base px·대칭·입력 rect 가
   확장 본체와 일치·상단 띠 y 와 크롬 rect 비겹침.
4. 명판 콘텐츠 창 한글 14자 폭 보장(`feedback17_v` 방식 재사용) / 이름 공백이면
   명판 draw 0.
5. 타이핑 중 표식 draw 0, 노출 후 1.
6. 3-슬라이스 draw 3회·중앙만 비균일 배율.
7. RED 반증 각 1: 확장 상한을 0 으로 토글 → 3 RED, 슬라이스 하나 제거 → 1 RED.
- 기존 `feedback16_u1_npc_dialogue_chrome_smoke.gd` 의 v1 크기 픽스처
  (1796x548 등)는 v2 계약으로 **개정**(삭제 아님). `feedback23_a`·`feedback17_v`
  는 GREEN 유지가 목표(입력 rect·콘텐츠 창 계약 불변).
- CI/pre-push 락스텝: 현 521/521. 새 스모크는 두 목록 같은 자리에 추가.

### 3-D. 시각 QA

- `./tools/run_tower_scripted_event_visual_qa.ps1 -Sanjeok` 산출
  (760x750 대사/독백/협박·2020x1246·2856x2151) + 태극노인·모닥불 캡처 래퍼.
  1440x900 도 1장(확장 중간값).
- UI-009 육안: 본문이 산수 위로 넘치지 않음(우측 40% 산수 영역과 본문 rect
  가 겹치면 본문 rect 우측 패딩을 늘려 해결, 산수를 지우지 말 것), 명판 글자가
  창 안, 표식이 소켓 안, 메달리온이 초상 얼굴을 가리지 않음(산적·태극노인
  둘 다 확인), 술이 화면 아래로 잘리지 않음.
- 보고서에 캡처 첨부 경로 명시.

## 4. 게이트

`godot/` 에서: 새 스모크 + `feedback16_u1_npc_dialogue_chrome_smoke`,
`feedback17_v_npc_dialogue_typing_smoke`, `feedback23_a_dialogue_pointer_smoke`,
`tower_taiji_elder_rpg_dialogue_smoke`, `feedback24_c_art_wiring_smoke`,
`tower_sanjeok_event_smoke`, 모닥불 대사 스모크 → `run_warning_scan.ps1 -Paths`
(접촉 .gd) → `run_headless_load_check.ps1` → `git diff --check` → 3-D 캡처.
모두 `-AllowDuringPlay` 표준 래퍼. 헤드리스 `--import` 금지(에디터 열림 전제,
에디터 포커스 재임포트 폴링). 각 래퍼의 실제 종료 코드·터미널 줄을 보고.

## 5. 보고

`docs/npc_dialogue_chrome_v2_scroll_codex_report.md`: 후보 SHA·실측표·검수
합성 경로·(승인 후) 배선 커밋 SHA·게이트 결과 표·RED 반증 결과·미확인 항목.
아트 단계 완료 시점에 먼저 한 번 보고(승인 대기), 배선 완료 시 두 번째 보고.

## 6. rev2 — C01 아트 승인 기록 (관제탑, 2026-09-14)

후보 `7c77012c0`(보고 `a13985904`)를 본 트리에 `77a13a8f3` + `1d8946ba5` 로
착지했다. 관제탑 검수(2020x1246·760x750·독백·타이핑 합성, 회색 배경 판 단독,
명판·표식 단독 육안) 결과 **C01 승인**. 보고서 "승인 전 확정할 사항" 판정:

1. 메달리온 0.81배 — **수용**. 목업 실측이 본체 높이의 약 0.6~0.7배라 1절의
   1.3배가 과대였다. 1-A 수치를 이 값으로 정정한 것으로 본다. 재생성 금지.
2. 술이 본체 하단 안에서 끝남 — **수용**. 760x750 화면 하한(750) 안에 들어야
   하므로 돌출시키지 않는다. 재생성 금지.
3. 명판 7.43:1 — **수용**(목업 띠도 약 7:1). 실측 콘텐츠 창 `(162,35,358,57)`
   이 권위.
4. 신축 띠 미세 명암 변동 — **수용**. 배선 후 실캡처에서 이음선 x 열 밝기
   불연속만 씰(3-B).
5. 표식 소켓 위 매화 가지 — 배선 시 표식 rect 를 소켓 `(614,459,95,115)` 안에
   앉히고 실캡처 픽셀로 금테·가지 비접촉 확인(3-D).
6. 중간 확장 검증 — 스모크에서 `view_size = (1000, 750)` 가상 뷰(여유 240 →
   한 쪽 120)로 "0 < 확장 < 상한" 레그를 추가. 캡처는 1440x900·2020x1246 로 충분.
7. 생산 검증 — 3·4절 그대로.

**배선 착수 승인.** 같은 브랜치(`codex/npc-dialogue-v2-art-20260914`)에 이어서
커밋한다. 기준선은 `1d8946ba5` 이후 최신 HEAD(본 트리에 후보가 이미
착지되어 있으므로 브랜치를 그 위로 옮기거나 리베이스해도 된다; 리베이스 시
후보 커밋 2개는 본 트리 착지본과 내용이 같다). 승격 파일명은 2절 계약대로
`godot/assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_{panel_left,panel_mid,panel_right,nameplate,marker}_imagegen_v2.png`
(`candidate/*_c01.png` 와 바이트 동일, README·manifest 의 승인 마커를
`APPROVED_PROMOTED_RUNTIME_WIRED` 로 갱신). 본문 텍스트 rect 좌측 패딩은
좌 캡 메달리온 실측을 넘겨야 한다(검수 합성에서 늘린 패딩을 base 좌표로
환산해 상수화). v1 파일 3개는 삭제하지 않는다.

## 7. rev3 — 배선 후보 `6a6660856` 반송 1건 (관제탑 검수, 2026-09-14)

검수 통과: 5키 카탈로그·3-슬라이스·와이드 확장·입력 rect 유지·명판/표식 게이트·
LFS 오브젝트 존재·산적/태극/모닥불 Vulkan 캡처(육안: 목업과 같은 인상, 얼굴
비가림, 이음선 무결)·RED 반증 2건. 아트·승격·`.import` 사이드카는 그대로 둔다.

**착지 보류 사유 — 760x750 본문 폭 회귀.** `tower_rpg_dialogue_state.gd`
`build_visual_model` 의 `text_rect` 오른쪽 한계가 `right.position.x - 12` 라서
확장 0 인 760x750 에서는 본문 폭이 base 약 221px(168→389)로 v1 608px 의 36%
다. 21px 폰트·3줄이면 한글 약 33자 용량인데 노드 모달 로컬라이즈에 49·47·45자
대사가 있고(산적 독백 49자는 캡처에서 3줄에 딱 맞았다) 영문·독일어 로케일은
1.5~2배 길어 조용히 잘린다(`max_lines` 절단). 와이드에서는 문제없다.

수리 방향(3-A 개정):

- 본문 오른쪽 한계 = `min(socket.position.x - 12*s, max(right.position.x - 12*s,
  text_origin.x + 560*s))`. 즉 최소 560 base px 폭을 보장하되 표식 소켓 왼쪽
  12px 은 넘지 않는다. 760 에선 산수 위로 본문이 올라간다(산수 최대 luma
  58/255 라 가독 문제 없음, 관제탑 판단). 와이드에선 우 캡 앞에서 끝난다.
  결과 폭: 760 ≈ 487 base px, 2020x1246 ≈ 620 base px.
- 씰(`npc_dialogue_scroll_chrome_v2_smoke.gd`): (a) 760 에서 본문 폭 ≥ 480
  base px, 오른쪽 끝 ≤ 소켓 왼쪽 - 12; (b) 2020x1246 에서 오른쪽 끝 ≤ 우 캡
  시작 - 12; (c) 용량 레그 — `ThemeDB.fallback_font` 로 한글 49자(노드 모달의
  산적 독백 원문)·라틴 120자 샘플을 `get_multiline_string_size`(폭=본문 폭,
  21px) 로 재서 줄 수 ≤ `max_lines`(=floor(103/height)) 를 단언; RED 반증은
  560→200 토글.
- 캡처: 산적 760 독백·태극 2020 공개 재캡처(픽셀 씰 재실행). 그 외 캡처는
  재사용 가능(변경 없음).
- 같은 브랜치 후속 커밋 1개 + 보고서 갱신. 기준선은 `1cbec87d7` 이후 최신
  HEAD(리베이스 불필요, 착지는 관제탑 3-way).
