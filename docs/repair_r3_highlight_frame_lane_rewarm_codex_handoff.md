# 지시문 수리R3 — 하이라이트 frame-lane 재프리웜 (Codex)

발행: 관제탑 2026-09-04. 격리 워크트리 신규
`codex/repair-r3-highlight-frame-lane-20260904`. **금지**: 본 트리 편집·통합·푸시.
자기 브랜치에 커밋 후 보고. 기준은 착수 시점 최신 HEAD.

⚠ **완전 체크아웃 필요.** 희소 트리에서는 자산 누락으로 스모크가 컴파일 단계에서
죽는다(9/4 실측).

## 이건 EH 가 범위 밖으로 뺀 근본 수리다

배치EH rev1(`cb0f0b45d`)은 결승골 구제·재생 중 렌더러 고정·startup 진단 로그
3건만 했고, "0클립 경로의 근본 수리는 별도 배치"로 명시해 뒀다. **이 배치가 그것이다.**

EH 진단에서 0클립 경로가 **프리웜/startup 실패**로 지목됐고, 관제탑 실측에서
`last_fallback_reason=frame_lane_not_prewarmed` 가 관측됐다.

## 증상 — HEAD 에서 재현되는 RED

씰 3종이 실패한다.

```
res://tests/victory_highlight_frame_lane_revival_smoke.gd
res://tests/victory_highlight_frame_product_smoke.gd
res://tests/victory_highlight_replay_smoke.gd
Smoke summary: PASS=0 FAIL=3 TOTAL=3
```

대표 단언:

```
victory_highlight_frame_product_smoke:
  same-stage frame-lane rewarm must finish through the production staged prewarm API
victory_highlight_playback_payloads:
  clip_payloads=0:1:state last_fallback_reason=frame_lane_not_prewarmed
  renderer=victory_highlight_renderer
```

즉 **동일 스테이지 재진입 시 frame-lane 재프리웜이 생산 staged prewarm API 를
끝까지 통과하지 못한다.** 그 결과 클립이 0장이 되고 합성 렌더러로 떨어진다.

**귀속 완료**: EH 생산 2파일(`victory_highlight_playback_state.gd`,
`victory_highlight_frame_capture_state.gd`)을 HEAD 로 되돌린 격리 측정에서도
PASS=0 FAIL=3 으로 동일했다. EH 무관이며 그 이전부터 있던 결함이다.

## 소유자 단서

- 프리웜 컨트롤러: `godot/scripts/core/battle_boot_resource_prewarm_controller.gd`
  (씰이 `:3` 에서 preload 하고 `prewarm_step(owner)` 를 호출한다)
- 재프리웜 시험 지점: `godot/tests/victory_highlight_frame_product_smoke.gd:439`
  `_test_same_stage_frame_lane_rewarm()`, 픽스처는 `:66-73`
  (`prewarm_calls < 2` 에서 false 를 돌려 **2단계 프리웜**을 흉내낸다)
- 소비: `victory_highlight_recorder.gd`, `victory_highlight_playback_state.gd`

픽스처가 "첫 호출은 미완료, 두 번째에 완료"를 모델링하므로, **staged 프리웜이
여러 프레임에 걸쳐 완료되는 계약**이 핵심이다. 동일 스테이지 재진입에서 그
스텝 루프가 끝까지 돌지 않거나 재시작되지 않는 쪽을 의심하라.

## 지시

1. **먼저 왜 완료되지 않는지 특정하라.** 스텝 루프의 종료 조건, 재진입 시
   상태 리셋 지점, `prewarm_step` 반환값 소비를 전수 확인하고 보고하라.
   추정으로 고치지 마라.
2. 고친 뒤 3종이 모두 GREEN 이 되는지 확인하라. **일부만 통과시키고 나머지
   단언을 지우는 수리는 반송 대상이다.**
3. **프리웜을 앞당겨 해결하지 마라.** 첫 가시 배틀 프레임이나 `_draw`/`_process`
   에서 동기 로드·대형 캐시 생성을 하면 안 된다(GRT-042). staged 경로를 고쳐라.
4. EH 가 방금 넣은 것을 깨지 마라.
   - 결승골 구제(3연속 오류와 겹쳐도 ring frame 선승격)
   - 재생 중 렌더러 키 고정
   - startup 폴백 진단 로그
   특히 startup 폴백 자체는 **남긴다.** 이번 수리로 0클립이 안 나오게 되더라도
   폴백을 제거하지 마라(A/B 정책은 여전히 보류 상태다).
5. 수리 후 startup 진단 로그가 **더 이상 `frame_lane_not_prewarmed` 를 찍지 않는지**
   확인해 보고하라. 그게 이 수리의 실효 증거다.

## 씰

- 씰 3종 GREEN.
- **역방향**: 수리를 되돌린 사본에서 3종이 다시 RED.
- 동일 스테이지 재진입 2회 이상에서 클립이 계속 생성되는 단언(1회만 되는 회귀 방지).
- 새 테스트는 CI·pre-push **각 1회** 등재, 락스텝 유지.

## 게이트

표준 전체. 실사용 경로이므로 **실창에서 같은 스테이지를 두 번 클리어해 두 번 다
녹화본 하이라이트가 나오는지** 캡처로 보여라. EH 가 남긴 QA 러너
(`victory_highlight_frame_product_pixel_qa`)를 재사용해도 좋다.
스모크·스캔 전 `godot/logs` 를 먼저 복사하라.
