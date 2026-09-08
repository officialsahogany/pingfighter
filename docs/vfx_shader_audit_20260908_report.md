# 셰이더·연출 보강 여지 조사 보고서 (2026-09-08)

사용자 요청: "환격전에서 연출이나 이펙트 중 셰이더가 필요하다고 느끼는 부분이나
좀 더 보완이 필요하다 싶은 부분이 있는지 조사".

이 문서는 조사 원문과 병렬 발행 계획을 담습니다. 실행 지시는 배치별 개별
문서에 있습니다.

## 조사 방법과 범위

- `godot/shaders` 전량(23개)과 이를 참조하는 스크립트 66개를 열거.
- 스테이지별 렌더러의 실제 드로우 코드를 직접 확인(요약 문서 신뢰하지 않음).
- 측정 레인 플래그(`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`)가 점유 중이라
  스모크 실행 검증은 하지 않았습니다. 아래 판정 중 "미실행"으로 표시한 항목은
  정적 소스 근거만 가진 상태입니다.

## 현황

셰이더 생태계 자체는 성숙합니다. 고아 셰이더는 없고, 23개 전부 실제 호출자가
있습니다. `battle_pso_prewarmer.gd`가 PSO 프리웜 owner 표를 들고 있고,
`battle_shader_pso_coverage_seal_smoke.gd`가 그 표를 씰로 강제합니다.

문제는 분포입니다.

| 영역 | fx_host | 전용 셰이더 |
| --- | --- | --- |
| stage3 앨리스·테디 | 4 | 4 |
| stage4 퐁크 | 13 | 공유 2 |
| stage5 홍련 | 8 | 0 |
| stage6 테트리서 | 0 | 0 |
| stage7 아카무 | 0 | 0 |
| stage8 미노타우로스 | 0 | 0 |

## 확정 발견

### F1. 셰이더 프리웜 씰이 하위 디렉터리를 열거하지 않음 (HEAD 선재)

`tests/battle_shader_pso_coverage_seal_smoke.gd:25`는
`DirAccess.get_files_at("res://shaders")`를 씁니다. 비재귀입니다.

따라서 `shaders/hud/*` 3개와 `shaders/playfield/*` 3개는 씰 계약 밖입니다.
그중 프리웜 언급이 0회인 것이 4개입니다.

- `hud/commando_firearm_hud_rainbow_border.gdshader` — 0회
- `hud/pillar_orb_liquid.gdshader` — 0회
- `playfield/starpoint_soft_halo.gdshader` — 0회
- `playfield/tower_route_collision_fx.gdshader` — 0회

`dash_token_boost_ring`(1회)과 `starpoint_drop`(3회)은 언급이 있으나 씰 밖인
것은 동일합니다. 첫 사용 프레임 셰이더 컴파일 스톨 위험(GRT-042 계열)이
계약으로 막혀 있지 않습니다.

판정: 정적 근거 확정, 런타임 스톨 실측은 미실행.

### F1 정정 (배치 V0 실행 결과, 2026-09-08)

위 표의 "프리웜 언급 0회 4종" 중 **`starpoint_soft_halo`는 오탐**이었습니다.

프리웜 파일 안의 경로 문자열을 센 결과였을 뿐이고, 실제로는 step10
(`_prewarm_common_starpoint_drop_shader`)이 부르는 `sync_drop`이
`common_starpoint_visual_host.gd:223-225`에서 헤일로 슬롯의 `ShaderMaterial`
까지 발행합니다. 커버됩니다.

`dash_token_boost_ring`도 step3에서 이미 프리웜됩니다.

따라서 실제 미프리웜은 3종입니다. `pillar_orb_liquid`,
`commando_firearm_hud_rainbow_border`, `tower_route_collision_fx`.
V0이 각각 step31·32·33으로 배선했습니다.

교훈: 프리웜 커버리지를 경로 문자열 계수로 판정하면 안 됩니다. 호스트가
간접 발행하는 슬롯까지 따라가야 합니다.

