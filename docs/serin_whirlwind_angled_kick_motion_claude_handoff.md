# 세린 선풍각 각도 발차기 렌더 + 락온 표식 제거 (Claude 지시문 / 배치 SW-B)

- 기준 HEAD: `e5c0b9c83618315453e4b593a5d163feacf57543`
- 브랜치: `claude/serin-angled-kick-20260909`
- 격리 워크트리: `D:/claude_tmp/bosspong_serin_kick_20260909`
  (D: 여유 150G. C: 는 15G 뿐이니 쓰지 말 것. `.godot/imported` 는 형제 트리에서
  robocopy 씨딩 — 빈 트리는 폰트 preload 환경 RED 가 난다. 트리당 Godot 프로세스 1개.)
- 짝 배치: `docs/serin_whirlwind_homing_range_symmetry_codex_handoff.md` (배치 SW-A, 런타임 담당)

## 1. 사용자 결정 (2026-09-09)

1. 선풍각으로 공을 타격할 때 **캐릭터가 공 쪽으로 각도를 틀어 다리를 뻗는** 모션이어야
   "유도해서 때렸다"는 감각이 난다. 현재는 기존 선풍각처럼 반대로 틀어 차는 수평 모션뿐이라
   유도한 느낌이 없다. 레퍼런스 스케치 4장은 **어느 방향이든 그 방향에 맞춰 발을 뻗는** 그림이다.
2. **활주 시 표시되는 선풍각 범위 원은 거슬리니 없앤다.**
3. 캐릭터는 바닥을 유지한다(패들이 y 로 뜨지 않는다). 각도만 틀어 뻗는다.

### 레퍼런스 스케치 (사용자 제공, 2026-09-09)

정본 이미지는 `D:/tmp/serin_angled_kick_ref/` 에 둔다(사용자가 배치 전달 시 저장).
그림이 없는 세션도 작업할 수 있도록 내용을 옮겨 적는다 — 4분면에 같은 발차기 포즈가
**공(빨간 원)이 있는 방향으로 몸 전체가 기운 채** 그려져 있다.

- 좌상: 공이 **우측 수평** → 몸이 옆으로 누워 다리가 오른쪽으로 뻗음
- 우상: 공이 **바로 위** → 몸이 세로로 서서 다리가 위로 뻗음
- 좌하: 공이 **우하단** → 몸이 기울어 다리가 아래-오른쪽으로 뻗음
- 우하: 공이 **좌하단** → 다리가 아래-왼쪽으로 뻗음

즉 포즈 자체는 하나이고 **공을 향한 각도로 통째로 회전**한 것이다. 새 포즈를 그리지 말고
기존 시트를 회전시켜라(이 배치는 비트맵 생성 레인이 아니다).

## 2. 현재 상태 (관제탑 실측)

발차기는 좌/우 시트 2장을 **축 정렬 그대로** 그린다. 각도 개념이 아예 없다.

- `scripts/characters/viper_skill_shadow_effect_renderer.gd:56-118`
  `draw_texture_rect_region` 으로 잔상 8장 + 본체 1장, 총 9쿼드. 잔상 오프셋은
  `float(runtime.shadow_hologram_kick_dir) * ...` 로 **x 축 고정**이다.
- 시트: `assets/sprites/characters/viper/viper_subculture_{left,right}_attack_sheet.png`,
  실측 **640x320** = 4열 x 2행, 셀 160x160, 8프레임
  (`viper_skill_runtime.gd:146-147` 의 선언과 일치. 치수에서 그리드를 추론하지 말고
  이 선언을 권위로 쓸 것 — atlas grid authority).
- 방향은 `shadow_hologram_kick_dir` 의 ±1 뿐.

락온 표식(내가 9/7 에 착지시킨 `267d4515c`)의 배선면은 다음이 전부다.

- 드로어 `scripts/characters/viper_shadow_step_lockon_indicator_renderer.gd` (+ `.uid`)
- 텍스처 캐시 `scripts/characters/viper_shadow_step_lockon_texture_cache.gd` (+ `.uid`)
- 드로우 호출 `scripts/characters/viper_skill_draw_runtime.gd:43-44` (주석 1줄 + 호출 1줄)
- 정리 훅 `scripts/characters/viper_skill_reset_runtime.gd:24`
- 가시성 항 `scripts/characters/viper_skill_visibility_query.gd:18` 및
  `has_shadow_lockon_indicator_visuals()` `:26-32`
