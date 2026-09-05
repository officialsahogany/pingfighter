# 수리 R9 — 벽력유성 반쪽 랜딩 및 기준 씰 회수

검증일: 2026-09-05. 브랜치:
`codex/repair-r9-overdrive-half-landing-20260905`.
기준 커밋: `7280644bdcea712cbf19c4efe4c8b5310526b18f`.
격리 트리: `D:/codex_tmp/bosspong_repair_r9_7280644`.
원시 로그·SHA 명세·캡처 보관: `D:/tmp/r9_evidence_20260905/`.

사용자가 지정한 현재 본 체크아웃 tip을 기준으로 삼았다. 본 체크아웃의
브랜치명은 `fix/plaza-lingpet-egg-full-roster-test`이고, 별도 `main` ref는
2025년의 오래된 커밋이었다. 본 트리 편집·통합·푸시는 하지 않았다.
17,838개 추적 파일을 완전히 체크아웃했다. LFS의 366개 포인터 경고는 별도로
기록했고, 최초 격리 트리의 추적 파일 diff는 없었다.

## A. 적용 출처와 빠진 의존성

- 입력 패치 `D:/tmp/r9_meteor_wip/tracked_wip_vs_70341ddfd.patch` SHA256:
  `1e0fa2cac09282fa20684db1e25ae4783cce8e93a3dce2892f9f0c998cd8231a`.
  state와 trail 두 파일을 적용했다. 최종 `git apply --reverse --check`도
  성공하여 원본 두 파일 패치의 역적용 가능성을 확인했다.
- 동봉 미추적 20개는 적용 직후 **20/20 SHA 일치**했다.
  `applied_untracked_sha256.json`이 각 경로와 해시를 보관한다.
  이후 cutin/voice 씰의 환경·종료 검증만 고쳤으므로 최종 원본 일치는 18/20이다.
- 정지컷 PNG SHA256:
  `f67134ee7d287ff3d890f06e0a9fefae037e5f9677eeb53a0710cb96d08e9a9e`.
  그림·그리드·설계·모션 수치를 수정하거나 새로 생성하지 않았다.
- 이 22개만으로는 일관된 실행 집합이 되지 않았다. 기준 HEAD의 runtime/trail/
  dark-swamp 씰에는 이전 S+RMB 계약이 남아 있었고, 공유 컷인 renderer/overlay에
  벽력유성 전용 API와 정지컷 manifest가 빠져 있었다. 현재 WIP에서 이 스킬의
  의존성만 좁게 회수했다. 다른 스킬 컷인 WIP·시트·아트는 제외했다.
- 공유 `skill_cutin_drive_renderer.gd`는 기존 함수 변경·삭제 **0개**, 벽력유성
  전용 7함수만 추가했다. overlay는 전용 2함수와 해당 PNG 프리웜 항목만 추가했다.
  `final_audit.json`에 함수별 대조 결과가 있다.
- 동봉 시각 QA 5개는 성격상 `godot/tools/` 소속이 적절하지만 지시대로
  **이동·편집 없이 `godot/tests/`에 유지**했다. 이번 실창 수락용 추가 러너만
  `godot/tools/repair_r9_overdrive_visual_qa.gd`에 두었다.

캐시 씨딩은 원본 파일 SHA와 `.import` SHA가 모두 같은 캐시만 복사했다.
2,370개 import sidecar를 대조했고, 최종 누락 출력 0개다.
`cache_seed_final.json`에 donor와 출력 SHA가 있다. 소스 정지컷의 새 캐시도
같은 기준으로 씨딩했다. 본 트리의 `.godot` 캐시에 쓰거나 `--import`를
실행하지 않았다. 캐시·실행 로그·캡처는 커밋 산출물이 아니다.

## A. 호출·컷인·시각 검증

생산 호출은 `BallFrameMotionController.apply_smasher_overdrive` →
`SmasherOverdriveState.apply_ball_motion(pos, vel, boost, context)`다.
실제 패들 충돌은 `BallMotionEventProcessor`, 화면 라우팅은 기존
`battle_playfield_effects_drawer.gd`가 담당한다.

