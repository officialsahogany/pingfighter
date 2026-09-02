# 회귀기준선 0903 배치 R2 — HEAD 격리 기준선 측정 보고서

- 측정일: 2026-09-03 KST
- 측정 시작 시 잠근 HEAD: `a040e5a0528c557735d5fbb46d37e6cfb5ea2c2a`
- 격리 워크트리: `D:\codex_tmp\bosspong_baseline_r2_a040e5a`
- 보고용 브랜치: `codex/baseline-r2-head-measurement-20260903`
- 결론: 전수 1,623개를 모두 열거해 `PASS 1,251 / RED 372`를 얻었다. RED 372는 일반 실패 368개와 외부 300초 컷오프 4개다.
- 금지사항 준수: 수리, 본 트리 파일 편집, 통합, 커밋, 푸시, 사용자 Godot 프로세스 종료를 하지 않았다.

## 기준점 잠금과 동시 착지

측정 시작 시 본 트리의 최신 HEAD가 `a040e5a0528...`임을 확인한 뒤 이 커밋으로 detached worktree를 만들고 보고용 브랜치를 생성했다. 전수 실행 도중 본 트리 HEAD는 외부 작업에 의해 `c6599c72bc37...`까지 이동했다. 여기에는 R1 착지 `c6599c72b`가 포함된다. 이미 시작한 격리 모집단을 바꾸지 않았으며, 본 보고서는 **시작 시 잠근 a040e5a HEAD**의 결과다. 핸드오프가 정한 R1 착지 후 워닝 스캔 재측정은 관제탑 범위로 남긴다.

## 격리 준비

### LFS/PNG 스머지

`scoreboard_overlay_victory_renderer.gd:8,11`의 두 preload 대상과 대표 자산 3개를 확인했다. 모두 PNG 시그니처 `89 50 4E 47`이었고, `godot/assets/**/*.png` 전체에서 `version https://git-lfs` 포인터 텍스트는 0건이었다. checkout 때 Git LFS가 366개 파일에 대해 “should have been pointers, but weren't” 경고를 냈지만, 아래 실제 바이트와 `git lfs status` 공백 결과로 측정 입력은 유효하다고 판정했다.

| 자산 | 길이(byte) | SHA-256 |
|---|---:|---|
| `scoreboard_victory_ceremonial_bak_imagegen_v1.png` | 913,674 | `727F1C5AA9C864A4DBD165B2365318C0556A02C2E9820D890C7CEEB47F390D20` |
| `scoreboard_victory_ceremonial_bak_right_imagegen_v1.png` | 915,514 | `B58A64A0542F0464154554B6FF296AE3E9FC7C25105DB82D5304D3875C6D676D` |
| `assets/sprites/ball.png` | 1,491,037 | `9622F093488A657484290AF1B0FD06067FF5AA6E33F13DC89BC03DEBE9293EAC` |
| `assets/sprites/stage1/stage1_center_background_python_v1.png` | 136,530 | `6EBD9A74CED8C56632D52264AC40DDFE23F0905416715E99DB25322312D96E4C` |
| `assets/ui/plaza/environment/hwangyeok_r2/plaza_hwangyeok_map_ground_v1.png` | 3,040,301 | `5275AE1FF0015444C1CF8EFE0FC8C936E89E09A4973093006C3BCDEE4C9494B3` |

### `.godot` 준비

본 트리 에디터가 실행 중이어서 import 충돌을 만들지 않았다. 기존 Codex 격리 트리 `D:\codex_tmp\bosspong_stutter_l_live_gate_24d5633ff\godot\.godot`을 읽어 `codex_logs`를 제외하고 복사했다.

- 원본 캐시: 2,543개 파일, 10,887,493,183 byte
- 복사 결과: 2,533개 파일, 약 10.139 GiB
- 방식: `robocopy /E /COPY:DAT /DCOPY:T /R:1 /W:1 /MT:16`, `codex_logs` 제외
- 소요: 146.082초, robocopy 종료 코드 1(성공)
- 호환 근거: `24d5633ff..a040e5a`의 `godot/` 변경은 0건이고 해당 범위의 변경은 R0–R4 문서 5개뿐이다.

본 트리 `.godot`에는 쓰지 않았다.

## 단계별 결과

| 단계 | 결과 | 시간/개수 | 근거 |
|---|---|---:|---|
| interactive-play guard regression | PASS | 0초 | `interactive-play validation guard verification: ok` |
| headless load check | PASS | 39초 | `Godot headless load check passed.` |
| stage7 asset tool regression | PASS | 3초, 13 cases | `test_prepare_stage7_akamu_promotion: ok (13 cases)` |
| 전체 warning scan | FAIL | pre-push 전체 378초 | 3,835개 중 chunk `1800..2250`에서 중단 |
| focused 350 별도 실행 | FAIL | 1,264.617초 | PASS 296 / FAIL 54 / TOTAL 350, exit 1 |
| stock 전체 스모크 | COMPLETE/FAIL | 4,315.678초 | PASS 1,251 / FAIL 372 / TOTAL 1,623, exit 1 |

