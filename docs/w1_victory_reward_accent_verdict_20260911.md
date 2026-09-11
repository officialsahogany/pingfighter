# W1 승리 보상 성급 무공 수치 줄 판정

**판정: 실제 `_build_mugong_choices()` 후보의 수치 줄은 그려진다. B5 캡처에서 빠진 원인은 캡처용 후보의 `description` 누락이다. 생산 렌더러 수리는 필요하지 않다.**

- 격리 브랜치: `codex/w1-reward-accent-20260911`
- 작업 폴더: `D:/codex_tmp/bosspong_w1_reward_accent_20260911`
- 고정 기준 HEAD: `04dc27f4149ac95945853d4f3c9e1ba37393cfd7`
- 변경은 미커밋 후보로 보존한다. 본 트리 편집·스테이징·통합·푸시를 하지 않았다.
- 본 트리는 작업 중 다른 세션에 의해 `6625b3ada45dbb4c1fa2490a4f38df67f0f88d2d`로 이동했다. 이 후보의 기준을 바꾸지 않았다.

## 게이트 결과

| 게이트 | 실제 결과 |
| --- | --- |
| 보강된 설명 씰 | `Smoke summary: PASS=1 FAIL=0 TOTAL=1`, `All Godot smoke tests passed.`, engine/래퍼 exit 0 |
| 생산 후보 구조 프로브 | 스매셔·전체 해금·미보유 조건의 성장형 후보 44개에서 수치 설명 보존. 철산공 `accent_lines=["몸집 크기 6% 증가"]` |
| 수리 전 캡처 픽스처 RED | 생산 후보 프로브는 통과하고, 철산공·유운보의 `W1_CAPTURE_EMPTY_ACCENT_REJECTED` 및 누락된 제공 레벨 단언만 실패. engine/래퍼 exit 1 |
| 의도적 RED | 생산 철산공 사본에서 `description` 제거 → `accent_lines=[]` → `W1_EMPTY_ACCENT_REJECTED`. child exit 1, 반증 래퍼 exit 0 |
| 접촉 `.gd` 경고 스캔 | 3개 스크립트, 경고 0, 래퍼 exit 0 |
| 실제 Vulkan | Mobile/Vulkan, 2020×1246, 캡처 2장, engine/래퍼 exit 0. 수치 줄 포함 영역의 변경 픽셀 12,675 |
| 범위 diff 검사 | `git diff --check` exit 0. 생산 빌더·렌더러 diff 0, index 비어 있음 |
| 추가 headless load | **환경 RED**: 미실물화 한미량 Live2D 원본/캐시로 engine exit 0에도 오류 검출, 래퍼 exit 1. 다음 시도는 외부 레인에 의해 launch 전 차단(exit 1). 레인 해제 후 보충을 재개했으나 선언한 4GiB 한도에서 중단돼 최종 headless GREEN은 미확인 |

검증 래퍼는 `-AllowDuringPlay`, 확인된 BelowNormal 우선순위, PID/시각별 로그, `finally` 우선순위 복구를 사용한다. 사용자 에디터를 종료하거나 레인 플래그를 변경하지 않았다.

## 원인 함수와 데이터 경로

1. [`runtime_perk_catalog.gd`](../godot/scripts/characters/runtime_perk_catalog.gd)의 `common_bulk_up`에는 `descriptions[1]="몸집 크기 6% 증가"`와 별도의 `detail`이 있다. 한국어 `get_perk_data()` 원본은 단수 `description`을 아직 갖지 않는다.
2. 생산 [`tower_reward_pick_offer_builder._build_mugong_choices`](../godot/scripts/tower_ascent/tower_reward_pick_offer_builder.gd)는 `current_level=0`, `next_level=1`을 설정하고 `descriptions[1]`을 단수 `description`에 넣는다. 정수/문자열 레벨 키를 모두 처리한다.
3. [`runtime_perk_overlay_renderer._ensure_card_desc_cache`](../godot/scripts/hud/runtime_perk_overlay_renderer.gd)는 성장형이고 detail이 별도 문장이면 `description`을 accent, `detail`을 body로 캐시한다. `_draw_card_description_block`은 accent를 먼저 그린 뒤 body를 그린다.
4. B5의 `feedback24_b_visual_qa.gd`는 `RewardFactory._build_general_choices()`를 호출한다. 기존 [`tower_reward_pick_visual_qa._finalize_choice`](../godot/tools/tower_reward_pick_visual_qa.gd)는 원본 카탈로그 사본에 보상 종류·가격만 붙였다. 제공 레벨과 단수 `description`이 누락돼 `_ensure_card_desc_cache`에 빈 accent 입력이 전달됐다.

