# PW-7 범퍼 페이로드·로프 조작감 완료 보고

상태: **review_pending**. 착지는 관제탑 담당.

- 기준선: `cc48bdccfc9b73ed317b6da93cf3577991768045`.
- 브랜치: `codex/wide-rope-feel-pw7-20260916`.
- 지정 트리: `C:/codex_gate_trees/d0_render_timing_20260912`.
- 후보 SHA: 이 보고서를 포함한 커밋이며 최종 응답에 전체 SHA를 기재한다.
- 증거 폴더: `C:/codex_gate_trees/pw7_evidence_20260916`.
- 전환 전 `fb20e9b234ae8ca540d76c4c9dac0a8c6cb33a51`; 승인된 branch +
  symbolic-ref 방식으로 전환하고 기준선까지 텍스트 15경로만 패치했다.
  시작 시 자산 유령 더티 203개 외 porcelain 0, index 0을 확인했다.
  해당 자산 203개의 SHA-256은 작업 후에도 모두 동일하다.

## 구현 및 소유 경로

| 요구 | 결과 |
|---|---|
| 아이템 슬롯 충돌 발동 제거 | `hud_obstacle_payload_resolver`의 아이템 분기와 전용 snapshot bridge 제거. 누구 공이든 슬롯·기력·투척 상태를 유지한다. 실제 수동 `use_slot`은 계속 성공한다. |
| 반사·피드백 유지 | 실제 이벤트 처리 경로에서 슬롯 rect 반사, `wall_hit` 1회, 기본 강도 0.58 펄스, 접촉 타임스탬프를 확인했다. 충전 큐와 payload debounce는 없다. |
| 걷기 접촉 입력 잠금 해제 | `player_movement_state`가 로프 상태의 player profile을 선택한다. `pending_walk_push`로 19.8px를 4f에 배분하고 입력 가속·위치 이동을 매 프레임 적용한다. `is_active()`는 걷기에 false다. |
| 활주 반동 두 배 | player profile의 28/0.86, 5f 스태거, 후딜 0. 양쪽 구슬에서 실측 약 199.6452px. 기존 wall clamp 및 반대 구슬까지의 여유를 검증했다. |
| 생명주기 | 리셋·로프 문맥 제거·새 활주에서 남은 걷기 밀림을 제거한다. 접촉 cooldown 10f와 paddle-hit 기록은 유지한다. |
| 보스 | 같은 상태 클래스의 기본 profile은 기존 4/0.80 및 5f + 14/0.86을 유지한다. 보스 AI·클램프 파일은 변경하지 않았다. |

생산 호출 경로는 actor update driver → 공통 Smasher player controller →
player movement/rope state이며, 공 슬롯은 ball event processor → payload
resolver 경로다. 일반 이동·활주 배율, 저항·면역 및 보스 경로도 검사했다.
새 자산·VFX 저작·게임플레이 RNG 변경은 없다.

## GREEN

모든 아래 통과는 실제 wrapper exit 0과 terminal line을 확인했다.

| 검사 | 증거 및 결과 |
|---|---|
| focused 8개 | `focused_final.log`: `Smoke summary: PASS=8 FAIL=0 TOTAL=8`, `All Godot smoke tests passed.` |
| 기존 이동 배율 2개 | `movement_regression.log`의 stage1 배율 씰 PASS; 구 99.6758px 기대 개정 후 `movement_final.log`의 wide 배율 씰 PASS=1 FAIL=0. 일반 이동 1.5배·활주 1.3배 유지. |
| headless load | `headless_load.log`: graceful shutdown 완료, `Godot headless load check passed.` |
| 수정 GD 경고 | `warning_final.log`: 13개 검사, warning 0. 추가 개정한 wide 배율 씰은 `movement_warning.log`: 1개 검사, warning 0. |
| CI/pre-push inventory | `inventory.log`: tests=575, missing=5, allowed=5, new=0, stale=0, errors=0. 기존 allowlist이며 manifest 변경 없음. 커밋 후 후보 tree로 재검증한다. |
| diff | 전체 `git diff --check` exit 0. |
| Vulkan | `vulkan.log`: NVIDIA RTX 5070, Forward Mobile/Vulkan, 1920×1080, bright_pixels=2901, rebound_px=199.6452, wrapper exit 0, tree_quit 확인. |

Focused 씰 목록:

1. `hud_bumper_payload_resolver_smoke`: 실제 gauge/grenade, player/boss/빈 타자,
   소모·즉발·투척 없음, 실제 수동 사용과 기력 충전 positive control.
2. `hud_obstacle_event_processor_smoke`: 물리 반사·기본 펄스·오디오 유지.
3. `route_aim_bumper_payload_gate_smoke`: 비전투 payload 차단, COMBAT 슬롯도 미발동.
4. `hud_bumper_gauge_refund_smoke`: 기력구슬 frame-end/next=500/500 유지;
   슬롯 충돌은 기력 10 유지 및 아이템 보존.