`run_pre_push_checks.ps1 -Mode full`은 정확히 1회 실행했다. warning scan의 첫 오류는 다음 파스 오류였고, 이 때문에 내장 focused 단계는 시작되지 않았다.

```text
SCRIPT ERROR: Parse Error: Cannot find member "POKHWATAN_PROJECTILE_PATH"
in base "res://scripts/items/active_item_throw_grenade_renderer.gd".
at: res://tests/active_item_pokhwatan_rebrand_smoke.gd:51
```

따라서 pre-push에서 추출한 정확한 350개 경로를 `run_smoke_tests.ps1 -Tests <350 paths>`로 별도 실행했다. focused 350의 개별 PASS/FAIL은 전수 실행 안의 동일 350개 결과와 **350/350 일치**했고 불일치는 0건이다. 야간 실패와 focused 350의 교집합도 핸드오프 수치와 같은 32건이다. 그 32건은 공통 RED 26건과 더티 전용 RED 6건으로 나뉘며, focused HEAD 실패 54건 중 야간에서 가린 HEAD-RED는 28건이다.

## 전수 1,623 결과와 컷오프 주석

전체 실행은 `-Tests` 없이 stock `run_smoke_tests.ps1`로 시작했고 1,623개를 모두 열거했다. stock 러너에는 항목별 timeout이 없으므로 R4 핸드오프의 예정 기본값 `PerTestTimeoutSec=300`을 측정 외부 컷오프로 적용했다. 300초가 넘은 측정용 격리 Godot 자식만 종료했고 본 트리/야간/사용자 프로세스는 건드리지 않았다. 이 네 항목은 러너가 exit `-1`로 기록한 실패이며 자연 종료 결과가 아니다.

| 테스트 | 관측 시간 | 첫 관측 오류/상태 |
|---|---:|---|
| `gravity_accel_cast_no_loop_bleed_smoke.gd` | 326.541초 | `lingpet_gravity_accel_cast_sfx` invalid access, test line 38; 외부 컷오프 |
| `match_score_event_controller_smoke.gd` | 331.830초 | array index 0 out of bounds, test line 312; 외부 컷오프 |
| `mythic_item_resource_bonus_runtime_smoke.gd` | 330.817초 | `apply_gold_digger_gauge_bonus` nonexistent, test line 86; 외부 컷오프 |
| `plaza_r3a0_oblique_road_skeleton_smoke.gd` | 328.836초 | ok 종결 없이 외부 컷오프 |

exit `-1073741205`는 focused/전수 로그 모두 0건이다. 정상 장기 항목인 `stage1_han_miryang_prologue_smoke.gd`는 약 149초에 자연 PASS했다.

## 야간 0903 스냅샷

원본은 `%LOCALAPPDATA%\LingpiaNightlySmoke\nightly_smoke_20260903_030001.log`이며 UTF-16LE다.

- 핸드오프 04:13 상태: 시작 1,440/1,800, FAILED 212
- 04:14:30 최종 쓰기 후 현재 스냅샷: 시작 1,440, FAILED 212
- 마지막 시작 테스트: `res://tests/stage2_monkey_banana_event_smoke.gd`
- 스냅샷 SHA-256: `F1D06D006686FDDDE2E43F1B20F00E0F8A2D3E3C6D8D0CC4EE42B5D44A371D3E`
- 해당 테스트의 야간 Godot PID 29044/16564가 여전히 살아 있어 야간은 **INCOMPLETE**다. 종료하지 않았다.

따라서 완료 후 야간 집합은 존재하지 않는다. 04:13 인계 집합과 04:14 최종 쓰기 스냅샷은 모두 212건이며, 본 보고서의 교차 계산은 보존한 04:14 스냅샷을 사용했다. 같은 `stage2_monkey_banana_event_smoke.gd`는 격리 HEAD 전수에서는 정지하지 않고 다음 테스트로 진행했다.

## 세 집합

기호를 `H = 격리 HEAD 실패 372건`, `N = 야간 실패 212건`으로 둔다. 핸드오프의 수용식이 서로 겹치지 않도록 아래에서 “공통 HEAD-RED”는 `H ∩ N`, “더티가 가린 HEAD-RED”는 `H \ N`으로 정의한다. 넓은 의미의 전체 HEAD-RED는 `H = 167 + 205 = 372`다.

