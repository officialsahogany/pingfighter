# NR-4 근두운비행 지면 그림자 — 검토 후보

`c1d3237bd`의 [NR-4 지시문](smasher_nimbus_ride_playtest2_directives_2026_09_14.md#nr-4-codex-레인--비행-중-지면-그림자를-바닥에-고정하고-높이에-따라-축소)을 구현했다.
집중 기능/호환 게이트 GREEN, 빌더 키 제거 반증 RED, 실제 Vulkan 프레임버퍼 확인 GREEN이다.
착지와 push는 하지 않았다. 착지는 관제탑 소유다.

## 기준과 격리

- 브랜치: `codex/smasher-nimbus-ground-shadow-20260914`.
- 지정 트리 `C:/codex_gate_trees/mi_e_bf763d0_20260910` 재사용. 시작 detached SHA는
  `cf6275740ea09d7ae0f563b21b4afdc32c7c59e4`였다. 새 워크트리/완전 시딩 없음.
- 최초 본 트리 관측은 `c1d3237bd9758bb66cfd395e3a192cf24305ca2a`였고, 구현 전 재스냅샷에서
  `4667a1a04e93136d31b0fbdc793bb5977ae6e04b`로 전진했다. 해당 최신 HEAD까지 fast-forward한 뒤 구현했다.
  스테이징 직전에도 본 트리 HEAD는 동일했다. `D:/main/bosspong`은 읽기만 했다.
- 지정 트리에는 이전 작업의 잠금과 949개 원시 status 항목(시딩 에셋 916, 미추적 import 33)이
  이미 있었다. 명시된 재사용 지시에 따라 이 상태를 그대로 보존했다. 초기 인덱스는 비어 있었다.
  이번 후보는 아래 구현/검증/보고/캡처 6경로만 포함한다.

## 변경과 불변 경로

생산 코드 변경은 `battle_draw_actor_context.gd`의 두 줄이다. 스매셔의 근두운이 airborne일 때
최상위 actor 컨텍스트에 `viper_jetpack_floor_y`와 `viper_jetpack_altitude_ratio`를 설정한다.
고도는 `clampf(offset_y / 350.0, 0.0, 1.0)`으로 전달한다. LAUNCH/FLY/LAND 모두 같은 경로이며
IDLE에서는 두 키를 생성하지 않는다.

**지시문 가정과 다른 실측:** `player_floor_y`는 플레이어 제어 config에 있지만, 실제 actor 입력을
만드는 `battle_draw_playfield_scene_context`에는 없다. 입력에 값이 있으면 그대로 사용하고,
없는 현재 생산 경로에서는 같은 정의인 `750.0 - player_paddle_size.y`를 사용한다.
패들 높이 50에서는 floor=700이다. 별도 소유권 이동이나 렌더러 보정은 추가하지 않았다.

`stage1_player_actor_renderer.gd`, 세린 분기/상태, pillar 컨텍스트, 근두운 상태는 무변이다.
중첩 `nimbus_ride`도 기존 7키 집합 그대로다:
`state, offset_y, launch_t, trail_samples, smoke_puffs, cloud_anchor, airborne`.
기존 렌더러의 최대 고도 폭 배율 0.58과 알파 계수 0.62를 그대로 사용한다.

## NR-21 수치 씰

`smasher_nimbus_ride_smoke.gd`에 NR-21을 추가했다. 실제 actor 빌더 결과를 실제 actor 렌더러
`draw()`에 전달하고, 트리에 붙인 기록형 canvas의 `_draw()`에서 `draw_soft_shadow_ellipse` 호출을
기록한다. 테스트가 그림자 좌표/폭 공식을 대신 실행하지 않는다.

| 레그 | 최종 관측 |
| --- | --- |
| IDLE | floor/ratio 키 모두 없음 |
| FLY offset 350 | floor=700, ratio=1.0 |
| FLY offset 175 | ratio=0.5 |
| LAND 실제 다음 tick | offset=165, floor=700, ratio=0.471429 |
| LAUNCH offset 40 | floor=700, ratio=0.1142857143 |
| 중첩 키 | 7개 및 위 집합 일치 |
| 렌더러 IDLE | 그림자 호출 1회, rect y=744.000, 폭=204.750 |
| 렌더러 FLY 350 | 그림자 호출 1회, rect y=744.000, 폭=118.755, 폭 비율=0.580000, 전달 알파=0.178766 |

두 렌더러 호출의 idle hover clock을 0으로 고정했다. 기존 hover 배율도 동일하게 적용되므로
폭 비율 0.58을 직접 비교할 수 있다. 전달 알파는 기존 hover 보정까지 포함한 값이며, 0.62는
그 알파 계산에 곱해지는 고도 계수다.

## 의도적 RED

두 빌더 키 설정만 임시 패치로 제거하고, 기대값이 그대로인 스모크 래퍼를 실행했다.
실제 wrapper exit 1을 확인한 뒤 같은 두 줄을 복구했다. 로그:
`D:/tmp/nr4_20260914/red_builder_keys_removed.log`.

```text
NR-21 RED FLY350 floor=<null> ratio=<null>
NR-21 RED renderer IDLE y=744.000 width=204.750 FLY350 y=394.000 width=204.750 width_ratio=1.000000 alpha=0.265400
NR-21 RED FLY175 ratio=<null>
NR-21 RED LAND offset=165.0 floor=<null> ratio=-1.000000
NR-21 RED LAUNCH40 floor=<null> ratio=<null>
smasher_nimbus_ride_smoke: FAIL failures=5
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

개발 중 첫 기록형 fixture는 `_draw()` 밖에서 실제 fallback sprite draw를 호출해 Godot 오류로
실패했다(`smoke_initial.log`). 트리에 붙인 canvas의 실제 `_draw()` 경로로 고쳤다.
이 fixture 오류는 위의 의도적 RED와 구분한다.

## 최종 게이트와 실창

로그 루트: `D:/tmp/nr4_20260914/`.

| 게이트 | 결과 / 로그 |
| --- | --- |
| 근두운 + 세린 제트팩 스모크 | wrapper exit 0, `Smoke summary: PASS=2 FAIL=0 TOTAL=2` / `smoke_final.log` |
| 접촉 `.gd` warning scan `-Paths` | 3개 검사, wrapper exit 0, GDScript 경고 0 / `warning_final2.log` |
| headless load | wrapper exit 0, `graceful headless shutdown complete`, `Godot headless load check passed.` / `headless.log` |
| Vulkan 실창 | wrapper exit 0, `ok captures=1 shadow`, 760×750 / `windowed_final2.log` |
| diff | 정확한 6경로 스테이징 후 `git diff --cached --check` exit 0 |
| CI/pre-push 목록 | 532개 락스텝, 기존 allowlist 5개, new=0 stale=0 errors=0 / `inventory.log` |

CI/pre-push 목록은 변경하지 않았다. 위 목록 검사는 전체 CI/nightly 실행의 증거가 아니다.
모든 Godot 검사는 기존 `-AllowDuringPlay` 선언 래퍼·BelowNormal·고유 엔진 로그를 사용했고,
호출자 우선순위는 `finally`로 복구했다. 다른 게임/에디터 종료나 headless import는 하지 않았다.

실창 재현: `godot/`에서 `./tools/run_nimbus_ride_windowed_qa.ps1 -Shadow`.
실제 main scene을 부트하고 컨트롤러의 S 더블탭·LAUNCH·상승 입력을 통과한다.
캡처는 물리 위치 `(500, 350)`, offset=350, FLY, 잔상 4샘플이다.
화면은 760×750, root content scale은 DISABLED이며 기존 playfield 변환은 그대로다.

![FLY 350, 바닥 경계에 작아진 그림자](qa/smasher_nimbus_ride_20260914/14_fly_ground_shadow.png)

어두운 바닥 경계의 그림자가 약하게 보이므로 QA 안에서만 shape helper의 그림자 출력을 한 프레임
생략한 뒤 다시 켜서 픽셀 차이도 확인했다. 켠 프레임만 위 PNG로 저장한다. 실제 helper의 드로우는
그대로 위임하며 검사 후 원래 helper를 복구한다. ROI `(465,665)`–`(640,706)` 안에서 RGB 각 채널이
0.002 이상 어두워진 **1,259픽셀**, 관측 bounds는 `(492,694,120,12)`였다. 실제 renderer rect:
`[P: (518.4893, 744.0), S: (118.0214, 11.53987)]`. 실창의 hover clock은 진행하므로 고정 clock
스모크의 폭 118.755와 약간 다르다. 그림자는 공중 구름을 따라가지 않고 하단 바닥 경계에 남는다.

기존 Vulkan/RGB8 변환 및 ObjectDB/RefCounted 종료 경고는 남아 있으며 래퍼의 serious-error 분류는
통과했다. 이를 전역 경고/종료 수명 문제 해결로 보고하지 않는다. 접촉 GDScript 경고 0은 별도 결과다.