같은 렌더러에 두 입력을 넣은 관측:

| 입력 | description | accent_lines | body |
| --- | --- | --- | --- |
| 생산 철산공 후보 | 몸집 크기 6% 증가 | 1줄, 원문 전체 | 유지 |
| 수리 전 raw 카탈로그 픽스처 | 빈 문자열 | 빈 배열 | 유지 |
| 수리 후 캡처 후보 | 몸집 크기 6% 증가 | 1줄, 원문 전체 | 유지 |

B5 후보 `5a22f67940a2f8736fcec0f0a4cc6596e1b25e89`와 W1 기준에서 `_build_mugong_choices`, `_build_general_choices`, 기존 `_finalize_choice`의 해당 동작은 같았다. 빌더 파일 전체의 차이는 불씨 카드 가격, QA 파일의 차이는 별도 불씨 캡처 추가였다. 본 트리의 렌더러 미커밋 변경은 상태 툴팁 레이아웃에 있었고, 이 작업의 캐시/카드 설명 함수와 무관했다.

## 수리와 씰

생산 빌더와 렌더러는 수정하지 않았다. 캡처용 `_finalize_choice(kind="mugong")`에서 전체 해금 픽스처를 사용해 실제 `_build_mugong_choices()`의 결과를 받도록 변경했다. 다른 카드 종류와 가격 설정은 기존 경로를 유지한다. 후보를 하나도 만들지 못하면 오류로 실패한다.

기존 [`perk_choice_per_card_description_smoke.gd`](../godot/tests/perk_choice_per_card_description_smoke.gd)에 실제 카탈로그→보상 빌더→설명 캐시 프로브, 카탈로그 무변경 확인, 기존 raw 픽스처의 body-only 재현, 수정된 공용 캡처 helper의 두 카드 단언을 추가했다. 이 씰은 이미 CI와 pre-push 양쪽에 등록돼 있어 목록 변경이 필요하지 않았다.

`W1_EMPTY_ACCENT=1`은 테스트 안에서 생산 후보 사본의 `description`만 제거한다. 동일한 비어 있음 검사가 RED를 검출하며, 구문/컴파일/레인 오류를 반증 성공으로 인정하지 않는다. 원본 파일 되돌리기나 Git reset을 사용하지 않았다.

## Vulkan 증거

- [생산 후보 수치 줄, 2020×1246](qa_evidence/w1_reward_accent_20260911/w1_production_accent_2020x1246.png)
- [description 제거 대조군, 2020×1246](qa_evidence/w1_reward_accent_20260911/w1_missing_description_2020x1246.png)
- [실제 draw 이후 캐시 영수증](qa_evidence/w1_reward_accent_20260911/visual_receipt.json)

두 화면은 같은 `TowerRewardPickState` → `VictoryLootPhaseState.draw_reward_pick` → 생산 `draw_tower_reward_pick` 경로로 렌더한다. 첫 두 카드의 후보는 실제 `_build_mugong_choices()`에서 받는다. 철산공·유운보의 수치 줄과 본문이 카드 안에 들어가는 것을 직접 확인했다. 무공합일·절세무공의 기존 본문도 유지된다.

생산 캡처 SHA256: `822b5b5c33e07afa0f989a42bf8d27bf89db01722f80bd8e580b44e40939d6bf`.
대조 캡처 SHA256: `d7a64eed4dcf47efb3f13cd9ce4ceb0de0c333195e3ba4370bff40b098d97d92`.

이는 결정적 보상 QA 장면의 렌더 증거다. 전체 실플레이 완주나 성능 인과 검증은 수행하지 않았다. 변경 픽셀 수에는 수치 줄 추가로 아래로 이동한 본문도 포함한다.

## 실행과 환경 한계

`godot/`에서:

