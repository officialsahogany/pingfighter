# 지시문 배치EJ — 무공 HUD 발동 FX 씰 RED 수리 (잔여 FB16-10) (Codex)

발행: 관제탑 2026-09-04. 격리 워크트리 신규
`codex/backlog-ej-perk-hud-seal-20260904`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고.

## 왜 지금 중요한가

피드백22-9 가 좌측 필러 무공 HUD 발동 이펙트를 **다시 손보라**고 요구했다(현재
너무 은은하다 → 강화). 그 작업은 Claude 레인이지만, **손대기 전에 회귀 방어가
살아 있어야 한다.** 지금 그 FX 의 유일한 CI 씰이 RED 라서 무엇을 깨뜨려도 모른다.

## 현행 RED (관제탑이 오늘 직접 실행해 확인)

`res://tests/feedback16_t3_perk_hud_activation_fx_smoke.gd` (CI·pre-push 등재됨)

```
ERROR: Drawing is only allowed inside this node's `_draw()` ...
   [0] _draw_black (res://scripts/core/battle_scene_frame_controller.gd:1272)
   [1] draw (res://scripts/core/battle_scene_frame_controller.gd:433)
   [2] _verify_drawer_modal_idle_and_frame_lifecycle (…smoke.gd:591)
ERROR: blocking overlay draw must invoke retained-HUD cleanup
ERROR: actual ball-speed debug overlay should still draw after retained HUD cleanup
ERROR: ball-speed debug overlay must hide z180 roots
   [1] _verify_freed_host_rebuild_boundary (…smoke.gd:748)
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

즉 결함이 **두 종류**다.

1. `_draw_black` 이 `_draw()` 바깥에서 `draw_rect` 를 호출한다(엔진 에러).
2. `_verify_freed_host_rebuild_boundary` 의 단언 3건 실패.

## 지시

1. **먼저 귀속을 확정하라.** 1번이 픽스처가 `draw()` 를 직접 부른 탓인지,
   생산 경로에도 존재하는 결함인지 가려라. 생산에서 `_draw_black` 이 호출되는
   경로를 전수 조사하고 근거를 보고에 실어라. **픽스처 문제라고 단정하고 테스트만
   고치는 것을 금지한다.** 생산 결함이면 생산을 고쳐야 한다.
2. 단언 3건(retained-HUD cleanup 미호출, 볼스피드 오버레이 미재개, z180 루트
   미은닉)도 같은 방식으로 귀속하라. 셋이 한 원인인지 각각인지 밝혀라.
3. 수리 후 **공허 GREEN 이 아님을 증명하라.** 각 단언마다 생산 코드를 어긋낸
   사본에서 RED 가 나오는지 확인하고 결과를 보고에 실어라. 씰이 GREEN 이라는
   사실만으로는 아무것도 증명하지 못한다.
4. 이 스모크는 FX 호스트의 시각 파이프라인(텍스처·셰이더·파티클·트윈·슬롯
   지오메트리 동기)을 검증하는 **유일한 CI 씰**이다. 커버리지를 줄여서 GREEN 을
   만들지 마라. 단언을 지우는 수리는 반송 대상이다.

## 배경 (참고)

FB16-10(=T3)은 `runtime_perk_hud_activation_fx_host.gd` 로 착지했고 4피스 조합
(전용 `.gdshader` preload, 12방사 링 오오라 + 스파크 2종 절차 베이크,
슬롯별 `GPUParticles2D` 풀, 슬롯별 `Tween` 풀)이 들어가 있다. 코드는 있고
자동 검증만 비어 있는 상태다. 실창 픽셀 캡처 또는 씰 수리 중 하나가 필요했고,
이 배치는 **씰 수리**를 택한 것이다.

## 씰

- 스모크가 GREEN 이고 **엔진 에러 0건**(래퍼가 exit 0 과 터미널 라인 양쪽을
  요구한다. `ok` 만 찍고 에러를 흘리면 여전히 FAIL 이다).
- 위 3번의 역방향 RED 결과를 보고에 표로 실어라.

## 게이트

표준 전체. `battle_scene_frame_controller.gd` 는 매우 붐비는 공용 파일이다.
착지 시 3-way 가 필요하니 **최소 슬라이스**로 고쳐라. 무관한 리팩터를 얹지 마라.
