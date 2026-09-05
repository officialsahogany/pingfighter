# 지시문 FB22-EC rev1 — 수호령알 흡수 강화 컷인, 건너뛰기 입력이 남은 롤(2~5회)을 통째로 버린다 (Codex)

발행: 관제탑 2026-09-05. 사용자 보고: "액티브 아이템 수호령알이 깨어난 후 흡수하기를 누르면 최대 5회(랜덤)까지
반복해서 수호령 강화가 진행되어야 하는데 1회만 진행하고 종료된다".
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb22-ec-rev1-enhance-cutin-skip-20260905`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.

## 관제탑 확정 원인 (7/28 단일 롤 시대의 "건너뛰기=취소" 매핑이 9/4 EC3/EC4 순차 롤 대기열을 비운다)

- 흡수 시 `lingpet_guardian_enhance_flow_coordinator.gd:150-195 trigger_from_absorption` 은 1~5회 전부를 **즉시 적용**
  (`apply_random_roll` 반복, 게임플레이 RNG 소비)하고 결과 배열을 `_presentation.complete_roll_sequence` 에 넘긴다.
  프레젠테이션 코디네이터(`lingpet_guardian_enhance_presentation_coordinator.gd`)는 `_queued_rolls` 에 쌓고 첫 롤을
  시작하며, `advance()` :169-193 이 자연 종료(closed)마다 `_start_next_queued_roll` 로 다음 롤을 잇는다.
  → 입력이 없으면 1~5회가 정상 재생된다(관제탑 헤드리스 프로브: 아이템 알 → 부화 → 획득 컷인 → 흡수 →
  실제 idle 펌프 `battle_lingpet_ungated_idle_coordinator.process_ungated` 로 시퀀스 1..5 각 83프레임 재생 확인).
- 그러나 컷인 중 **스페이스/엔터/`ui_accept`/패드 확인·RT** (`_is_confirm_event`) 와 **ESC** 는
  `battle_lingpet_priority_input_router.gd:79-99 _handle_guardian_enhance_cutin_input` 이
  `runtime.cancel_guardian_enhance_cutin(registry)` 로 보낸다(7/28 `388f55743`·`91530076c`, 당시엔 롤이 1개뿐이라
  "건너뛰기 = 즉시 닫기" 가 맞았다).
- `cancel()` :194-206 은 첫 줄에서 `_queued_rolls.clear()` 한 뒤 `_finish_modal_time` 까지 부른다. 즉 롤 1 재생 중
  플레이어가 확인/ESC 를 한 번 누르면 롤 2~N 컷인이 **전부 소실**되고 모달 정지도 풀린다. 사용자가 본 "1회만 진행하고
  종료" 가 이것이다. (마우스 클릭은 이 핸들러가 처리하지 않아 영향 0.)
- 효과 자체는 위 :158-177 에서 이미 다 적용됐으므로 **스탯은 맞고 연출만 사라진다**. 사용자 체감으로는 구분되지 않는다.
- 씰이 결함을 보호 중(GRT-053 계열): `tests/guardian_enhance_cutin_lifecycle_smoke.gd:199` 가 라우터 소스 문자열
  `_is_confirm_event(event) and runtime.has_method("cancel_guardian_enhance_cutin")` 을 핀으로 박아 "확인=즉시 취소"
  를 고정한다. :186 의 단일 롤 스킵 레그와 `guardian_enhance_modal_time_freeze_smoke.gd:266` 의 취소 즉시 해제 레그도
  대기열이 있는 상황은 다루지 않는다. `feedback22_ec_guardian_egg_smoke.gd:126-127` 은 순번 메타만 단언하고 입력 레그가 없다.
- 실창 로그 3세션(9/5) SCRIPT ERROR 0 — 오류로 끊기는 것이 아니라 설계된 취소 경로다.

## 설계 목표
1. 컷인 중 건너뛰기 입력(확인 계열·ESC 모두)은 **지금 재생 중인 롤 하나만** 닫고, 대기열에 다음 롤이 있으면 **같은 프레임에**
   다음 롤을 시작한다. 마지막 롤에서의 건너뛰기만 시퀀스를 끝내고 모달 정지를 해제한다.
2. 대기열 전체 소거는 수명 이벤트(`lingpet_egg_runtime.gd:2560 apply_save_snapshot`, :2649/:2655 `reset_round`)에만
   남긴다. 기존 `cancel_guardian_enhance_cutin` 의 의미(전체 취소+모달 해제)는 그대로 두고 **별도 API** 로 롤 스킵을 만든다.
3. 롤 사이 스킵에서는 모달 정지·스킬 쿨다운 정지가 **끊기지 않는다**(`_finish_modal_time` 호출은 대기열이 빌 때 1회만).
   재진입(pause 재호출)도 없어야 한다.
4. 오디오: 스킵 시 현재 롤의 프레젠테이션 오디오 정지 + 페이즈 상태 리셋 후 다음 롤 인트로 오디오가 정상 시작
   (`advance()` 의 closed 분기와 동일한 순서).

## 지시
1. 프레젠테이션 코디네이터에 `skip_current_roll(registry, owner) -> bool` 추가: `_cutin_state.cancel_immediate()` →
   `_stop_audio`/`_reset_audio_phase_state` → `_start_next_queued_roll(registry, owner)` 가 false 면 `_finish_modal_time`.
   `cancel()` 은 변경하지 않는다. egg_runtime 에 `skip_guardian_enhance_cutin_roll(registry) -> bool` 위임 추가(최소 헝크,
   egg_runtime 은 본 트리에 타 세션 WIP 가 있다).
2. `_handle_guardian_enhance_cutin_input` 의 ESC 분기(:91-92)와 확인 분기(:96-97)를 새 스킵 API 로 바꾼다. 모달 게이트
   훅(GRT-058)·핸들드 마킹·리드로우는 그대로.
3. `battle_overlay_input_priority_preservation_smoke.gd:173` 의 가짜 런타임에 새 스킵 메서드 스텁을 추가해 GREEN 유지.
4. 씰 (모두 정/역 라인 보고):
   - `guardian_enhance_cutin_lifecycle_smoke`: :199 소스 핀을 새 API 핀으로 교체하고, **생산 경로 레그** 추가 — 아이템 알
     픽스처에서 `set_guardian_enhance_roll_rng_for_tests` 로 3회 이상 나오는 시드를 고정해 흡수 → 롤 1 재생 중
     `BattleSceneInputController.handle_unhandled_input(스페이스 InputEventKey)` → 같은 프레임 `is_active` 유지·스냅샷
     `result.sequence_index == 2`·`get_queued_roll_count_for_tests()` 1 감소 → ESC 로 롤 2 스킵 → 순번 3 → 마지막 롤 스킵 후
     비활성. `reset_round` 레그에 "대기열 3개 상태에서 reset_round → 대기열 0·비활성" 단언 추가. 역방향: 스킵을 다시
     `cancel` 로 매핑하면 RED.
   - `guardian_enhance_modal_time_freeze_smoke`: 흡수 레그에 "롤 1 스킵 후 `_skill_cooldown_pause.is_active()` 유지,
     `skill_clock.pause_calls` 불변(재진입 0), 마지막 롤 스킵에서만 해제 1회" 추가. 기존 취소 레그(:266)는 유지.
   - 두 씰은 현재 CI/pre-push 미등재다. 등재하라(락스텝). `feedback22_ec_guardian_egg_smoke`·
     `lingpet_guardian_enhance_flow_coordinator_owner_smoke`·`guardian_enhance_buff_apply_smoke`·
     `lingpet_one_guardian_roster_smoke`(:496 의 소스 검색은 reset_round 의 cancel 호출을 찾으므로 영향 없어야 함) GREEN 유지.
5. 실창 캡처(Vulkan) 3장 + 로그: 아이템 알 흡수 후 롤 1 재생 중 스페이스 직후 프레임(롤 2 인트로), 그 다음 ESC 직후 프레임
   (롤 3), 마지막 롤 종료 후 전투 복귀. 세션 로그 SCRIPT ERROR 0. 5회 배치가 안 나오면 시드 고정 디버그 경로로 재현해도 된다
   (그 경로를 프로덕션에 남기지 말 것).
6. 표준 게이트 전체(접촉 .gd 경고 스캔, headless load, diff --check).

## 범위 밖
컷인에 "N/M" 순번 표기 추가(현재 HUD 에 없음 — 별건으로 판단 후 제안만), 롤 길이·연출 변경, 흡수 확률·강화 산식,
마우스 클릭을 건너뛰기로 승격.

## 보고
원인 재현(롤 1 중 확인 입력 → 대기열 0 로그), diff 요지, 씰 정/역 라인, 캡처 3장, 브랜치 tip SHA·접촉 경로.