| 배타 집합 | 정의 | 건수 | 예시 |
|---|---|---:|---|
| 공통 HEAD-RED | `H ∩ N` | 167 | `active_item_chukjibu_rebrand_smoke.gd` |
| 더티 전용 RED | `N \ H` | 45 | `active_item_boss_skill_cooldown_pause_smoke.gd` |
| 더티가 가린 HEAD-RED | `H \ N` | 205 | `stage3_map_port_smoke.gd` |
| 합집합 | `H ∪ N` | 417 | — |

계수 검증:

```text
167 + 45 + 205 = 417 = |N ∪ H|
```

`stage3_map_port_smoke.gd`는 예상대로 야간에서 아직 실행되지 않았지만 HEAD에서는 `KUROMI_SPIT_SOUND_LEAD_FRAMES` 멤버 부재 파스 오류(`:461`)로 실패해 “더티가 가린 HEAD-RED”에 들어갔다. 전체 구성원은 `r2_three_sets.csv`에 기록했다.

## HEAD-RED 첫 오류 버킷

분류 우선순위는 외부 timeout/크래시, 파스/컴파일, 자산 open/load/sidecar 부재, 실제 player-facing 이름·번역·설명 값 드리프트, 나머지 동작 회귀 순이다. 단순히 tooltip/label 경로를 탔다는 이유만으로 문구 버킷에 넣지 않고, 첫 오류가 텍스트 계약 값을 직접 지적하는 20건만 씰·문구 드리프트로 분류했다.

| 버킷 | 건수 | 대표 첫 오류 위치 | 대표 내용 |
|---|---:|---|---|
| 파스/컴파일 | 20 | `active_item_pokhwatan_rebrand_smoke.gd:51` | `POKHWATAN_PROJECTILE_PATH` 멤버 부재 |
| 자산 부재 | 6 | `active_item_chukjibu_rebrand_smoke.gd:63` | `chukjibu_ground_seal_imagegen_v1.png` 미추적 참조 공백 |
| 씰 문구 드리프트 | 20 | `active_item_catalog_korean_names_smoke.gd:61` | `gauge_charge` 한국어 표시 문구 불일치 |
| 동작 회귀 | 322 | `active_item_effect_controller.gd:327` | `reset_gangsin_cancel_down_hold` 런타임 메서드 부재 |
| 타임아웃/크래시 | 4 | `gravity_accel_cast_no_loop_bleed_smoke.gd:38` | 외부 300초 컷오프; native crash 0 |
| 합계 | 372 | — | — |

자산 부재 6건의 세부 분류는 첫 오류 기준으로 다음과 같다.

- HEAD에 파일 자체가 없는 미추적 참조 공백 5건: chukjibu, dokkaebi bundle, geumgang barrier, gwiju mine, tobyeokpae PNG.
- PNG는 HEAD에 추적되지만 committed `.import` sidecar가 없는 경우 1건: `project_resource_loader_import_preference_smoke.gd`의 첫 누락 `rare_ascension/core_stabilize_icon_sheet_candidate_v1.png.import`.
- LFS 포인터/스머지 실패 0건, HEAD에서 삭제된 추적 생산 자산 첫 오류 0건.

## 증거 파일

기준 디렉터리: `D:\codex_tmp\bosspong_baseline_r2_a040e5a\godot\.godot\codex_logs`

| 파일 | 용도 | SHA-256 |
|---|---|---|
| `r2_pre_push_full_20260903_050149_759_pid34296.log` | pre-push 1회 원본 | `8C6DAB024ED7BAA96C0358A01969A6EB1FBC62F9699371CE743A0D9C72740911` |
| `r2_focused350_20260903_050943_324_pid32180.log` | focused 350 원본 | `807CC79B471A2CFC798237A870FDE8431A8C833756D183403FE11DAC069DE449` |
| `r2_focused350_results.csv` | focused 테스트별 상태/시간/첫 오류 | `EFFBB1E98C4EE7476BD0C0A38275DE69C3A49EA69027E044EC966CB3D03F4A8F` |
| `r2_full1623_20260903_053105_462_pid35944.log` | 전수 원본 | `7F452E127E4E5F594EA486798A6569401F666A550FBDC4CAEAD5B3943E47CADD` |
| `r2_full1623_results.csv` | 1,623개별 상태/시간/첫 오류/버킷 | `F837CFB981627357EB25FAF8800DDBECBA579AFCA49DB881B5B975571631A6A0` |
| `r2_nightly_0903_snapshot_20260903_0644.log` | 야간 UTF-16LE 스냅샷 | `F1D06D006686FDDDE2E43F1B20F00E0F8A2D3E3C6D8D0CC4EE42B5D44A371D3E` |
| `r2_three_sets.csv` | 세 집합 전체 구성원 | `46194E5BE0A11FA155D7578500B31E1D281041E1E41B725878B7CFC456E28D7D` |
| `r2_focused_vs_full_mismatch.csv` | focused/전수 불일치 | 빈 CSV(BOM만), 0건 |

