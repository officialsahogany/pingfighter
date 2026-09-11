# FB24-C 승인 아트 승격·런타임 배선 보고

2026-09-11. 브랜치 `codex/fb24-c-sanjeok-art-20260911`, 격리 트리 `E:/codex_tmp/bosspong_fb24_c_sanjeok_art_20260911`.
후보 승인 기준 `b7195b6176487f85db23fb15930be241f3278a2e`에서 이어서 작업했다. 후보 생성 기준은 `ed6d56923ef14b10ce2b26196c000889fa803a12`다. 이 보고서를 포함하는 커밋은 `git log -1 --format=%H -- docs/art_candidates/feedback24_c_sanjeok_ember/WIRING_REPORT.md`로 식별한다. 본 트리 편집·통합·푸시 없음.

최종 집중 검사 **PASS=5 FAIL=0 TOTAL=5, exit 0**. 접촉 10개 GD 경고 스캔, headless load, 산적·보상 Vulkan QA는 각각 exit 0. 확장 검사 **PASS=5 FAIL=2 TOTAL=7, exit 1**은 아래 기준선 실패 2건을 포함한다. 전체 게이트가 모두 GREEN이라고 보고하지 않는다.

## 승인 정본과 메모리

아래 경로는 `godot/` 기준이다. 후보·원본·프롬프트는 기존 위치에 보존했다.

| 정본 경로 | 크기 | RGBA8 상한 bytes |
|---|---:|---:|
| assets/sprites/tower/noncombat/sanjeok_forest_night_background_imagegen_v1.png | 1254×1254 | 6,290,064 |
| assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_closed_sleeve_imagegen_v1.png | 440×708 | 1,246,080 |
| assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_shadow_imagegen_v1.png | 440×708 | 1,246,080 |
| assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_sleeve_raised_imagegen_v1.png | 440×708 | 1,246,080 |
| assets/sprites/perks/tower_ember_capacity_perk_icon_traditional_v1.png | 1254×1254 | 6,290,064 |

합계 **16,318,368 bytes ≈15.56 MiB**, 밉맵 없는 RGBA8 텍스처 페이로드의 보수적 계산값이다. 드라이버 오버헤드·다른 UI 자산·실측 GPU 할당은 포함하지 않는다. 초상화 3장의 합계는 약 3.57 MiB. 배경 1,572,516 pixels는 1.6MP 한도 이내다. 배경·아이콘은 승인 후보 바이트와 동일, 인물은 880×1416 원본을 LANCZOS 440×708로 축소했다. [해시·승격 영수증](promotion_receipt.json).

## 생산 경로

- 배경 카탈로그는 sanjeok을 bitmap으로 등록하고 원래 `procedural://tower/noncombat/sanjeok`을 fallback으로 유지한다. 기존 노드 진입 프리웜이 소유한다.
- 스크립트 이벤트 presentation의 `portrait_kind=sanjeok` 및 스키마 허용값을 등록했다. 신규 `tower_sanjeok_portrait_art.gd`가 3포즈를 단계별 프리웜하고 renderer boot phase 10에서 소비한다. draw는 캐시 조회와 contain 배치만 한다. 차가운/없는 텍스처와 generic_npc는 기존 절차 경로로 간다.
- 산적은 이미 액자 초상화를 그리므로 공용 대사창의 추가 절차 인물을 억제한다. shadow와 generic 기존 계약은 유지한다.
- `PERK_ICON_PATHS[tower_ember_capacity]` 등록은 기존 `_build_prewarm_asset_jobs()`의 texture/source 두 작업을 자동 생성한다. handoff의 두 번째 common_refresh 표는 실제로 `PERK_SHEET_PATHS`이므로 단일 PNG를 시트로 중복 등록하지 않았다. 실제 boot job과 `has_icon`, Node2D 실제 draw 호출의 `draw_icon=true`를 검증했다.
- 소유권 문서, 집중 CI 및 pre-push 목록에 신규 씰을 등록했다. 게임 규칙과 개명은 변경하지 않았다.

## 실행 증빙

| 검사 | 실제 결과 | 증빙 |
|---|---|---|
| 집중 5개 smoke | PASS=5 FAIL=0 TOTAL=5, exit 0 | [로그](wiring_evidence/fb24_c_final_smoke.txt) |
| 경로 오타 사본 RED | PASS=0 FAIL=1 TOTAL=1, exit 1, 의도한 등록 경로 오류 | [로그](wiring_evidence/fb24_c_final_red.txt) |
| 접촉 GD 10개 -Paths warning | done, no GDScript warnings, exit 0 | [로그](wiring_evidence/fb24_c_final_warning.txt) |
| headless load | graceful headless shutdown complete, exit 0 | [로그](wiring_evidence/fb24_c_final_load.txt) |
| 760×750 산적 Vulkan | production renderer/modal/descriptor, ok, exit 0 | [로그](wiring_evidence/fb24_c_sanjeok_final.txt) |
| 2020×1246 승리 보상 Vulkan | production offer/reward state/overlay, ok, exit 0 | [로그](wiring_evidence/ember_visual.txt) |
| 확장 7개 smoke | PASS=5 FAIL=2 TOTAL=7, exit 1 | [로그](wiring_evidence/extended_smoke.txt) |
| 기준선 해당 2개 smoke | PASS=0 FAIL=2 TOTAL=2, exit 1, 같은 6오류 | [로그](wiring_evidence/fb24_c_baseline_smoke.txt) |