- preload `scripts/characters/viper_skill_runtime.gd:42`
- 프리웜 **step 6** `scripts/characters/viper_skill_runtime.gd:277-281`
- 씰/QA `godot/tests/viper_shadow_step_lockon_indicator_smoke.gd`,
  `godot/tests/viper_shadow_step_lockon_indicator_visual_qa.gd` (+ `.uid` 각각)
- QA 래퍼 `godot/tools/run_serin_whirlwind_lockon_indicator_visual_qa.ps1`
- CI 락스텝 2곳: `.github/workflows/godot-ci.yml:375`,
  `godot/tools/run_pre_push_checks.ps1:378`

## 3. 작업 항목

### B-1. 락온 표식 완전 제거

위 2절의 배선면을 **전부** 걷어낸다. 고아 파일을 남기지 말 것.

- **런타임 상태 필드 `shadow_lockon_*` 은 지우지 않는다.** 그것들은 유도 판정의 입력이고
  배치 SW-A 가 계속 쓴다. 지우는 것은 **표시 경로뿐**이다.
- `has_shadow_lockon_indicator_visuals` 를 가시성 합집합에서 빼는 것을 잊지 말 것.
  남겨두면 활주 내내 viper 드로우 경로가 아무것도 그리지 않으면서 살아 있다(프레임 비용).
- **프리웜 step 6 은 `_:` 기본 분기 직전의 마지막 스텝이다.** 지워도 다른 스텝 인덱스가
  밀리지 않는다. 그래도 `viper_ignition_aura_port_smoke` 의 prewarm 루프와
  `stutter_b_boot_warmup_smoke` 를 돌려 스텝 계약이 온전한지 확인하라.
- CI 워크플로와 pre-push 목록에서 `viper_shadow_step_lockon_indicator_smoke` 를
  **같은 커밋에서 둘 다** 제거하라. 두 목록의 락스텝은 `comm` 대조로 증명할 것.

### B-2. 각도 발차기 렌더 (`viper_skill_shadow_effect_renderer.gd:56-118`)

`draw_shadow_step_hologram` 을 회전 가능한 형태로 바꾼다.

**각도 입수 — 런타임이 단일 진실 원천이다.**

```gdscript
var kick_angle: float = 0.0 if runtime.shadow_hologram_kick_dir > 0 else PI
var supplied: Variant = runtime.get(&"shadow_kick_angle")
if supplied is float or supplied is int:
    kick_angle = float(supplied)
```

`shadow_kick_angle` 은 배치 SW-A 가 신설한다(라디안, `+x = 0`, 화면 y 는 아래가 양수라
**위쪽 공은 음수 각도**, 원점 = 도착지 패들 중심). `get()` 폴백을 두면 SW-A 착지 전에도
이 배치가 단독으로 컴파일·동작한다. **필드를 이 배치에서 선언하지 말 것** — 9/7 에
씰 픽스처가 부모 필드를 재선언해 "member already exists in parent class" 로 파싱 3중
RED 가 났다. 씰 스텁이 필요하면 `RefCounted.new()` + `get()` 기반으로 짜라.

**시트 기준 방향 보정**: 우향 시트는 기준이 `+x`, 좌향 시트는 `-x` 다.
`sprite_rotation = kick_angle` (우향), `kick_angle - PI` (좌향). 시트 선택 자체는
`shadow_hologram_kick_dir` 로 현행 유지한다.

**회전 피벗**: 스프라이트 중심 `(center_x, visual_top_y + visual_size.y * 0.5)`.
발끝 고정이 아니라 몸 중심 회전이다 — 레퍼런스 4장이 몸 전체가 각도로 기운 그림이다.