**잔여 갭(유예)**: `tower_route_collision_fx`는 배틀 부트에서 데워지는데 탑 경로
픽업은 `PHASE_ROUTE_AIM`(노드 사이 이동)에서 납니다. 프로세스의 첫 경로 서브는
여전히 콜드입니다. 정답 소유자인 타워 맵 쪽 프리웜이 존재하지 않아 후속 배치
안건으로 남깁니다.

### F1b. 워킹트리 신규 셰이더 2종이 씰 밖 (WIP 귀속)

`shaders/player_rain_wetness.gdshader`와 `shaders/vfx_forge_preview.gdshader`는
HEAD에 없는 미추적 WIP이고 `SHADER_PSO_COVERAGE`에 키가 없습니다. 최상위
디렉터리이므로 현재 워킹트리에서는 씰이 RED로 판정될 조건입니다.

이건 선재 결함이 아니라 진행 중 WIP의 미완 배선입니다. 해당 WIP 소유 세션이
마감할 항목이며, 별도 지시문 대상이 아닙니다. 다만 신규 셰이더를 추가하는 모든
레인이 같은 씰에 걸리므로 배치 V0에서 규칙을 명문화합니다.

### F2. 보스 피격 바디 반응 부재

`scripts/effects/impact_effects_renderer.gd:41-56`의 히트 플래시는 접촉 지점
좌표에만 그려집니다. 보스 스프라이트 본체는 피격에 무반응입니다.

바디 반응이 있는 유일한 경로는 전기 스턴이고,
`scripts/status/boss_electric_stun_visual.gd:8-15` 주석이 이미 같은 병의 교훈을
적어 두었습니다. "리치한 아크는 그렸는데 몸통은 가만히 있어서, 감전이 경련하는
보스가 아니라 태연한 보스 주변 장식으로 읽혔다."

`hit_flash` / `damage_flash` 계열 심볼은 보스 액터 렌더러 어디에도 없습니다.
`modulate`로는 흰색 과노출을 만들 수 없으므로 셰이더가 필수인 항목입니다.

생산 소유자: `scripts/ball/paddle_bounce_boss_post_hit_handler.gd`.

### F3. stage6 테트리서 — 셰이더 0, fx_host 0

보스 필살기 레이저가 `draw_line` 두 줄입니다
(`stage6_tetriser_playfield_renderer.gd:83-87`).

크리스탈 실드 블록은 `draw_rect` 네 개입니다(같은 파일 `:362-374`).

사용자 확정 규칙 "이펙트는 선 금지, 빛으로"의 정면 위반 후보입니다.

### F4. stage7 아카무 — 1413줄 전량 절차 드로우

분신, 홀로그램, 초고속 잔상, 대쉬 웨이크가 전부 `draw_circle` / `draw_rect` /
`draw_arc` 조합입니다. 플레이어 쪽에는 이미
`scripts/effects/paddle_hologram_glitch_renderer.gd`가 있는데 보스 쪽 홀로그램은
그 수준에 못 미칩니다.

### F5. stage5 홍련 — 화염 보스인데 전용 화염 셰이더 없음

`stage5_hongryun_inferno_charge/trail/burst_fx_host.gd` 3종이 신화 아이템용
`mythic_writhe.gdshader`를 빌려 씁니다. 정작 불꽃 셰이더
(`tower_reward_upgrade_success_flame.gdshader`)는 타워 보상 연출용으로 따로
존재합니다.

### F6. 상태이상 오버레이가 스트로크 기반

`scripts/status/status_effect_overlay_renderer.gd`의 보스 슬로우 파동과 퍽융합
정전기장이 `draw_polyline` / `draw_arc` / `draw_line`입니다. 상시 노출 요소인데
싸구려 선으로 그려집니다.

### F7. 화면 전역 후처리 사실상 부재