양방향 씰 터미널:
`bitmap=1 poses=3 boot_prewarm=1 contain=1 icon_draw=1 generic_fallback=1 missing_bitmap_fallback=1 schema_reverse=1`.
RED는 실제 정본을 훼손하지 않고 등록 경로 사본에 `.typo`를 붙여 `registered portrait exists: ...png.typo` 오류를 검출했다. 환경값을 복구한 뒤 집중 5개를 재실행했다.
`portrait_kind` 제거 Vulkan 역방향은 액자 ROI의 **44,161 pixels** 차이를 검출하여 절차 초상화 복귀를 확인했다. shadow 35,155 pixels, reveal 62,495 pixels, 결제 currency FX 4,020 pixels 차이 / gold=0.

기준선 비교는 이 작업의 4개 생산 GD와 배경 계약 smoke 변경을 apply_patch로 잠시 역적용하고, 해당 파일의 git diff가 비었음을 확인한 뒤 같은 import cache에서 실행했다. 이후 정확한 정방향 패치를 복구했다. 배경 계약의 스냅샷 복원 함수 문자열 단언 2건, retention의 휴식 완료/ROUTE_AIM/플레이필드 경로 단언 4건이 기준선에서도 동일하게 실패한다. 범위 밖 복원·휴식 구현을 수정하거나 실패 단언을 제거하지 않았다.

초기 누락 import cache에 따른 로드 오류와 한 차례 잘못된 smoke 경로 인자는 최종 결과에 사용하지 않았다. source/.import 해시가 맞는 기존 산출물 2,669개를 격리 캐시에 시드한 뒤 검증했다. [캐시 영수증](wiring_cache_seed_receipt.json). 기존 chrome smoke의 raw Image.load 경고와 보상 프리웜의 기존 portrait thread 경고가 있어 무경고 전체 런타임/성능 결과로 해석하지 않는다. GDScript 경고 스캔은 무경고 통과했다.

## UI-009 캡처 검수

- [첫 대사 shadow 760×750](wiring_evidence/sanjeok_shadow.png)
- [협박 closed_sleeve 760×750](wiring_evidence/sanjeok_revealed.png)
- [결제 후 760×750](wiring_evidence/sanjeok_pay_currency.png)
- [승리 보상 카드 2020×1246](wiring_evidence/fb24_ember_capacity.png)
- [portrait_kind 제거 역방향](wiring_evidence/sanjeok_kind_removed_reverse.png)

실제 Vulkan PNG를 눈으로 검수했다. 액자 (42,118,220,354)에 동일 종횡비 contain, 얼굴·팔·가죽 줄무늬가 프레임 안에 있고 명판은 정강이를 가린다. 기존 대사창 정본 크롬을 프리웜한 캡처이며 중복 절차 인물은 없다. 화로·불꽃·더하기가 카드 안에서 구분된다. 카드 이름은 이 브랜치 실제 기준선인 **승자의 여유**다. **강자의 여유** 개명은 배치 A 소유이며 이 커밋에 섞지 않았다.

## import와 격리 경계

헤드리스 import 실행 없음. 기존 본 트리 에디터를 유지한 채 별도 일반 Vulkan 에디터의 작은 import-owner 프로젝트에서 정본 5개를 임포트했다. 에디터 산출물 materialization을 폴링하고 source hash 일치를 검증한 뒤 격리 트리에 5개 .import와 파생 캐시를 복사했다. [에디터 영수증](editor_import_receipt.json). 파생 .godot 캐시는 커밋하지 않는다. 검증은 명시적 -AllowDuringPlay 래퍼, BelowNormal 자식 우선순위 확인 및 고유 로그 경로를 사용했다. 우선순위 JSON과 [호출 스크립트](wiring_evidence/run_final_gates.ps1)를 동봉했다.

CI/pre-push 락스텝은 staged tree를 대상으로 확인하며 [로그](wiring_evidence/focused_inventory.txt)에 보존한다. LFS는 staged pointer OID·size, 작업 파일 SHA256·size, 로컬 LFS payload SHA256·size를 비교한다. [영수증](wiring_evidence/lfs_receipt.json). 최종 exact staging 목록은 [allowlist](wiring_evidence/staged_paths.txt)다. 외부 통합은 수행하지 않았으며 기준선 실패 2건은 통합 검토 시 함께 전달해야 한다.
