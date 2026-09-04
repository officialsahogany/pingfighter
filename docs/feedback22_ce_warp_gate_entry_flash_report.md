# 배치 CE 착지 보고 — 건곤환문 차원문 번쩍 (피드백22 원문 18)

기준 HEAD `0dcc7c062` · 브랜치 `claude/fb22-ce-20260904` ·
격리 워크트리 `D:/claude_tmp/bosspong_fb22_ce_20260904`.

## 요구와 판정

| 요구 | 처리 |
| --- | --- |
| 입장한 순간 통과한 쪽 문이 번쩍인다 | `wrap_player_position` 의 기존 두 분기에서 단일 섬광 포탈을 띄운다 |
| 입장 판정이 이미 있는 곳에 훅 | 새 판정 없음. `player_pos.x < 0` / `player_pos.x + w > 760` 그대로 |
| 좌/우 중 실제로 통과한 문만 | `_spawn_wall_portal_pair` → `_spawn_entry_flash_portal(side)` 단일화 |
| 양쪽 다 번쩍이면 오답 | **이게 원래 상태였다.** 아래 "고친 결함" 참조 |
| 짧은 연출, 게임 흐름 정지 금지 | 상승 55ms + 감쇠 300ms. 히트스톱·시간정지·추가 셰이크 없음 |

## 고친 결함

착수 전 `wrap_player_position` 은 통과할 때마다 **양쪽 벽에 포탈을 짝으로**
띄웠다(`_spawn_wall_portal_pair("exit_left", 0.0, "enter_right", 760.0)`).
FX 호스트는 새 `spawn_msec` 을 문 슬롯이 물 때마다 `open_brightness` 점화
엔벨로프를 돌리므로, **두 문이 같이 번쩍이는** 상태였다 — 지시문이 명시한
오답 그대로다. 이제 통과한 벽 하나만 새 포탈을 받는다. 반대쪽 문은 상시
점등(`active`) 슬롯을 유지할 뿐 새 포탈을 받지 않아 섬광이 서지 않는다.

## 사용한 겹

### 절차 베이크 조각 — `scripts/effects/warp_gate_flash_texture_cache.gd` (신규)

알파 전용 흰색 조각. 색은 그리는 쪽에서 곱한다. 프리웜에서만 굽는다.

| 조각 | 크기 | 역할 |
| --- | --- | --- |
| `seam` | 64x256 | 문틀 세로 광검. 좁은 핫코어 + 넓은 블룸 + 방추형 웨이스트 + 상하 테이퍼 |
| `streak` | 256x64 | 가로 렌즈 스트릭. 문에서 필드 안쪽으로 터지는 옆광 + 중앙 매듭 |
| `crown` | 192x192 | 26갈래 방사 스파이크 관(장/단 교대) + 어깨 링 + 핫 코어 |

`crown` 은 공용 `ImpactFlareTextureCache` 의 18레이 `burst` 보다 촘촘하고
어깨 링이 있어 "봉인이 열린다"는 읽기를 준다. 픽셀당 최대 한 갈래만
기여하도록 각도 인덱스를 반올림해 굽기 비용을 상수로 눌렀다.

### 셰이더 — `smasher_warp_gate_fx_host.gd` 코어 쿼드 (`blend_add, unshaded`)

기존 포탈 코어 셰이더에 유니폼 하나를 더했다.

| 유니폼 | 구동 | 항 |
| --- | --- | --- |
| `entry_flash` (신규) | 슬롯별 Tween 엔벨로프 | `flash_iris`(홍채가 벌어짐) · `flash_band`(경질 충격 띠) · `flash_bloom`(디스크 전면 백열) |

- `flash_iris` = 벽쪽 슬릿이 `0.30 → 0.92` 폭으로 찢어지며 열린다.
- `flash_band` = `r = 0.12 → 1.17` 로 달려나가는 얇은 띠.
- 색은 `mix(color, mix(hot, white, 0.72), iris*0.85 + band*0.55)` 로 백열까지
  올리되 림에는 건곤환문 보라 정체색을 남긴다.
- 알파 상한을 `0.95 → 0.99` 로 올렸다(섬광 정점에서만 도달).

### 파티클 — `GPUParticles2D`

