# 화면 흔들림 전멸 버그 — 공용 감쇠 채널 진폭 = 강도 × 남은 초 (원본 사각 포락으로 복원 지시)

발행: 2026-09-02 관제탑. 사용자 보고: "지금 환격전은 아예 흔들림이 없음"(세린 선풍각·무영발·2차 무영발 타격).
격리 워크트리 신규 `codex/screen-shake-envelope-parity-20260902`(기준 = 현재 HEAD).

## 진단 (확정)

`godot/scripts/effects/battle_feedback_state.gd`
- `max_screen_shake(amount, intensity)` 는 `screen_shake = amount(초)`, `screen_shake_intensity = intensity(px)`.
- `update()` 가 `screen_shake` 를 `delta * 2.0` 속도로 0 으로 감쇠(= 지정 시간의 절반 만에 소멸).
- `get_shake_amplitude()` 가 **`intensity × screen_shake(남은 초)`** 를 진폭으로 쓴다.

결과, 모든 호출자의 실제 최대 진폭:

| 호출 | amount / intensity | 최대 진폭 | 실제 지속 |
| --- | --- | --- | --- |
| 선풍각 타격 (`viper_skill_core_flip_runtime.gd:184`) | 0.15 / 6.0 | **0.9px** | 0.075s |
| 무영발 2차 타격 (`viper_skill_marshal_kick_runtime.gd:304`) | 0.20 / 8.0 | 1.6px | 0.10s |
| 벽 반사 (`wall_bounce_state.gd`) | 0.05 / 2.5~5 | 0.25px | 0.025s |
| 패들 타격 (`paddle_bounce_rally_feedback_router.gd`) | 0.075 / 2.2 | 0.17px | 0.04s |
| 혼천흑창 폭발 (`viper_skill_chaos_spear_runtime.gd:118`) | 0.40 / 8.0 | 3.2px | 0.20s |

원본 pygame 은 `screen_shake_timer` 프레임 동안 `±screen_shake_intensity` px 를 **감쇠 없이** 매 프레임 난수로
적용한다(83059행). 세린 원본 값: 쉐도우 백스텝 타격 14f/6px, 마샬 킥 타격 12f/5px, 팬텀(2차) 20f/8px.
8/21 `8c0188683`(천뢰격 파리티)이 이 결함을 확인하고도 천뢰격만 `max_sustained_screen_shake`(사각 포락 채널)로
빼고 나머지 30여 호출자는 감쇠 채널에 남겼다. 그 스모크는 "감쇠 채널 무변경" 을 봉인해 버렸다.

## 수정 지시

1. **감쇠 채널 의미론을 원본 사각 포락으로**: `get_shake_amplitude()` 는 `screen_shake > 0` 인 동안
   `screen_shake_intensity` 그대로(곱하지 않음), `update()` 는 `delta` 1배로 감산·0 에서 하드 스톱. 지속 채널은
   같은 의미가 되므로 내부적으로 통합해도 되지만 API(`max_sustained_screen_shake`)는 유지. 최종 진폭 = 두 채널 max.
2. **호출자 재조정(원본 1:1)**: 원본 대응 지점이 있는 호출은 `amount = 프레임/60`, `intensity = 원본 px` 로:
   선풍각 타격 14/60·6, 무영발 타격 12/60·5, 2차 20/60·8, 무영발 벽 착지 6/60·3, 벽 다시 타기 4/60·2, 다이브 착지
   12/60·4, 혼천흑창 폭발 24/60·30(1차 14/60·18), 그 외 원본 61개 발동 지점 표를 `docs/` 에 붙이고 대조. 원본에
   없는 Godot 전용 호출(벽 반사·패들 타격·아이템 다수)은 값 유지하되 2px 미만이면 2px 로 올리거나 제거(관제탑 판단
   요청 목록으로 회신).
3. 천뢰격 파리티 스모크의 "감쇠 채널 무변경" 단언을 새 의미론으로 갱신. 천뢰격 자체 값은 불변.
4. 씰: 피드백 상태 단위 스모크(진폭==강도 유지·하드 스톱·max 병합·리셋 정리) + 선풍각/무영발/2차 타격 시 요청 값
   단언 + 역방향 RED(구 식 `intensity × timer` 사본 → 0.9px 단언 실패). **가시성 증거**: Vulkan 실창에서 선풍각
   타격 직후 연속 2프레임 캡처의 플레이필드 픽셀 차분 > 0 인 씰 1개(구 식에선 0 이었음을 함께 기록).
5. 표준 게이트 전체. 나이틀리 전용 스모크 중 흔들림 값을 단언하는 것이 있으면 목록으로 회신(수리 캠페인).
