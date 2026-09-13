# RS-1 ricochet_slash 구현 인계

상태: **격리 브랜치 검토 후보, 착지 보류**. 본 트리 편집·통합·푸시는 수행하지 않았다. 커밋 SHA는 최종 인계 메시지에 기록한다. 착지 책임은 관제탑에 있다.

## 기준선과 격리

- 시작 시 본 트리 HEAD: `7d5ec380a4f24e925c241272d3ec3329124e0b80`. `a263f22c5`의 후손임을 확인했다.
- 커밋 준비 시 본 트리는 다른 작업으로 `7af2aa238c83c2fcbc86439a7af8df4aa03847de`까지 진행했다. 지시문대로 작업 시작 시 기준선을 유지했으며 본 트리의 HEAD·index·WIP에 쓰지 않았다.
- 브랜치: `codex/viper-ricochet-slash-20260914`.
- 재사용 트리: `E:/claude_tmp/bosspong_sound_gate_db055c3e1`. 재사용 전 unlocked·porcelain 0, 기준선 이동 후에도 porcelain 0이었다. 기존 detached HEAD는 `db055c3e1`이었다.
- 새 완전 시딩 트리는 만들지 않았다. 메인에서 읽은 소스와 `.import`가 기준선과 호환되는 경우만 해시를 검증해 독립 캐시 파일로 복사했다. 원본이 다른 `nekuring_cutin_art.png`는 복사하지 않았다. 캐시와 재료 자산은 커밋 범위에서 제외했다.
- 검사 뒤 남은 두 재료 자산의 LFS 실물화는 원본 oid와 해시가 같음을 확인하고 정확한 검사 전 포인터 바이트로 되돌렸다. 후보에는 신규 아이콘 원본과 캡처만 포함한다.

## 구현 결과

같은 방향 A-A/D-D의 250ms 에지로 시작한다. 0.4초 동안 실제 플레이어 컨트롤 결과가 수평 반동을 소유하고 y는 고정하며, 패들 가드는 유지된다. 기본 참격 시트 8×32ms를 재사용하고 0.096초에 한 번 발사·기력 180 차감·22초 쿨타임을 등록한다. 반동은 반대 방향 96px의 ease-out 적분이며 벽에서 클램프한다.

검기는 볼 패스에서만 이동·수명·반사·공 타격·보스 타격을 처리한다. 15px/frame, 40도 상향, 반경 14, 96프레임, 좌우 margin 8 무제한 반사이고 천장 반사는 없다. 공 타격 뒤에도 생존하며 12프레임 재충돌 쿨다운과 검기당 한 번의 +30 보상을 가진다. 보스 적중은 검기를 제거하고 상태 시스템에 스턴·넉백을 맡긴다. 라운드 리셋 및 볼 패스 조기 반환 경계에서도 검기와 잔여 표현을 정리한다.

기력 보상 경로는 `ricochet_slash_state.apply_ball_motion` → `runtime_action_router.award_special_gauge(deps, 30, context)` → 결과의 `special_gauge` → `BallFrameMotionController._apply_viper_motion_result` → 최종 `BattleSceneBallSnapshotApplier`다. 충돌 중 `owner.set`은 없다. 검사에서 중간 owner 값 320 유지와 최종 owner 값 350 반영을 각각 확인했다.

참격 오디오는 기존 월담야습 경로를 재사용한다. 해당 실제 `GameAudio.play_viper_venom_attack`만 기존 오디오 전용 RNG로 바꿨다. 음정 범위 0.98~1.02와 재생은 유지한다. 메타데이터 목록은 247개 참조, 중복 제거한 사운드는 **225개**이며 새 사운드 자산은 없다.

## 검증 분류

- **기능 GREEN:** `accepted_functional.log`, wrapper exit 0, `Smoke summary: PASS=12 FAIL=0 TOTAL=12`. 신규 스모크는 **464 checks / 0 failures**, 지시문 15개 레그와 실제 컨트롤러·제트팩·상태 시스템·스냅샷 반영·실제 오디오 검사를 포함한다. 월담야습 3종, 비전 독점, 비급 입력 감사, 디버그 피커, 핵플립·쌍영분신·월영참, throw RNG, 선풍각 lockon 회귀가 함께 통과했다.
- **의도적 RED:** 아래 7개 역검증 및 실제 오디오 RNG 역검증 모두 wrapper exit 1과 결함 축의 실패를 확인했다. 임시 변경은 모두 복원했다.
- **warning GREEN:** `warnings_all_touched.log`, wrapper exit 0, touched 19 scripts, 경고 0.
- **창 모드 GREEN:** `windowed_final.log`, Vulkan 1.4.325 / Forward Mobile / RTX 5070, 760×750, `content_scale_mode=DISABLED`, wrapper exit 0. 실제 생산 컴포넌트 렌더러를 호출하는 전용 fixture다. 전체 게임 실플레이 승인을 대신하지 않는다.
- **harness GREEN:** canonical skill에서 ignored mirror 64개 파일을 생성한 뒤 `verify_agent_harness.ps1` exit 0. mirror를 직접 편집하지 않았다.
- **CI/pre-push GREEN:** 양쪽 529개 스모크, 신규 항목 각각 1개. `comm -3` 출력 없음, exit 0.
- **불변 Git tree inventory GREEN:** 529개, 기존 allowlist의 missing 5 / allowed 5, 새 누락 0 / stale 0 / errors 0. 신규 스모크가 실제 Git tree에 포함됨을 확인했다.
- **전체 로드·일부 회귀 RED:** 미실물화 LFS 원본·누락 import 및 기존 계약 실패가 남아 있다. `regression_inventory.json`에 테스트별 최신 결과와 원문 로그 위치를 기록했다. 전체 프로젝트 GREEN 또는 nightly 완료를 주장하지 않는다.