| 검증 | 증거 및 결과 |
| --- | --- |
| 기준 HEAD 165회 호출 | `baseline_call_165_35900_20260905031705318.txt`: 동일 생산 경로를 165회 호출하여 인자 불일치 SCRIPT ERROR 165회. 엔진은 exit 0/ok를 찍었으나 표준 래퍼가 exit 1로 거부했다. |
| 복구 후 동일 호출 | `recovered_call_165_12272_20260905031943168.txt`: `production_invocations=165`, SCRIPT ERROR 0, PASS=1, wrapper_exit=0. |
| 3인자 복귀 역방향 | `reverse_A_B_contracts_42624_20260905034552257.txt`: runtime 씰과 동일 165회 생산 호출이 각각 RED. 실제 래퍼 FAIL을 요구했다. 임시 패치는 원복했다. |
| 컷인 원본 헤드리스 | `cutin_exact_four_red_headless_43980_20260905032858406.txt`: 의존성·manifest를 갖춘 뒤에도 정확히 원래 4단언이 RED. |
| 컷인 원본 Vulkan | `cutin_original_vulkan_final_43132_20260905032652831.txt`: 원래 4단언을 고치기 전에 모두 GREEN. |
| 컷인 수정 후 | 헤드리스 `rendered_frames=0 status=pending`, Vulkan `rendered_frames=1 status=complete`. 원래 완료·상태·숨김·sticky 4단언은 Vulkan 분기에 그대로 남아 있다. 타임아웃 단언도 유지했다. |
| voice 종료 | 실제 activation facade 호출 1회와 두 authored voice take/기존 thunderbolt 레이어를 검증한다. 4프레임만 기다리던 종료가 한 번 ObjectDB 누수를 냈다. 플레이어 stop/stream 해제 및 믹서 배출 대기 후 `voice_drain_green` 3회 연속 GREEN. 누수 단언은 유지했다. |

165→0 대조는 **제어된 165회 생산 호출 실험**이다. 관제탑의 과거 전투 녹화나
배치 F 전체 성능 실험을 재현했다고 주장하지 않는다. 별도 실창 QA에서는 실제
main 씬을 로딩한 뒤 raw RMB 입력, 실제 패들 접촉·공 업데이트 165틱, 실제
ball-out/득점 콜백으로 7:0 경기 종료까지 진행했다. 공 위치·속도와 입력을
제어한 표적 경기이며, 자유 플레이 전체 게임의 시각·성능 인증은 아니다.

Vulkan 캡처는 760×750 실제 framebuffer에서 저장한다. 부트가 적용한 저장된
전체화면 설정 이후 QA 창 크기만 맞추며, 영구 디스플레이 설정은 바꾸지 않는다.
무장·활강·역꺾임을 상태 단언과 함께 포착한다. 최종 캡처·실행 결과는 아래
최종 게이트 표에 기록한다.

CI/pre-push에 `smasher_overdrive_cutin_smoke.gd`와
`smasher_overdrive_voice_smoke.gd`를 같은 위치에 추가했다.
최종 focused 목록은 **407/407, 순서까지 일치**한다. 이는 focused 목록
동기화 증거이며 전체 nightly 수행 증거가 아니다.

## B. 원인·수리·정방향·역방향

