# 지시문 배치EB rev1 — 비천보 3%를 거리 배율 레인으로 (반송)

발행: 관제탑 2026-09-04. 후보 `codex/feedback22-eb-numbers-copy-20260904`
tip **`2c45b695d`** 위에 이어서 작업하라. 새 워크트리·기준선 재시작 금지.
**금지**: 본 트리 편집·통합·푸시.

## 반송 사유

EB-1(비천보 3%)만 반송한다. **EB-2·3·4·5 는 그대로 유효하니 되돌리지 마라**
(유운보 3.0%, 합일 '득도'·'큰 깨달음' 문구 7로케일, 수호령 생명력 로딩 팁 정정).

### 1. 3%가 붙는 대상이 틀렸다 (사용자 판정 9/4)

`dash_distance_bonus_pct` 는 이름과 달리 **활주 지속 프레임**에 곱해진다
(`runtime_perk_effective_stat_query_surface.gd:449`). 활주는 마지막 20프레임에서
감속하므로(`smasher_dash_active_motion_resolver.gd` `DASH_BASE_SPEED 40`,
`DASH_DECEL_FRAMES 20`) 프레임 3% 증가가 거리로는 6.4% 로 증폭된다.

| | 프레임 | 거리 |
|---|---|---|
| 미수련 | 15.000 | **210.0px** |
| 후보본 3%(프레임 레인) | 15.450 | 223.5px |
| **사용자 의도 3%(거리 레인)** | 15.000 | **216.3px** |

사용자 확정: **`210 × 1.03 = 216.3px`**. 즉 3%는 거리에 붙는다.

### 2. 비회귀 바닥 씰을 삭제했다

`godot/tests/physique_training_display_apply_parity_smoke.gd` 에서
`SHIPPED_TRAINED_DASH_DISTANCE`, `SHIPPED_DASH_DISPLAY_DISTANCES`,
`SHIPPED_DASH_DISTANCES_72HZ` 상수와 그 바닥 단언을 통째로 지웠다.
기대값이 바닥을 뚫는다고 바닥을 없애면 회귀 방어가 영구히 사라진다.
**값이 바뀌면 바닥도 새 값으로 갱신하는 것이 정답이다.**

### 3. 설계 근거를 흔적 없이 지웠다

`physique_training_catalog.gd` 의 `DASH_DISTANCE_AMOUNT := 20.0 / 3.0` 과
"15 기본 프레임을 정확히 16 프레임으로 만들어 240px 를 보존한다"는 주석을
삭제했다. 그 값이 왜 그 값이었는지가 사라진다.

## 지시

### EB-1a — 스탯 적용 레인을 거리 배율로 이동

- 거리 배율 레인은 **이미 존재한다.** 새로 만들지 마라.
  - `SmasherDashActiveMotionResolver.compute_total_dash_distance(duration, distance_multiplier)`
    는 거리가 배율에 정확히 비례한다.
  - `smasher_dash_motion_state.gd:25/114` `dash_distance_multiplier`,
    `smasher_dash_motion_update_resolver.gd:47`,
    `smasher_player_dash_controller.gd:323-334` 가 그 레인을 소비한다.
  - 현재 그 레인에 들어가는 값은 신비 주사위뿐이다
    (`character_info_overlay_stats_presenter.gd:147` `_mystic_dice_ratio`).
- `dash_distance_bonus_pct`(수련 + **샘터 기도** 합산)를 지속 프레임에서 빼고
  거리 배율에 곱하라. `runtime_perk_effective_stat_query_surface.gd:449` 의
  `get_dash_duration_frames` 에서 이 스탯 기여를 제거하는 것이 핵심이다.
- 카탈로그 `amount` 는 **3.0** 으로 둔다(후보본 유지).
- 판정 배율(훌륭 1.3배·회심 1.5배)은 거리 배율에 그대로 비례한다.

**기대 결과**: 일반 **216.30px** / 훌륭 **218.19px** / 회심 **219.45px**.

### EB-1b — 도달 범위를 전수 조사해 보고하라

레인 이동은 의미 변경이다. 아래를 **반드시 확인하고 보고에 적어라.**

- **활주 지속에 의존하는 소비자**: 수련해도 이제 지속 프레임이 늘지 않는다.
  무적 프레임, 활주 취소 창, 잔영호법 레이저 지속,
  `perk_fusion_returning_light_step_state.gd:216`,
  `smasher_dash_spirit_state.gd:95`(이미 `dash_distance_multiplier` 를 곱한다)
  가 의도대로 동작하는지 확인하라.
- **캐릭터정보창 귀속표**: `character_info_overlay_stats_presenter.gd:29/35/41/47`
  이 `get_dash_duration_frames` 를 `physique_dash_distance` /
  `dash_distance_bonus_pct` 에 매핑하고 있다. 레인이 바뀌면 이 매핑도 옮겨야
  TAB 분해가 올바른 출처를 가리킨다. `:676-677`(수련 행·샘터 기도 행)도 같다.
- **신화 아이템은 별도 스탯이다**: `dashgear_dash_distance_bonus_pct` 가
  `mythic_item_stat_bonus_runtime.gd:179` 에서 **여전히 프레임**에 곱한다.
  이번 범위는 수련·기도뿐이므로 **건드리지 마라.** 다만 "거리 보너스"라는
  같은 이름의 두 스탯이 서로 다른 대상에 붙는 상태가 남는다는 점을
  보고에 명시하라. 통일 여부는 사용자 판정 대상이다.

### EB-1c — 삭제한 것들을 되살려라

- 비회귀 바닥 상수·단언을 **복원**하고 새 기준으로 갱신하라.
  표시/60Hz 바닥 = `[216.30, 218.19, 219.45]`, 72Hz 바닥은 현행 측정 방식으로
  다시 산출해 리터럴로 박아라. 단언 문구도 "바닥 아래로 내려가지 않는다"는
  뜻을 유지하라.
- `physique_training_catalog.gd` 에 한 줄 주석을 남겨라. 예:
  `# 20/3% 는 15→16 프레임으로 240px 를 보존하던 구 값이다. 9/4 사용자 판정으로
  # 3% 를 거리 배율에 적용(210 → 216.3px)하면서 프레임 레인에서 분리했다.`

## 씰

- 카탈로그 `amount == 3.0` + 거리 3종이 216.30/218.19/219.45 인 단언(리터럴).
- **지속 프레임이 수련으로 변하지 않는다**는 단언(레인 분리 증명). 이게 없으면
  이중 적용이 생겨도 모른다.
- 샘터 기도가 같은 거리 레인을 타는 단언.
- 신화 dashgear 는 여전히 프레임 레인이라는 단언(의도적 분리 고정).
- 비회귀 바닥 단언 복원 + 역방향(값을 낮춘 사본에서 RED).
- 기존 전용 스모크 `feedback22_eb_numbers_copy_smoke.gd` 의 기대값 갱신.

## 게이트

표준 전체 + **실창 캡처**. 레인 이동은 활주 체감이 "길어짐"에서 "빨라짐"으로
바뀌므로 TAB 활주거리 표기와 실제 활주를 둘 다 확인하라.
헤드리스 로드가 후보 환경(희소 체크아웃)에서 RED 라면 그 사실을 보고에 적되,
**본 트리 착지 판정은 관제탑이 완전 트리에서 다시 돌린다.**
CI/pre-push 등재는 후보본이 이미 정확하니 유지하라(각 1회).