첫 47개 회귀 실행은 PASS 22 / FAIL 25였다. 여기에는 파일명에 prewarm이 포함된 전체 스모크가 포함된다. 신규 초식 등록으로 생긴 `perk_fusion_character_skill_edge_smoke`의 누락 감사 항목은 추가하여 수정했고, 최종 기능 묶음에서 통과했다. 호환 캐시 보충 후 관련 실패를 재검사한 결과는 위 JSON을 우선한다.

유효한 50개 테스트의 최신 결과는 GREEN 33 / RED 17이다. RED는 자산·import 실패 11개, 기존 소스 계약/동작 오류 3개(그중 character info는 자산 오류도 동반), 원인 미확정 timeout 3개로 나눴다. timeout은 `stage1_pillar_scene_prewarm`, `venom_mist_boot_prewarm`, `battle_boot_resource_prewarm`의 60초 제한이며 환경 원인으로 확정하지 않았다. 호환 캐시 보충 후 재실행한 묶음은 PASS 3 / FAIL 7 / TOTAL 10, wrapper exit 1이었다.

`viper_air_blade_venom_edge_fallback_smoke`는 신규 발동 훅을 끈 비교 실행에서도 같은 세 오류와 wrapper exit 1을 보였다. 해당 스모크와 월영참 모션 소스는 기준선과 동일하다. 이는 새 초식이 일으킨 발동으로 분류하지 않는다. `battle_transition_texture_prewarm_controller_owner_smoke`의 BattleResources 소유권 문자열 검사도 해당 검사와 소스가 기준선에서 바뀌지 않았다. `character_info_overlay_prewarm_smoke`의 Lunabi 98프레임 계약 오류와 누락 자산 오류는 별개로 남아 있다.

전체 로드의 첫 실패 자산 `assets/ui/loading/hwangyeok_ink_body_l1_v1.png`는 LFS 포인터 상태이며 소스와 sidecar가 기준선과 같다. 에디터가 열린 상태에서 headless import를 실행하지 않았다. 해시 불일치 자산을 메인 버전으로 대체하여 실패를 감추지 않았다.

## 역검증 원문

각 파일은 실제 실패 실행 로그다. 마지막 복원 상태에서는 신규 기능 스모크가 다시 GREEN이다.

보관 사본은 UTF-8과 행 끝 공백만 정규화했다. 각 사본 첫머리의 `source_log`는 원래 실행 로그 위치다.

| 주입 결함 | 로그 | 관측 실패 |
| --- | --- | --- |
| 더블탭 창 0 | `reverse_01_tap_window.log` | `leg1 D double tap must enter swing`; 기력 actual 500 / expected 320 |
| 물리 반동을 0으로 하고 lunge에만 반동 적용 | `reverse_02_visual_only_recoil.log` | `leg4 physical recoil actual=300.0000 expected=204.0000` |
| handled 중 제트팩 overlay 허용 | `reverse_03_jetpack_overlay.log` | `leg5 real controller altitude lock actual=582.8800 expected=580.0000` |
| 벽 반사 1회 제한 | `reverse_04_single_bounce.log` | `leg7 second unlimited reflection actual=-11.4900 expected=11.4900` |
| 보스 적중 뒤 검기 잔존 | `reverse_05_boss_survives.log` | `leg9 projectile consumed on boss` |
| swing 입력 버퍼 보존 | `reverse_06_buffer_retained.log` | `leg3 terminal command buffers empty`; core input actual 28 / expected -999999 |
| 볼 패스 게이트 연결 제거 | `reverse_07_motion_gate.log` | `leg7 one ball-pass tick per frame actual=96.0000 expected=30.0000` 및 leg8 실패 |
| 실제 참격 음정에 전역 RNG 사용 | `reverse_08_audio_rng.log` | `leg14 production slash audio preserves global RNG` 8회; 464 checks / 8 failures |

## 창 모드 캡처

아래 이미지는 실제 세린 공격·idle 시트, 실제 검기 draw, 실제 보스 상태 overlay, 실제 툴팁 renderer를 사용한다. 배경·보스 몸체·공 배치는 관측용 fixture다. 보스에 접근시키기 위해 보스 사각형을 검기 경로에 놓았다. 보스 이동 AI나 전체 전투 진입의 검증으로 해석하지 않는다.