| 항목 | 원인과 수리 | 정방향 / 역방향 |
| --- | --- | --- |
| 징 순서 | `PRIMARY_CUE_IDS`는 SFX 등록·투영 순서이며 재생 시퀀스가 아니다. 현행 `round_set → round_defeat → stage_clear_gong`이 옳다. Python `ui/hud_display.py`의 round-set 재생과 Godot의 승패/최종 징 분기를 대조했다. 생산 오디오는 수정하지 않고 씰을 두 이웃 관계로 강화했다. | audio owner GREEN. 생산 cue 목록에서 defeat/gong을 바꾸면 두 관계 단언 RED. |
| 로딩 프리웜 | 낡은 InkHaze 소스 문자열 외에도 기준 HEAD의 Cameo 경로는 실제 동기 로딩이었다. 기존 blocking fallback을 보존하면서 Cameo catalog의 shared threaded loader, host facade, renderer 단계·완료 latch를 회수했다. | foreign 슬롯을 실제 loader에 점유시켜 pending 3회 동안 완료 false/캐시 비어 있음, 해제 후 실제 texture 유지 및 완료 sticky를 검증. 동기 프리웜 복귀 시 행동 단언 RED. |
| 18-ray 소스 단언 | 루프는 `_process/_draw`의 매 프레임 hot path가 아니라 캐시 cold prewarm에서 픽셀마다 수행됐다. 부트 CPU 비용이 실재하여 nearest-ray 원본 WIP를 회수하고 기존 단언을 유지했다. | cold 219,419→75,554µs, warm 1,000 getter 153→158µs의 단일 측정. 두 생성 PNG가 바이트 단위 동일. 18-ray 원복 시 해당 단언 RED. 동시 실행 환경이므로 수치는 독점 성능 벤치마크가 아니다. |
| SE-C 생성 목록 | HEAD는 field eager 36개 외에 live-owner 진입 프리웜의 Node 생성 2개가 있다. 두 Node를 field로 옮기면 소유권이 깨진다. GRT-003/042에 따라 field 36 + prewarm 2 = 정확히 38로 구분하여 씰을 보강했다. 최신 event-combat 상속 단계도 반영했다. | 전체 수·각 생성 1회·live-owner guard·진입 함수·hot 함수 무생성 GREEN. CanvasLayer 생성을 별도 helper로 옮기면 경계 단언 RED. |
| Plaza codec | 동봉 test WIP 의도를 흡수했지만 실제 기준 HEAD의 store에도 typed codec/encode/decode 위임이 빠져 있었다. 이미 문서화된 소유권대로 store WIP의 위임을 회수했다. 저장 경로·BOM·백업 처리는 store에 남는다. | 실제 store 저장/읽기에 RecordingCodec을 주입하여 encode/decode 각 1회, wallet 811, 형제 필드·Dictionary identity를 검증. retained codec을 새 인스턴스로 우회하면 정적/실행 spy 단언 4개 RED. Plaza store 형제 씰도 GREEN. |

B 역방향 원시 로그: `reverse_A_B_contracts_42624_20260905034552257.txt`,
`reverse_flare_baseline_loading_5208_20260905034659228.txt`.
후자는 기준 renderer 복귀 시의 실제 동기 로딩/완료 latch 실패와 18-ray 실패를
분리된 메시지로 보관한다. 역방향 그룹은 PASS=0 FAIL=7, wrapper_exit=1이었다.
실패한 fixture 작성 중의 parse 오류는 의미 있는 RED 증거로 세지 않았다.

공유 impact PNG 전후 SHA256:
`f5eb17f04150e24ef74d0a79bc6e4280bd511a273aca5160a33a3f823e75db0d`.

## 표준 게이트에서 발견한 인접 기준 문제

- `battle_loading_screen_renderer_smoke`의 추가 2단언 실패는 원래 HEAD renderer로
  되돌려도 재현됐다. 씰 fixture가 `_get_cached_module`을 제공하지 않아 audio
  substep을 읽지 못했고, 상세 perf label의 `.sub_00_battle_resources_script_wait`
  접미사도 빠졌다. 생산 boot 계약을 바꾸지 않고 fixture/정확한 라벨을 갱신했다.
- 실창 전투는 정상 진행했으나 종료 시 Vulkan 오류 8개가 남았다. verbose 로그의
  남은 resource는 `mythic_item_venom_mist_fx_host.gd`와 smoke texture였다.
  부트에서 만들어진 미사용 Venom Mist host는 canvas에 붙지 않아 씬 해제가
  방문하지 못했다. retained renderer의 PREDELETE에서 parent가 없고 attach 예약도
  없는 호스트만 해제하도록 수리했다. 아트·VFX 상태/LOD·활성화 로직은 그대로다.
  실제 boot→registry.clear_all 경로가 수리 전 `retired=false` RED,
  수리 후 `retired=true` GREEN이다. 기존 활성화/재진입/gauntlet 씰도 통과했다.
  테스트가 자체 실행 후 출력하는 일반 ObjectDB 경고와, 실창 RID/리소스 누수
  오류를 구분하여 기록한다. 기본 실창 래퍼는 표준 serious-error 규칙을 적용하고
  leak 진단 수를 별도로 출력한다. `-RequireZeroObjectLeaks`는 누수 경고도
  실패시키는 별도 엄격 게이트다. 컷인은 이 엄격 게이트까지 GREEN이지만,
  전투 종료의 일반 ObjectDB 경고 1건은 원인 미귀속 잔여다. 이를 삭제하거나
  무누수 통과로 간주하지 않았다.