`BackBufferCopy` 사용처가 3곳뿐입니다(패배 색복원, 퐁크 환영 파문, 타워 흐름
렌더러). 히트스톱 색수차, 대쉬 방사 블러, 빙결 성에, 화상 열왜곡 같은 순간
후처리가 없습니다.

### F8. 전역 블룸/글로우 패스 부재 (사용자 결정 사항)

`WorldEnvironment`가 프로젝트에 하나도 없고 `project.godot`에 `hdr_2d` 설정이
없습니다. 모든 발광을 ADD 절차 드로우와 베이크 소프트글로우로 위조 중입니다.
GRT-047(ADD × 어두운 아트 = 더할 빛이 없다)의 근본 원인입니다.

이득은 가장 크지만 전 화면 아트 톤과 72FPS 예산을 동시에 건드립니다. 아트
방향 결정이므로 지시문을 발행하지 않고 사용자 안건으로 올립니다.

## 병렬 발행 계획

파일 소유가 분리되는지 실제로 대조했습니다. V1은 보스 액터 렌더러,
V2·V3·V5는 플레이필드 렌더러와 fx_host, V4는 상태 오버레이로 서로 겹치지
않습니다.

| 배치 | 레인 | 주제 | 문서 |
| --- | --- | --- | --- |
| V0 | Codex | 프리웜 씰 재귀화 + 미프리웜 4종 배선 | `vfx_shader_audit_v0_prewarm_seal_recursion_codex_handoff.md` |
| V1 | Claude | 보스 피격 바디 플래시 | `vfx_shader_audit_v1_boss_hit_flash_claude_handoff.md` |
| V2 | Claude | stage6 레이저·크리스탈 실드 | `vfx_shader_audit_v2_stage6_tetriser_beam_crystal_claude_handoff.md` |
| V3 | Claude | stage7 잔상·홀로그램·초고속 | `vfx_shader_audit_v3_stage7_akamu_afterimage_claude_handoff.md` |
| V4 | Claude | 상태이상 오버레이 선에서 빛으로 | `vfx_shader_audit_v4_status_overlay_light_claude_handoff.md` |
| V5 | Claude | stage5 홍련 전용 화염 셰이더 | `vfx_shader_audit_v5_stage5_hongryun_flame_claude_handoff.md` |

### 공유 충돌 파일 — 단 하나

`scripts/core/battle_pso_prewarmer.gd`의 `SHADER_PSO_COVERAGE` 딕셔너리입니다.
신규 셰이더를 추가하는 V1·V2·V3·V4·V5가 전부 이 표에 키를 넣어야 씰이 GREEN이
됩니다. 이 파일은 현재 본 트리에서 이미 더티입니다.

GRT-035(공유 큐 목록 삽입 × 형제 씰 절대-인덱스 트랩)를 피하기 위한 규칙을 전
배치에 동일 문구로 넣었습니다.

- 각 레인은 자기 키 1줄만 정렬 위치에 삽입한다.
- 이웃 줄을 재정렬하거나 공백을 정리하지 않는다.
- 절대 인덱스나 표 길이에 의존하는 씰을 새로 만들지 않는다.
- 프리웜 함수는 파일 끝에 추가하고 기존 함수 사이에 끼우지 않는다.

착지 순서는 V0을 먼저 넣어 표를 정돈한 뒤 나머지를 개별 판정합니다.

### 이번에 발행하지 않는 항목

- stage2 스타디움 전기 흐름(`stage2_playfield_renderer.gd:946-948`). 해당 파일과
  stage2 디렉터리에 진행 중 WIP(두더지왕, 미추적 원숭이 바나나 렌더러)가
  걸려 있어 병렬 레인에 넣으면 충돌합니다. stage2 WIP 마감 후 직렬 발행합니다.
- F7 화면 후처리. F8 결정과 기술 기반을 공유하므로 F8 뒤로 미룹니다.
- F8 전역 블룸. 사용자 결정 사항이라 지시문 대신 안건으로 올립니다.