| 레이어 | 상태 | 비고 |
| --- | --- | --- |
| aura / spark / streak | 기존 3종 유지 | 상시 방출 |
| `entry_flash` (신규) | `one_shot`, `explosiveness = 1.0`, `amount 28`, `lifetime 0.34` | 통과 프레임에만 `restart()`. 문 목에서 폭발 후 `damping 320~720` 으로 급제동 |

슬롯당 시각 노드가 4 → 5 개가 되어
`warp_gate_fx_host_lifecycle_smoke` 의 자식 수 단언을 8 → 10 으로 갱신했다
(단언의 의미 — "포탈 2개면 슬롯 2개만 지연 생성" — 는 그대로).

### 즉시모드 겹 — `_draw_entry_flash_layers`

싸구려 둘레선 없음. 전부 채움 조각과 빛.

1. 광대 — 문 전체를 삼키는 넓은 빛무리(`glow`).
2. 스파이크 관 — `crown`, 정점에서 좁고 감쇠하며 벌어진다.
3. 문틀 광검 — `seam` 2겹(백열 좁은 심 + 보라 넓은 헤일로).
4. 가로 렌즈 스트릭 — `streak`, 필드 안쪽으로 밀린다.
5. 빛창 7개 — 문 **안쪽 반원으로만** 뻗는 회전 스트릭. 벽 바깥으로 안 나간다.
6. 핫 코어 — 흰 점 하나로 못 박는다.

빛창은 `draw_texture_rect` 가 회전을 못 하므로 정규화 UV 를 실은 사각
`draw_colored_polygon` 으로 그린다(GRT-033 미정규화 UV 소실 회피,
GRT-061 `draw_set_transform` 리셋 오염 회피).

**블렌드 예산(GRT-047)**: 코어 쿼드 셰이더와 파티클 3종은 ADD 다 — 어두운
플레이필드 위에 흰빛을 *더하므로* 더할 빛이 없는 반대 사례가 아니다.
호스트 `_draw` 즉시모드 겹은 노드에 material 이 없어 MIX 로 나가며,
어두운 판 위 고알파 백열이라 단단한 "번쩍" 윤곽을 준다. 블룸(ADD) +
경질 백열(MIX) 짝은 의도한 조합이고, 기존 소용돌이·조각·목 선의 블렌드는
건드리지 않았다.

### 트윈 엔벨로프

| 구간 | 길이 | 보간 |
| --- | --- | --- |
| 상승 | 55ms | `TRANS_CUBIC / EASE_OUT` |
| 감쇠 | 300ms | `TRANS_EXPO / EASE_OUT` |

`Tween.interpolate_value` 로 슬롯별 시각을 읽는다 — 파일의 기존
`open_scale` / `open_brightness` 엔벨로프와 같은 관용구다. 호스트의 상시
`pulse` / `breath` 루프 트윈은 그대로 산다.

포탈 수명은 `ENTRY_FLASH_LIFE_MSEC = 360ms` 로 일반 포탈(620ms)보다 짧다.

## 프리웜 지점

- `SmasherWarpGateState.prewarm_assets()` → `_presentation.prewarm_step()`
  → 스텝 2 에서 `WarpGateFlashTextureCache.prewarm_step()` 3회(조각 1개씩)
  → 스텝 3 에서 `WarpGateFxHost.prewarm_assets()`.
- 생성 소유자 실재 확인(GRT-063): `battle_boot_resource_prewarm_controller.gd`
  가 `"smasher_warp_gate_state"` 를 스매셔 모듈 키로 들고 `prewarm_assets()`
  를 호출한다(`:1648`, `:1752` 두 경로). 호출자 0 이 아니다.
- `_draw` / `_process` 안에서 굽지 않는다. 조각 getter 는 프리웜이 끝난 뒤엔
  캐시 반환뿐이다.

## 정리 경로

| 경로 | 처리 |
| --- | --- |
| 득점 · 서브 대기 · 라운드 재시작 | `ball_round_cleanup` → `reset_round()` → `pause_between_rounds()` : `portals.clear()` + `last_entry_flash_side = 0` + `hide_node_fx()` |
| 리셋 · 취소 · 스테이지 전환 | `reset()` : 같은 3종 |
| 호스트 숨김 | `set_active(false)` : one_shot 방출 중단 + `_slot_entry_flash_msec` 전부 -1 |
| 슬롯 반환 | `_apply_portal_slots` 비활성 분기에서 슬롯별 섬광 시각·방출 초기화 |
| `tear_down()` | `set_active(false)` 경유 후 트윈 kill |

## 프레임 비용 before / after