**드로우 방식**: `draw_texture_rect_region` 은 회전을 못 한다. **`draw_primitive` 로
4점 텍스처 쿼드**를 낸다(GRT-066: `draw_colored_polygon` 은 호출마다 삼각분할이라
볼록 쿼드도 12.7us/쿼드, +461%). UV 는 **정규화 좌표**여야 한다(GRT-033: 비정규화 UV =
보이지 않는 쿼드). 640x320 시트의 프레임 UV 는 `Rect2(col * 0.25, row * 0.5, 0.25, 0.5)`.
`draw_set_transform` 경로를 택하려면 caller transform 을 **IDENTITY 로 리셋하지 말고
원래 값으로 복원**해야 한다(GRT-061) — `draw_primitive` 쪽을 권한다.

**잔상 8장**: 오프셋을 x 축 고정에서 **킥 방향 벡터**로 바꾼다.
`Vector2.RIGHT.rotated(kick_angle) * g_ease * (8.0 + i * 18.0)`.
잔상도 본체와 같은 회전을 쓴다. 개수·감쇠·알파 커브는 현행 유지(회귀 금지).

**비유도 발동은 픽셀 동일해야 한다.** `shadow_kick_angle` 이 `0.0`/`PI` 인 경로에서
현행 축 정렬 렌더와 결과가 같아야 한다(회전 0 또는 180°). 이것을 씰로 못 박아라.

**연출 예산**: 쿼드 수는 현행과 동일(잔상 8 + 본체 1 = 9). 회전으로 draw 수가 늘면 안 된다.
`clamped_lod_scale` 감축 동작도 현행 유지.

### B-3. 판정은 건드리지 않는다

타격 판정·사거리·확정 타격은 전부 배치 SW-A 소유다. 이 배치는 **그리기만** 한다.
"각도로 그렸는데 판정이 안 따라온다"는 SW-A 쪽 결함이고, 발견하면 고치지 말고 보고하라.

## 4. 함정

- **GRT-016 (VISIBLE vs LIVE)**: 가시성 합집합에서 항을 빼면 그리기 경로가 조기 return
  한다. 표식 항은 빼는 게 맞지만, 홀로그램 항(`has_shadow_step_visuals`)까지 건드리면
  발차기가 통째로 사라진다. 반증으로 확인하라.
- **GRT-063 (베이크 소유자 부재)**: 텍스처 캐시를 지우면서 프리웜 스텝을 남기면 부트 RED,
  스텝만 지우고 캐시를 남기면 고아 파일이다. 둘을 같은 커밋에서 처리하라.
- **GRT-062 (동일 씬 전투종료 Detached-FX)**: `clear()` 정리 훅을 지울 때 다른 소비자가
  없는지 확인하라.
- **실창 캡처 stretch 축소 공허 GREEN**: 760x750 창에서 논리 해상도가 크면 배경이 화면
  일부만 덮어 before/after 가 같아진다. `content_scale` DISABLED 로 캡처하라.
- 회전한 스프라이트는 시트에 구워진 접지 그림자·발 밑 정렬이 같이 돌아간다. **각도가 큰
  경우(공이 바로 위) 픽셀 육안 검수 필수** — 어색하면 각도 상한을 임의로 넣지 말고 보고하라.
- `git add -A` 금지. 경로 인자 커밋(`git commit -- <경로>`) 금지 — 워킹트리 내용을 취해
  무관한 WIP 이 딸려 들어간다. 삭제 파일은 `git rm` 으로 정확히 지정하라.
- **워크트리 삭제 전 아트 소스·캡처 보존**: `--porcelain` 은 무시 파일을 세지 않는다.
  `codex_captures/`, `artifacts/`, `logs/` 는 증거다.

## 5. 씰

신규 `godot/tests/viper_shadow_step_angled_kick_smoke.gd` (또는 기존 shadow_step 씰 확장):

1. **각도 반영**: `shadow_kick_angle = -PI/2`(공이 바로 위) 를 넣으면 본체 쿼드 4점이
   회전한 좌표로 나온다. 축 정렬 rect 와 다른 것을 좌표로 단언하라.
   **불리언(`is_valid`, `emitting`)으로 때우지 말 것** — 결함이 끄는 축과 같은 축의
   값(쿼드 정점 좌표, 잔상 오프셋 벡터)을 노출해 단언하라.