5. `player_rope_bounce_smoke`: 저항 0/50/100, 실제 방어구 면역, 양쪽 구슬·양방향
   다음 프레임 입력, 4f 밀림, frame scale 0.5/1/2, 경계·정리·actor driver.
6. `warp_gate_hud_anchor_smoke`: 활성 중 로프 제외, 만료 후 걷기 밀림/활주 복구.
7. `boss_rope_bounce_smoke`: 기존 약 20/100px 및 AI guard/clamp 유지.
8. `hud_rope_bounce_resolver_smoke`: 공유 접촉 geometry 계약 유지.

## 의도한 RED 3개 및 원복

임시 변경은 모두 지정 트리에 한정한 focused patch이며 검증 후 제거했다.
마지막 `focused_final.log`에서 원복 후 GREEN을 확인했다.

| 반증 | 로그 | 검출 |
|---|---|---|
| 아이템 분기에서 기존 `use_slot` 발동 복원 | `red_item_dispatch.log` | 실제 gauge/grenade에서 `PW7 no item payload`, inventory/throw/gauge 기대 실패. wrapper exit 1. |
| player 걷기도 기존 4/0.80 impulse 경로로 복원 | `red_walk_lock.log` | `walk contact never rope_locked`와 next-frame direction 실패. wrapper exit 1. |
| player `DASH_SPEED` 28→14 | `red_dash_distance.log` | dash_px=99.6758, `PW7 dash 200 px` 실패. wrapper exit 1. |

## 캡처 및 환경 한계

검토한 원본 캡처를 증거 폴더에 복사했다:

- `rope_before.png`
- `rope_dash_contact.png`
- `rope_rebound_end.png`: 구슬 접선에서 약 200 게임 px 떨어진 실제 캐릭터 도달점.

원본: `godot/.godot/pw2/captures/pw4_612_20260915172533300_dalji_stage1_1920x1080_rope_rebound_end.png`.
엔진 로그: `godot/.godot/pw4/vulkan_612_20260915172533300/engine.log`.
기존 PW-4 wrapper/marker 이름은 호환 식별자로 유지했다.

- **환경 RED 별도:** `warp_gate_port_baseline_check.log`는 engine exit 0/`ok`에도
  wrapper exit 1이다. 실패는 효과 시트 로드 기대(테스트 104행) 하나이며,
  `smasher_warp_gate_effect_sheet_imagegen_v1.png`가 현재 sparse tree에서
  skip-worktree(`S`)이고 파일이 없다. 요청된 자산 보존 범위에 따라 미실체화
  자산은 건드리지 않았다. 이 실행에서는 지시문 예시의 퍽 WIP RED는 없었다.
- Vulkan wrapper는 통과했으나 기존 자산/연출 경고가 있다: 누락된
  `battle_mudang_drum_rotation.ogg`, 미등록 `smasher_void_phantom_writhe` preset,
  종료 시 ObjectDB leak 경고. 따라서 이 캡처를 전체 자산 완전성이나 무누수
  종료 증거로 확대하지 않는다. headless load의 별도 무누수 게이트는 통과했다.
- 초기 이벤트 씰에 전체 payload fixture를 추가했을 때 종료 signal 11이 발생했다.
  이벤트 씰은 기존 경량 fixture와 발동 호출 감지 probe로 분리했고, 실제 아이템
  경로는 payload/refund 씰에 유지했다. 이후 이벤트 wrapper 종료까지 통과했다.
- full warning scan, 전체 nightly, 사용자의 실제 수동 조작감 평가는 미실행.
  본 트리의 editor/game 프로세스를 유지한 채 검증했고 headless import는 실행하지 않았다.

## 지시문 대비 필요한 기대값 개정과 가정

- `hud_bumper_gauge_refund_smoke`의 기력구슬 구간은 그대로이며, 이전 아이템
  소모 기대만 제거했다. `warp_gate_hud_anchor_smoke`의 활성 중 로프 제외
  계약은 그대로이며, 비활성 걷기 복구를 unlocked push로 개정했다.
- 인접 `wide_player_movement_scale_smoke`의 99.6758px 기대도 같은 새 계약으로
  개정했다. 퍽 배율이 반동 거리에 재적용되지 않는 비교는 유지했다.
- 걷기 반동은 입력 속도에 더하는 위치 오프셋이다. 기본 입력 가속/턴 관성은 유지한다.
- 보스 반동은 기존 값 유지라는 관제탑 가정을 적용했다. 지시문 범위의
  피드백 1·3·4만 처리했으며 2·5는 기준선의 별도 작업을 보존했다.
- PW-3의 과거 아이템 충돌 발동 요구를 폐기로 표시하고 architecture/ownership
  문서에 현재 profile 및 payload 경계를 반영했다.