## 최종 게이트

| 게이트 | 결과 / 원시 로그 |
| --- | --- |
| A 5종 + B 4종 + 인접 5종 | **PASS=14 FAIL=0**, `final_focused_14_24912_20260905040204638.txt`, wrapper_exit=0. |
| 정·역 독립 보강 | `independent_reverse_guards_39036_20260905040052569.txt`: 컷인 frame guard 5단언, flare 1단언, 미사용 Venom host 1단언, 로딩 sibling 2단언 RED. PASS=0 FAIL=4, wrapper_exit=1. 모든 임시 변경 원복 후 최종 14종 GREEN. |
| Headless load | **GREEN**, `final_headless_load_26784_20260905040204635.txt`, graceful shutdown marker + wrapper_exit=0. |
| 접촉 경고 | **29/29 GREEN**, `final_touched_warning_scan` 로그. 마지막 캡처 러너 보완도 `final_capture_warning_scan` 1/1 GREEN. |
| 전체 경고 | **기준 RED**, `final_full_warning_scan` 로그. 3,938개 대상 중 포탄 리브랜딩 씰 2개의 누락 상수 참조로 실패했다. 두 씰과 생산 owner 3개 모두 HEAD blob과 동일(`full_scan_baseline_blobs.json`). 전체 스캔 통과나 전 파일 검사 완료로 주장하지 않는다. |
| 컷인 Vulkan | **엄격 GREEN**, `final_cutin_vulkan_gate.txt`: engine_exit=0, serious_errors=0, leak_diagnostics=0, 실제 draw 1회 뒤 complete. |
| 실창 표적 경기 | **생산 경로 GREEN**, `final_production_serve_vulkan_gate.txt`: 실제 서브 시작 → RMB 무장(gauge 500) → 15틱 패들 발사(gauge 280) → 32틱 역꺾임/impact → 165틱 및 7:0 경기 종료. engine_exit=0, SCRIPT ERROR=0, serious_errors=0. 일반 ObjectDB leak_diagnostics=1은 별도 잔여로 유지한다. |
| Harness / diff | `final_harness_check.txt`: `agent harness verification: ok`. `git diff --check` 통과. |

표준 씰들은 `run_smoke_tests.ps1`, `run_headless_load_check.ps1`,
`run_warning_scan.ps1`의 실제 실행·종료로 판정했다. 동시 QA 래퍼는
`-AllowDuringPlay`, BelowNormal 확인, PID/시각별 고유 로그, finally 우선순위
복구를 적용했다. 본 트리 게임/에디터를 종료하지 않았다.

캡처 3장(실제 Vulkan 760×750, 이미지 직접 확인):

- [무장](D:/tmp/r9_evidence_20260905/01_armed.png)
- [발사·기만활강·정지컷](D:/tmp/r9_evidence_20260905/02_glide_and_cutin.png)
- [늦은 역꺾임·공중 파쇄·정지컷](D:/tmp/r9_evidence_20260905/03_reversal_shatter.png)

캡처의 SHA는 `capture_manifest.json`에 보관한다. 전체 nightly, 자유 플레이,
독점 성능 측정, 전체 프로젝트 무누수 수락은 이번 결과에 포함하지 않는다.

재실행:

```powershell
cd D:/codex_tmp/bosspong_repair_r9_7280644/godot
./tools/run_repair_r9_overdrive_vulkan_qa.ps1 -RequireZeroObjectLeaks
./tools/run_repair_r9_overdrive_vulkan_qa.ps1 -Capture
# 전투 종료의 잔여 ObjectDB 경고까지 엄격히 판정하려면:
./tools/run_repair_r9_overdrive_vulkan_qa.ps1 -Capture -RequireZeroObjectLeaks
```