FX 호스트만 올린 격리 마이크로 벤치(2020x1246, Vulkan Forward Mobile,
RTX 5070, `Engine.max_fps = 0` + vsync 해제, 워밍 90프레임 후 300프레임 평균).
캡을 풀지 않으면 네 구성이 전부 48FPS 캡(20.833ms)에 눌려 구분되지 않는다.

| 구성 | ms/frame |
| --- | --- |
| D 통과 없음(상시 벽문 2) | 0.5715 |
| A **착수 전** 통과(상시 2 + 짝 버스트 2) | 0.8045 |
| B **착수 후** 통과 정점(상시 2 + 입장 섬광 1) | 0.8926 |
| C 착수 후 섬광 종료(슬롯만 남음, 엔벨로프 0) | 0.7770 |

- 정점 프레임은 **착수 전 통과 프레임 대비 +0.088ms**(72FPS 예산 13.9ms 의 0.6%).
- 통과 창 자체가 620ms(짝 버스트 수명) → 360ms 로 줄었다. 정점은 그중
  55ms 뿐이고 나머지는 감쇠한다.
- 섬광이 꺼진 뒤(C) 남는 비용은 포탈 슬롯 하나 값이며, 착수 전에는 같은
  자리에서 슬롯 **두 개**를 620ms 동안 물고 있었다.
- 엔벨로프가 0 이면 `_draw_entry_flash_layers` 는 첫 줄에서 반환하므로
  상시 부하는 유니폼 1개 갱신과 방출 꺼진 노드 1개뿐이다.

측정 스크립트는 일회성이라 커밋하지 않았다.

## 씰

| 씰 | 내용 |
| --- | --- |
| `warp_gate_entry_flash_smoke.gd` (신규) | 통과 1회 = 포탈 1개 · 통과한 쪽 kind/side/벽좌표 · 반대쪽 0개 · 경계 정지 프레임은 무섬광 · kind 정체색 · 호스트 슬롯 국소성 · 정리 경로 · 조각 프리웜 |
| `warp_gate_entry_flash_visual_qa.gd` (신규) | 실창 Vulkan 2020x1246 4장. 좌/우 벽 띠 휘도비로 "통과한 쪽만 밝아진다"를 픽셀로 판정 |
| `warp_gate_fx_host_lifecycle_smoke.gd` | 자식 수 8 → 10 갱신 |
| `warp_gate_port_smoke.gd` · `smasher_warp_gate_presentation_smoke.gd` · `warp_gate_afterimage_smoke.gd` | 무변경 통과 |

CI(`FOCUSED_SMOKE_TESTS`)와 pre-push(`$focusedSmoke`)에 새 스모크를 각 1회
등재해 락스텝을 유지했다.

### 역방향 RED (공허 GREEN 아님 증명)

생산 코드를 어긋내 두 씰이 실제로 잡는지 확인한 뒤 원복했다.

| 어긋냄 | 결과 |
| --- | --- |
| `_spawn_entry_flash_portal(-1)` → `_spawn_wall_portal_pair("exit_left", 0.0, "enter_right", FIELD_WIDTH)` | `warp_gate_entry_flash_smoke` **RED** 8건. 선두가 "one crossing must spawn exactly one portal, a pair would flash both doors" |
| `_get_slot_entry_flash` 의 슬롯 조회를 `_slot_entry_flash_msec.max()` 로 바꿔 섬광을 전 슬롯에 누출 | 픽셀 QA **RED** 4건. `crossed_left=2.093` vs `opposite_right=2.196` — 반대쪽 문이 오히려 더 밝아져 "통과한 문 우대" 단언이 깨짐 |

원복 후 전 게이트 GREEN: 경고 스캔 7파일 0건, 스모크 3/3, 헤드리스 로드,
`git diff --check`, 픽셀 QA `crossed_left=1.647 opposite_right=0.984
decay_left=1.062 crossed_right=1.634 opposite_left=0.963`.

## 열어 둔 판단

"통과한 쪽"을 **들어간 벽**(패들이 사라진 쪽)으로 읽었다. 원문
"입장한 순간 ... 통과한 쪽 문"의 직독이다. 반대 해석(나온 쪽 문)을 원하면
`wrap_player_position` 의 두 호출에서 인자 부호만 뒤집으면 된다
(`_spawn_entry_flash_portal(-1)` ↔ `(1)`). 그 외 코드는 그대로다.