| 파일 | 관측 |
| --- | --- |
| `01_slash_frame_2.png` | 참격 두 번째 프레임, x=300, 기력 500 |
| `02_spawn_burst.png` | 발사·버스트, x=300, 기력 320 |
| `03_recoil_025.png` | t=0.25s 반동, x=226.737 |
| `04_first_wall_reflection.png` | 첫 우측 벽 반사 후, 플레이어 x=204 |
| `05_ball_hit.png` | 공 타격, 기력 350, 검기 생존 |
| `06_boss_stun.png` | 보스 상태 표시, 검기 제거 |
| `07_tooltip_300px.png` | 300px 툴팁, 실제 무제한 줄바꿈 4줄 / 허용 6줄 |

## 파일별 변경

`godot/` 아래 경로는 다음과 같다.

| 파일 | 변경 |
| --- | --- |
| `scripts/characters/viper_skill_ricochet_slash_runtime.gd` | 신규 상태·물리 반동·검기 볼 패스·최소 표현·reset·snapshot |
| `scripts/characters/viper_skill_runtime.gd` | 신규 owner, 프리웜 텍스처 공유, facade·snapshot·actor merge 및 조기 반환 정리 |
| `scripts/characters/viper_skill_activation_runtime.gd` | command tracker 직후 발동, swing 중 월담야습 선점 방지 |
| `scripts/characters/viper_skill_visibility_query.gd` | 가시성 및 검기·잔여 효과 볼 패스 게이트 |
| `scripts/characters/viper_skill_reset_runtime.gd` | 라운드 reset 배선 |
| `scripts/characters/viper_skill_draw_runtime.gd` | effect draw 및 perf label |
| `scripts/characters/viper_skill_runtime_action_router.gd` | owner 변경 없는 기력 결과 반환 |
| `scripts/ball/ball_frame_motion_controller.gd` | 검기 볼 패스 호출 및 기력 결과 병합 |
| `scripts/characters/viper_skill_config.gd` | 비용·쿨·색·한국어 설명·영문 임시 문자열 |
| `scripts/characters/runtime_perk_catalog.gd` | 세린 전용 비급 등록 |
| `scripts/core/language_settings_data.gd` | 기존 월담야습과 대응하는 18개 번역 표면 |
| `scripts/resources/battle_skill_icon_paths.gd` | 승인 후 오브 경로 등록 |
| `scripts/hud/runtime_perk_icon_renderer.gd` | 오브·비급 경로 및 unlock 별칭 |
| `scripts/hud/smasher_skill_orb_tooltip_renderer.gd` | 조작 설명 행 |
| `scripts/hud/skill_orb_tooltip_effect_preview_renderer.gd` | A,A / D,D 시퀀스 및 꺾인 궤적 미리보기 |
| `scripts/audio/game_audio.gd` | 실제 참격 음정의 RNG 소유권 수정, 음원·범위 유지 |
| `tests/viper_ricochet_slash_smoke.gd` | 15개 레그, 생산 컨트롤러·상태·오디오·기력 반영 검증 |
| `tests/perk_fusion_character_skill_edge_smoke.gd` | 신규 초식 입력 출처 감사 및 항목 수 갱신 |
| `tools/ricochet_slash_windowed_qa.gd` | 7개 관측 프레임과 실제 툴팁 줄 수 검사 |
| `tools/run_ricochet_slash_windowed_qa.ps1` | AllowDuringPlay, BelowNormal guard, 고유 로그, finally 복원, 오류·exit·terminal 판정 |
| `tools/run_pre_push_checks.ps1` | 신규 스모크 등록 |

루트 `.github/workflows/godot-ci.yml`에도 같은 스모크를 등록했고, `docs/godot_module_ownership_ledger.md`에 책임 경계를 기록했다. 이 증거 폴더와 `docs/art_candidates/viper_ricochet_slash/`를 함께 인계한다.

## 착지 전 관제탑 확인

지시문 §0의 가정 5개는 모두 그대로 구현했으며 다른 선택으로 바꾸지 않았다: 첫 탭 250ms 만료/발동 후 200ms 무시, 대시·회복 차단, 넉백 12/18/0.92, 최대 2발, 한국어 가칭 및 다른 로케일 영문 임시 이름. 최종 이름·가정 승인은 관제탑 확인 대상이다.

오브·비급 후보 PNG는 `docs/art_candidates/viper_ricochet_slash/`의 동일 이름 파일이다. 후보는 RGBA 1254×1254 원본이며 256×256 런타임 납품 준비 및 테두리·마스크 승인 후 승격해야 한다. 현재는 경로만 등록했다. 새 검기/VFX 비트맵은 없다. Claude 후속은 검기 셰이더·잔광·반사 파티클·반동 먼지이며, `ricochet_slash_*` actor context와 `{pos, vel, life_ratio}` 배열을 소비하면 된다.

착지 전 남은 게이트는 전체 로드의 환경 복구, JSON의 RED 회귀 분류·해결, 전체 전투 실플레이 승인 및 아이콘 승인이다. 이 후보 커밋을 통합·푸시한 상태로 해석하지 않는다.