CSV 열은 테스트 경로, 상태, 소요 초, 첫 오류, 첫 오류 위치를 포함한다. `r2_full1623_results.csv`에는 HEAD 실패 버킷도 포함하고, `r2_three_sets.csv`에는 각 경로의 배타 집합명이 들어 있다.

## 최종 판정

- R2 격리 기준선: **RED** (`372/1,623`).
- 1,623 전수 열거: **COMPLETE**, 단 4건은 외부 300초 컷오프라는 측정 주석이 붙는다.
- focused 350: **RED 54**, 전수 결과와 불일치 0.
- 야간 0903: **INCOMPLETE**, 1,440번째 테스트에서 정지.
- 세 집합 계수: **PASS**, `417 = 417`.
- 코드 변경: 0. 추적 변경은 이 보고서 파일 1개뿐이다.

## 착지 주석 (관제탑 2026-09-03)

- 위 증거 파일 중 CSV 3종(`r2_full1623_results.csv`, `r2_three_sets.csv`, `r2_focused350_results.csv`)은
  `docs/regression_baseline_0903_evidence/` 에 함께 커밋했다. 원본 로그 4종(pre-push·focused·전수·야간 스냅샷)은
  `C:\Users\woduq\bosspong_backups\r2_evidence_0903\` 에 보존했고 저장소에는 넣지 않았다.
- 소요 시간 분포(전수 1,623): p95 5.6초, p99 14.9초, 300초 초과는 외부 컷오프 4건뿐, 그다음이 149초. R4 의 테스트별
  300초 상한은 정상 테스트를 자르지 않는다.
- 이 보고서의 모집단은 `a040e5a05` 이며, R1(`c6599c72b`)·R3(`2db072451`)·R4(`3c6f6b75d`) 착지 이후 HEAD 는 다르다.

## 세 집합 정의 정정 (관제탑 2026-09-03)

위 "더티가 가린 HEAD-RED 205"는 **두 가지가 섞여 있다.** 야간 0903 은 1,800 중 1,440 만 시작한
INCOMPLETE 이므로, `H \ N` 은 "더티에서 통과" 와 "야간이 도달하지 못함" 을 구분하지 못한다.
야간 로그의 `==> res://tests/...` 시작 집합으로 다시 가르면 이렇다.

| 재분류 | 건수 | 의미 |
|---|---:|---|
| `H ∩ N` 공통 HEAD-RED | 167 | 클린 HEAD·더티 양쪽 실패. 진성 결함·구식 테스트·미완 WIP |
| `N \ H` 더티 전용 RED | 45 | HEAD 통과, 더티에서만 실패. 미착지 WIP 자체의 결함 |
| `H \ N` 중 **야간이 실행했고 통과** | 133 | 더티는 통과, HEAD 는 실패 = **반쪽-랜딩 슬라이스**(GRT-031) 직접 증거 |
| `H \ N` 중 **야간 미도달** | 72 | 더티 상태 미상. 어느 쪽으로도 단정 불가 |
| 합 | 417 | `\|H ∪ N\|` 과 일치(계수 자체는 보고서와 동일) |

또한 HEAD 모집단 1,623 중 **299 개**는 야간이 아예 도달하지 못했다. 즉 교차 판정의 커버리지는
1,324/1,623 이다. 계수식 `167 + 45 + 205 = 417` 은 산술로는 맞지만, 205 를 통째로
"더티가 가렸다" 고 읽으면 72 건을 과대 주장하게 된다.

WIP 더티 여부를 함께 교차한 결과는 다음과 같다(직접 preload 기준).

| 야간 상태 | 건수 | 테스트 파일 더티 | 더티 직접 의존 보유 | 둘 다 클린 |
|---|---:|---:|---:|---:|
| N-FAIL (공통) | 167 | 34 | 72 | 85 |
| N-PASS (반쪽 랜딩) | 133 | 68 | 82 | 28 |
| N-UNRUN (미상) | 72 | 25 | 31 | 26 |

`N-FAIL` 이면서 테스트·의존이 모두 클린한 **85 건이 가장 순수한 진성 HEAD 결함**이며, 수리 우선순위의
1순위다. `N-PASS` 133 건은 대응 WIP 레인을 착지시키는 것만으로 해소될 후보다.