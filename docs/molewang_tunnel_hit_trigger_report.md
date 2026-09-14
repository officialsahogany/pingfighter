# 지굴왕 땅굴 파기 타격 발동 완료 보고

> 2026-09-14 번복: 사용자 결정으로 땅굴파기는 다시 자동 발동(`instant`, `update()` 소유)이다.
> 현행 계약과 증거는 `docs/molewang_tunnel_auto_trigger_report.md` 를 본다. 아래는 2026-09-03 착지 당시의 이력이다.

## 범위

- 작업 브랜치: `codex/molewang-tunnel-hit-trigger-20260903`
- 기준 HEAD: `f932b32d9cb0d83a27288d8097d7b67c3ac6ed26`
- 생산 소유자: `godot/scripts/stages/stage2/stage2_molewang_boss_state.gd`
- 생산 호출 경로: 보스 패들 충돌 -> `paddle_bounce_post_hit_handler.gd` -> `paddle_bounce_boss_post_hit_handler.gd` -> `stage2_boss_variant_skill_state.gd` -> `stage2_molewang_boss_state.gd::register_boss_hit`

## 구현 계약

- `update()`의 땅굴 파기 자동 시작 분기를 제거했다.
- `register_boss_hit()`에서 `can_activate_tunnel(context)`이 참이면 `_activate_tunnel(context, deps)`을 호출한다.
- 같은 타격에 땅굴 파기와 회전발톱이 모두 준비되면 땅굴 파기만 발동한다. 회전발톱의 타이머, 쿨다운, 음성은 소비하지 않으며 다음 보스 타격에서 발동한다.
- 땅굴 카드의 `trigger_type`은 `on_boss_hit`이고, `ready`는 실제 발동과 같은 `can_activate_tunnel` 술어를 사용한다. 따라서 `ready`는 자동 시전이 아니라 타격 대기다.
- `_activate_tunnel()`에서 잡은 출현 위치를 dig -> travel 경계에서 다시 계산하지 않아, 타격 순간의 플레이어 위치를 끝까지 유지한다.
- 땅굴 시작 타격에서는 일반 `hit_emerge_timer`를 지워 땅굴 dig 표현이 같은 렌더 채널을 우선 소유한다.

## 집중 씰

- 양성/오디오 레그: 준비 상태의 생산 보스 타격 한 번으로 땅굴 시작, `tunnel_cooldown=25`, 시작 오디오 정확히 한 번. 동시에 준비된 회전발톱 오디오는 0회이고 다음 타격에서 정확히 한 번 발생한다.
- 음성(negative) 레그: 준비 상태에서 갱신 루프를 10초 실행해도 타격이 없으면 땅굴/이동/오디오가 발생하지 않는다.
- 우선순위: 땅굴과 회전발톱 동시 준비 + 같은 타격에서 땅굴만 발동하고 공 속도/스핀에 회전발톱 보정이 섞이지 않는다.
- 카드 술어: `ready == can_activate_tunnel(context)`, `trigger_type=on_boss_hit`, 타격과 동시에 `ready -> casting`, 갱신만으로는 ready 상태를 유지한다.
- 목표 고정: 타격 뒤 플레이어 위치를 옮겨도 travel 진입 시 `tunnel_emerge_pos`가 타격 순간 값과 같다.
- 경계 회귀: 기존 자연 종료, 득점, 서브 대기, 라운드 재시작, reset, cancel(null), RNG 분리 씰을 그대로 통과한다.

집중 실행 결과는 `PASS=3 FAIL=0 TOTAL=3`과 `All Godot smoke tests passed.`였다.

- `stage2_molewang_boss_port_smoke.gd`
- `boss_skill_card_cooldown_contract_smoke.gd`
- `boss_gauge_to_cooldown_conversion_smoke.gd`

역방향 RED에서는 제거한 `update()` 자동 시작 분기를 임시로 복원했다. `stage2_molewang_boss_port_smoke.gd`가 `ten seconds of ready production updates must not auto-start Tunnel Raid without a boss hit`로 `PASS=0 FAIL=1 TOTAL=1`을 내고 종료 코드 1을 반환했다. 임시 분기를 제거한 뒤 같은 스모크는 다시 `PASS=1 FAIL=0 TOTAL=1`이었다.

## Vulkan 증거

실창 Vulkan Forward Mobile, NVIDIA GeForce RTX 5070, 2020x1246에서 정확히 두 장을 저장하고 육안 검사했다.

| 프레임 | 상태 | SHA-256 |
|---|---|---|
| `01_hit_frame_card_ready.png` | 타격 프레임, 카드 `ready`, `on_boss_hit` | `273D297BE98D607B7E7A83B165DA22BFF235055D509C8E2AC923C992B7B67116` |
| `02_next_frame_tunnel_dig_mound.png` | 다음 프레임, 카드 `casting`, `dig`, 마운드 표시 | `312E2ABA465BCA0B8CAA9CF6C55576C80B010C6A90D779FA85C48D57368304CB` |

캡처 경로는 `.godot/codex_captures/molewang_tunnel_hit_trigger_20260903/`이며, 두 파일은 서로 다른 해시와 정확한 2020x1246 크기를 가진다. 전용 래퍼는 `molewang_tunnel_hit_trigger_visual_qa: ok`와 두 상태 마커를 요구한다.

## 표준 게이트 분리

- touched GDScript 경고 스캔: 6/6, 경고 0건.
- 기존 9단계 땅굴 실창 Vulkan 회귀: dig/travel/emerge/return/idle 9/9, `feedback16_s3_molewang_tunnel_visual_qa: ok`.
- 수정한 3개 스모크는 현 CI와 pre-push 목록의 같은 순서에 이미 등록되어 있고 두 목록에는 차이가 없다.
- `git diff --check`: PASS.
- 격리 워크트리의 headless load는 정상 종료 마커까지 도달했지만, 태스크와 무관한 Git LFS 포인터 상태의 부팅/캐릭터 선택 PNG·WAV 및 누락 import 캐시를 로드하면서 serious-error 분류에 걸렸다. 이는 집중 스모크, 경고 스캔, Vulkan 실행에서 사용한 소스 및 `.import` 해시 호환 자산만 국소 보충한 격리 환경의 baseline RED이며, 이번 GDScript 변경의 컴파일/실행 실패로 판정하지 않는다.