2. **비유도 픽셀 동일**: `shadow_kick_angle = 0.0` / `PI` 에서 현행 축 정렬 rect 와
   동일한 4점이 나온다.
3. **필드 부재 트리**: `shadow_kick_angle` 이 없으면 `kick_dir` 폴백으로 축 정렬이 된다.
4. **표식 0**: 활주 중 draw 수가 0 이다(표식 제거 후). 이전 씰이 단언하던 ≤4 가 아니라 0.
5. **UV 정규화**: 프레임 8장 각각의 UV 가 `[0,1]` 범위 안이고 4열 2행 셀에 대응한다.
6. **쿼드 예산**: 홀로그램 1회 그리기의 draw 수가 현행과 동일(잔상 8 + 본체 1 이하).

**반증 (각각 RED 를 실제로 확인하고 보고서에 인용)**

1. 회전을 제거(각도 무시)하면 레그 1 이 RED
2. 잔상 오프셋을 x 축 고정으로 되돌리면 잔상 벡터 단언이 RED
3. UV 를 픽셀 좌표(비정규화)로 넘기면 레그 5 가 RED
4. 가시성 합집합에서 `has_shadow_step_visuals` 를 빼면 생산 draw 가 0 이 된다
5. 프리웜 step 6 만 지우고 텍스처 캐시 파일을 남기면 고아가 남는다(경고 스캔/로드로 확인)

## 6. 게이트

`godot/` 에서:

1. 집중 스모크: 신규 각도 씰, `viper_shadow_step_port_smoke`,
   `viper_shadow_step_lockon_smoke`, `viper_ignition_aura_port_smoke`(프리웜 루프),
   `stutter_b_boot_warmup_smoke`
2. `./tools/run_headless_load_check.ps1`
3. `./tools/run_warning_scan.ps1 -Paths <접촉 파일>` (전체 스캔 선재 실패는 분리 보고)
4. `git diff --check`
5. CI 락스텝: `.github/workflows/godot-ci.yml` 과 `godot/tools/run_pre_push_checks.ps1` 의
   테스트 목록을 `comm` 으로 대조해 동일함을 증명
6. **실창 캡처 4장** (760x750, `content_scale` DISABLED): 공이 우상단 / 바로 위 /
   좌하단 / 범위 밖(비유도 수평). 레퍼런스 스케치와 나란히 붙일 것.
   활주 중 캡처 1장을 추가해 **표식 원이 사라졌음**을 픽셀로 보일 것.

선재 RED 로 알려진 것(이 배치와 무관, 기준 HEAD 에서 바이트 동일하게 재현되면 통과 처리):
`viper_air_blade_venom_edge_fallback_smoke`,
`lingpet_mokrin_transform_registration_smoke`, `smasher_void_phantom_smoke`.

## 7. SW-A 와의 충돌 예상

두 배치가 같은 파일을 만진다. 통합은 merge-base 기준 3-way 로 한다.

- `scripts/characters/viper_skill_runtime.gd` — SW-A 는 `shadow_kick_angle` 필드 추가,
  SW-B 는 preload 1줄 + 프리웜 step 6 제거. **줄이 다르므로 충돌 0 예상.**
- `scripts/characters/viper_skill_reset_runtime.gd` — SW-A 는 각도 0 초기화 추가,
  SW-B 는 `ViperShadowStepLockonIndicatorRenderer.clear()` 제거. 인접 줄이라 **충돌 가능.**
- `docs/serin_whirlwind_kick_homing_contract.md` — SW-A 가 개정, SW-B 는 "표식 폐지"
  한 줄만 확인. **SW-A 를 우선**하고 SW-B 는 중복 서술을 넣지 말 것.

## 8. 보고 요구

- 파일별 변경 요약(삭제 파일 목록 포함)과 각 반증의 RED 로그 인용
- 실창 캡처 5장 경로 + 레퍼런스 대비 육안 판정
- 홀로그램 1회 draw 수 실측(개정 전/후)
- 착지 보류/블록된 항목이 있으면 명시적으로 분리해서 적을 것