## 변경 경로

총 47개 경로. 아래 목록만 stage/commit하며 본 트리 통합은 하지 않는다.

제출 직전 본 트리 tip은 외부 작업으로 `6a18664d18cd491d1ce8c678f43f1448c0d2bb5b`까지
전진했다. R9는 시작 시 지정한 `7280644bd` 기준을 유지했으며 임의로 rebase/통합하지
않았다. 따라서 이후 landing은 새 본 트리와의 별도 통합 검증이 필요하다.

- `.github/workflows/godot-ci.yml`
- `docs/godot_module_ownership_ledger.md`
- `docs/godot_port_architecture.md`
- `docs/repair_r9_validation_report.md`
- `godot/assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.manifest.json`
- `godot/assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png`
- `godot/assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png.import`
- `godot/scripts/ball/smasher_overdrive_ball_trail_renderer.gd`
- `godot/scripts/characters/smasher_overdrive_meteor_fx_host.gd`
- `godot/scripts/characters/smasher_overdrive_meteor_fx_host.gd.uid`
- `godot/scripts/characters/smasher_overdrive_meteor_presentation.gd`
- `godot/scripts/characters/smasher_overdrive_meteor_presentation.gd.uid`
- `godot/scripts/characters/smasher_overdrive_state.gd`
- `godot/scripts/core/battle_loading_screen_renderer.gd`
- `godot/scripts/core/loading_cameo_catalog.gd`
- `godot/scripts/core/loading_cameo_host.gd`
- `godot/scripts/effects/impact_flare_texture_cache.gd`
- `godot/scripts/hud/skill_cutin_drive_renderer.gd`
- `godot/scripts/hud/skill_cutin_overlay_host.gd`
- `godot/scripts/items/mythic_item_field_effect_renderer.gd`
- `godot/scripts/plaza/plaza_save_store.gd`
- `godot/tests/battle_boot_resource_prewarm_smoke.gd`
- `godot/tests/battle_loading_screen_renderer_smoke.gd`
- `godot/tests/game_audio_smasher_skill_audio_owner_smoke.gd`
- `godot/tests/odins_eye_dark_swamp_runtime_smoke.gd`
- `godot/tests/plaza_save_config_codec_smoke.gd`
- `godot/tests/smasher_byeokryeok_strike_visual_qa.gd`
- `godot/tests/smasher_byeokryeok_strike_visual_qa.gd.uid`
- `godot/tests/smasher_byeokryeok_yuseong_cutin_visual_qa.gd`
- `godot/tests/smasher_byeokryeok_yuseong_cutin_visual_qa.gd.uid`
- `godot/tests/smasher_overdrive_ball_trail_renderer_smoke.gd`
- `godot/tests/smasher_overdrive_battle_live_cutin_qa.gd`
- `godot/tests/smasher_overdrive_battle_live_cutin_qa.gd.uid`
- `godot/tests/smasher_overdrive_battle_live_meteor_qa.gd`
- `godot/tests/smasher_overdrive_battle_live_meteor_qa.gd.uid`
- `godot/tests/smasher_overdrive_cutin_smoke.gd`
- `godot/tests/smasher_overdrive_cutin_smoke.gd.uid`
- `godot/tests/smasher_overdrive_meteor_visual_qa.gd`
- `godot/tests/smasher_overdrive_meteor_visual_qa.gd.uid`
- `godot/tests/smasher_overdrive_runtime_smoke.gd`
- `godot/tests/smasher_overdrive_voice_smoke.gd`
- `godot/tests/smasher_overdrive_voice_smoke.gd.uid`
- `godot/tests/tower_ascent_flow_owner_refactor_smoke.gd`
- `godot/tests/venom_mist_boot_prewarm_smoke.gd`
- `godot/tools/repair_r9_overdrive_visual_qa.gd`
- `godot/tools/run_pre_push_checks.ps1`
- `godot/tools/run_repair_r9_overdrive_vulkan_qa.ps1`