```powershell
./tools/run_w1_reward_accent_qa.ps1 -Mode Smoke
./tools/run_w1_reward_accent_qa.ps1 -Mode Red
./tools/run_w1_reward_accent_qa.ps1 -Mode Warning
./tools/run_w1_reward_accent_qa.ps1 -Mode Visual
./tools/run_w1_reward_accent_qa.ps1 -Mode Load
```

증거 로그: [정방향](qa_evidence/w1_reward_accent_20260911/smoke_green.log), [수리 전 RED](qa_evidence/w1_reward_accent_20260911/baseline_fixture_red.log), [의도적 RED](qa_evidence/w1_reward_accent_20260911/intentional_red.log), [경고 스캔](qa_evidence/w1_reward_accent_20260911/warning_scan.log), [Vulkan](qa_evidence/w1_reward_accent_20260911/vulkan_green.log), [headless 환경 오류](qa_evidence/w1_reward_accent_20260911/headless_environment_detail.log), [레인 차단](qa_evidence/w1_reward_accent_20260911/headless_lane_blocked.log).

처음 Vulkan은 미준비 캐시 때문에 래퍼 exit 1이었고, source/.import/derived artifact 해시가 일치하는 파일만 독립 복사한 뒤 exit 0으로 확인했다. 최종 Vulkan에는 기존 보상 아이콘 prewarm의 백린/네쿠린 컷인 대기 경고와 ObjectDB 종료 경고가 남았다. 이를 `.gd` 정적 경고 0 또는 성능 통과와 혼동하지 않는다.

부트 확인은 현재 작업이 수정하지 않은 한미량 Live2D 경로의 LFS pointer/미준비 캐시에서 실패했다. 캐시 보충 중 2026-09-11 21:53:32 KST에 외부 측정 레인이 점유돼 보충과 재실행을 중단했다. 이후 해제를 확인해 보충만 재개했으나 4GiB 한도에서 중단됐다. 별도 headless GREEN에는 나머지 부트 에셋 준비와 위 Load 명령 재실행이 필요하다. 이번 변경은 QA 도구와 기존 씰뿐이며, 이 추가 부트 확인을 생산 회귀나 W1 수치 줄 실패로 판정하지 않는다.

저장공간 정책은 이번 격리 검증에 잔여 50GiB를 명시했다. 최초 보수적 checkout+2GiB 캐시 예상은 23,476,253,492 bytes, 검사 시 여유 86,909,911,040 bytes로 승인됐다. LFS 자동 실물화를 끄고 필요한 파일만 준비했다. 추가 부트 검증에서 캐시 보충 한도를 2→4GiB로 변경해 owner 수명 기록에 남겼다. 최종 복사는 원본+캐시 합계 4,274,229,746 bytes, 662건이다. 레인과 저장공간 한도를 우회하지 않았다. [복사 해시 영수증](qa_evidence/w1_reward_accent_20260911/cache_receipt.json)을 보존한다.

W1 판정과 요청된 구조/RED/Vulkan 증거는 완료했다. 전체 headless load를 GREEN으로 선언하지 않으며, 본 트리 반영은 하지 않고 검토 대기한다.

## 착지 메모 (관제탑, 2026-09-11)

- 본 트리 착지 집합: 보강된 씰, 캡처 helper 수리, `w1_reward_accent_visual_qa.gd`, `run_w1_reward_accent_qa.ps1`, 이 보고서, `visual_receipt.json`, `gate_receipt.json`.
- 캡처 PNG 2장과 `cache_receipt.json`, `*.log`는 본 트리에 싣지 않았다. 로그는 저장소 정책상 무시 대상이고, PNG는 착지 세션의 파일 복사가 자동 모드 분류기에 차단됐다. 원본은 격리 트리 `D:/codex_tmp/bosspong_w1_reward_accent_20260911/docs/qa_evidence/w1_reward_accent_20260911/`에 남아 있으며 위 SHA256으로 대조한다. `-Mode Visual`을 본 트리에서 다시 돌리면 같은 폴더에 재생성된다.
- 본 트리에서 `-Mode Load`로 headless load 를 재실행해 격리 트리의 환경 RED 를 대체 판정했다. 결과는 착지 커밋 메시지에 기록한다.
