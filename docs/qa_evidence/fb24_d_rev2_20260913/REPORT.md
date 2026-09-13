**Feedback24 D rev2 / R1–R5 격리 후보 — 2026-09-13**

보스 카드 트레이를 상단 HUD와 하단 오브 사이에 배치하고, 이동만으로 들어가지 않을 때 카드·간격을 균등 축소한다. 승인된 v1 아트를 재절단한 슬림 v1b로 교체했다. 공유 크롬 프리웜은 공통 11단계로 옮겼다. 요청된 나이틀리 3건은 기대값·파일 모두 무수정 GREEN이다. **전체 부트 스모크는 기존 오버레이 프리웜 계약 8건 때문에 baseline RED가 남는다.** 새 공통 11단계 단언은 GREEN이며, 해당 8건은 기준선 컨트롤러·기준선 테스트 사본에서도 동일하게 재현했다.

브랜치 `codex/fb24-d-rev2-tray-avoid-20260912`, 재사용 워크트리 `C:/codex_gate_trees/fb24_d_ui_chrome_20260911`. 시작 시 최신 본 트리 HEAD `d3a6ea52391f6acc425c1cd366bd6c9d84626210`을 기준선으로 고정했고 `6da66f10d`의 후손임을 확인했다. 이전 rev1 tip `2c5e7137a95a78f849d4ea1f64f8129178bb902c`은 기존 브랜치에 보존했다. 전환을 막던 미추적 UID 3개만 `.tmp/fb24_d_rev2_preserved_uids/`에 보관했다. 본 트리 소스 편집·통합·푸시 없음. 제출 상태는 `review_pending`, 착지는 관제탑이다.

공용 회피 오너는 `stage1_pillar_hud_scene_drawer._sync_boss_card_avoid_rect_for_boss_hud`이다. 실제 `Stage1PillarUiLayout.build_layout/build_skill_orb_context`와 `SmasherSkillOrbLayout.get_cluster_bounds`를 사용한다. 기력 구슬·스킬 오브 중심/반경, 프레임 패딩, 스매셔/바이퍼 각도 및 6슬롯 보정이 그대로 반영된다. `boss_skill_card_avoid_rect = orb_cluster.merge(commando_firearm_panel_rect)`이고, 화기 패널이 없으면 cluster 자체다. 기존 화기 키는 유지한다. 레이아웃/캐릭터/슬롯 수가 같은 동안 cluster를 재사용한다.

실제 트레이 소비처는 Dalji·Gaksital·Pododaejang·Stage 3·Ponk·Hongryun·Tetriser·Akamu **8곳**이다. 모두 새 키를 우선 읽고 기존 화기 키로 폴백한다. 요청 목록의 Minotaur는 기준선부터 `build_card_layout() == {}`인 무카드 스텁이므로 그대로 유지하며 불필요한 프리웜 게이트만 제거했다. Stage 2의 기존 화기 회피 씰도 유지했다. Stage 3는 새 HUD Dictionary를 만들기 때문에 회피 rect와 상단 한계를 명시적으로 전달했다. GRT-023 경로 목록과 문서를 갱신했다.

상단 한계는 통화 띠 하단(`48 × HUD scale`), 실제 통화 rect, 카드 레인과 X축으로 겹치는 보유 무공 스트립 하단 중 최댓값에 여백을 더한다. 요청 해상도의 무공 스트립은 별도 왼쪽 열이어서 전체 스트립 높이를 오른쪽 카드 레인에서 무조건 공제하지 않는다. 실제 strip rect와 tray rect의 비중첩을 24개 경우 모두 검사했다. 아래 한계는 오브/화기 회피 rect 상단에서 기존 GRT-023 간격(`max(8, round(14 × pillar scale))`)을 뺀 값이다.

원래 카드 크기를 W×H, 카드 수를 N, 간격을 G라고 하면 `body_h=N×H+(N−1)×G`, 고정 캡은 각각 `0.16×W`이다. `fit=clamp((safe_bottom−top_limit−2×cap)/body_h, max(24/W,10/H),1)`로 카드 크기와 간격만 축소한다. 트레이 전체를 안전 구간 중앙에 놓으며 기존 `resolve_stack_start_y()` 본문은 변경하지 않았다. `fit==1`인 4·5장도 기존 필러 중앙보다 위로 이동한다. 캐시에는 같은 입력의 읽기 전용 fitted metrics를 보관한다.

실측 fit 표다. 3·4·5장 열의 값은 각각의 독립 검사 결과이며, 상세 rect·간격·카드 크기는 [24행 측정 원본](geometry/matrix.json)에 있다.

| 해상도 | 캐릭터 | 3장 fit | 4장 fit | 5장 fit | 7장 fit | 7장 카드 px | 7장 오브 여백 px |
|---|---|---:|---:|---:|---:|---|---:|
| 2020×1246 | 스매셔 | 1 | 1 | 1 | 0.985618 | 214.86×68.01 | 80.00 |
| 2020×1246 | 바이퍼 | 1 | 1 | 1 | 0.999031 | 217.79×68.93 | 80.00 |
| 1456×1086 | 스매셔 | 1 | 1 | 1 | 1 | 118×37 | 156.56 |
| 1456×1086 | 바이퍼 | 1 | 1 | 1 | 1 | 118×37 | 159.97 |
| 3840×2160 | 스매셔 | 1 | 1 | 1 | 0.762376 | 350.69×110.54 | 169.00 |
| 3840×2160 | 바이퍼 | 1 | 1 | 1 | 0.773374 | 355.75×112.14 | 169.00 |

3840×2160 스매셔 4장은 460×145px 그대로, 오브 여백 284.94px이다. 5장도 같은 크기 그대로, 여백 200.94px이다. 2020×1246 스매셔 4장은 218×69px 그대로, 여백 196.61px이다. 전체 매트릭스의 최소 여백은 부동소수점 오차를 반올림한 80.00px이다. 더 좁은 1456 모드에서는 필러 폭에 비례한 원래 카드가 작아 7장도 축소 없이 들어간다.

v1b는 [재절단 스크립트](recut_tray.py)로 재현된다. 승인 runtime v1 실제 크기 761×1354를 기준으로 안쪽 황동 레일·조용한 중앙 영역·작은 상하 꽃만 재배치했다. 원본 후보 1122×1402를 runtime 크기로 오인하지 않았다. 결과는 638×816 RGBA, SHA-256 `a85be3acc4339d6b716e14c1caf136da8d0062439ed7d6c41e012e7afc34a31f`, 9패치 경계 X `[0,44,594,638]`, Y `[0,88,728,816]`이다. 외곽 네 모서리 alpha=0을 검사했다. 좌우 인셋은 fitted 카드 폭의 0.08, 캡은 축소 전 카드 폭의 0.16으로 고정한다. 트레이/필러 폭의 매트릭스 최댓값은 0.551544로 씰 0.62 이하다. 무압축 원본 2.0MiB 미만, 임포트 ctex 약 398KiB라 대형 시트 경로를 사용하지 않는다. 원본 v1은 보존했다.

공통 11단계는 `LingpetRailCard.prewarm_step()` → `Fb24Sockets.prewarm_step()` → `Tray.prewarm_step()` 순서로 각각 false면 반환한다. 대기 detail label은 `lingpet_rail_card`, `fb24_sockets`, `boss_card_tray`이며 기존 `11_lingpet_rail_card` 라벨은 보존했다. 기존 게이트가 있었던 stage renderer 8곳과 shared pillar의 소켓 게이트를 제거했다(Stage 3는 원래 staged gate가 없음). 동기 우회 진입은 9개 renderer의 `prewarm_assets()`에서 `Tray.prewarm()` 1회, shared pillar의 `prewarm_assets()`에서 sockets/tray 각 1회로 처리한다. 이 경로는 Stage 1/2/5/6/7/8 pillar shell의 동기 호출·fallback, 직접 renderer를 사용하는 QA 도구를 포함한다. 보상 overlay의 독립 소켓 prewarm은 그대로다. `RetainedHud.begin_submit/begin_boss/take_boss_slots/dispatch` 호출들과 `lingpet_rail_card.gd`, `active_item_hud_renderer.gd`는 변경하지 않았다.

검증은 Godot 4.6.2 공식 빌드, 저장소 wrapper의 `-AllowDuringPlay`/BelowNormal/고유 로그 경로로 실행했다. 본 트리의 사용자 게임·에디터는 종료하지 않았다. 전용 측정 레인이 점유된 동안의 실행 차단 로그도 보존했다. 아래는 실제 터미널과 결과다.

| 검사 | 실제 터미널 | 결과 / 근거 |
|---|---|---|
| spec + 역방향 merge | `boss_skill_card_hud_spec_smoke: ok` | wrapper 0, [5건 최종 실행](logs/acceptance_smoke_second.txt) |
| chrome | `FB24_D_CHROME PASS=375 FAIL=0`, `fb24_d_chrome_smoke: ok` | wrapper/shell exit 0, [캐시 보완 후](logs/chrome_final.txt) |
| Stage 4 nightly | `stage4_boss_skill_hud_prewarm_smoke: ok` | 위 5건 wrapper 0, 기대값 무수정 |
| Stage 6 nightly | `stage6_boss_skill_hud_prewarm_smoke: ok` | 위 5건 wrapper 0, 기대값 무수정 |
| Stage 6 shell nightly | `stage6_visual_shell_prewarm_smoke: ok` | 위 5건 wrapper 0, 기대값 무수정 |
| 공통 11단계 | `FB24_D_REV2_COMMON_11: ok sockets=2 tray=1` | 신규 단언 GREEN |
| 전체 boot | **`ok` 없음** | wrapper 1, 기준선과 동일한 overlay 실패 8건 |
| 접촉 19 .gd 경고 | `Godot warning scan passed with no GDScript warnings.` | wrapper 0, [로그](logs/warning_final.txt) |
| headless load | `Godot headless load check passed.` | wrapper 0, [로그](logs/headless_load.txt) |
| Vulkan 즉시/리테인드 | `fb24_d_rev2_visual_qa: ok`, `FB24_D_VULKAN_PASS engine_exit=0` | 각각 wrapper 0, [즉시](logs/vulkan_final.txt) / [리테인드](logs/vulkan_reference_retained.txt) |
| CI/pre-push, diff | focused 512개 순서까지 동일, `git diff --check` | 0, [정적 보존 증거](static_gates.json) |

전체 nightly suite는 실행하지 않았다. 지정된 nightly 3개 파일은 기준선과 SHA-256이 동일하다. 초기 `final_smoke.txt`의 그룹 wrapper 1은 chrome이 missing `nekuring_cutin_art` 캐시 오류를 출력했기 때문이다. 해시가 다른 본 트리의 그 이미지 캐시는 복사하지 않았다. 기준선 이미지의 별도 비헤드리스 editor import 후 chrome이 wrapper 0으로 통과했다. 로그의 `WRAPPER_EXIT=` 빈 값은 정상 반환 wrapper가 `$LASTEXITCODE`를 설정하지 않은 기록이며, 실제 외부 실행 shell exit는 0이었다. 스레드 프리웜 지연/ObjectDB 종료 경고는 보존했고 `.gd` 경고 스캔 결과와 구별했다.

역방향 두 가지를 [원본 로그](logs/boot_and_reverse_final.txt)와 [분류 결과](counterproof_results.json)에 보존했다. 화기 패널만 반환하도록 바꾼 producer 사본은 `FB24_D_REV2_REVERSE_MERGE: RED detected tray intersects orb cluster`를 출력했다. Stage 4 머리에 트레이 게이트 두 줄만 복원한 사본은 첫/둘째 텍스처 수, 셋째 완료, 전체 캐시, 완료 멱등성 **5개 단언 실패 / exit 1**이다. [사본 재현 도구](prepare_fixtures.py)는 기준선 renderer/spec/tray와 역방향 사본을 작업 전용 `.godot/fb24_d_rev2_*`에만 만든다. [해시와 변환 내역](fixture_sources.json)을 함께 남겼다.

**[차단급·기준선] 전체 boot 스모크의 overlay 8건은 후속 오너 확인이 필요하다.** 기준선 테스트가 overlay의 staged cursor를 직접 특정 단계로 건너뛰지만 현재 overlay에는 그 앞의 FB24 reward panel / unlock-swap chrome 프리웜 게이트가 있다. 현재 stamp, six-state button, parent cursor hold/advance, 완료 라벨 및 멱등성 단언이 그 앞에서 막힌다. 기준선 컨트롤러와 원래 테스트를 복원한 사본에서도 같은 8개 메시지가 나온다. R4의 허용 경계 밖인 overlay를 변경하거나 기대값/선행 동기 드레인으로 실패를 감추지 않았다. 해당 전체 게이트를 GREEN으로 제출하지 않는다.

캡처는 실제 Stage 3 pillar scene → boss renderer, 실제 orb UI renderer/owned strip 및 Vulkan framebuffer를 사용하는 고정 상태 QA다. `soul_summon_art` 활성 duration fill 0.70을 포함한다. 실제 전투 플레이·성능 측정 증거는 아니다. 카드 없이 그린 framebuffer와 카드 포함 framebuffer를 오브 AABB 안에서 비교해 수정 후 변경 픽셀이 0임을 확인했다. 기준선 4장·5장은 같은 검사에서 실제 오브 가림을 재현한다.

| 조건 | before 오브 변경 px | after 오브 변경 px | after 여백 | 원본 해상도 캡처 |
|---|---:|---:|---:|---|
| 3840×2160 스매셔 4장 | 12,575 | 0 | 284.94px | [before](captures_final/3840x2160_smasher_4cards_before.png) / [after](captures_final/3840x2160_smasher_4cards_after.png) |
| 3840×2160 스매셔 5장 | 59,225 | 0 | 200.94px | [before](captures_final/3840x2160_smasher_5cards_before.png) / [after](captures_final/3840x2160_smasher_5cards_after.png) |
| 2020×1246 스매셔 3장 | — | 0 | 236.61px | [after](captures_final/2020x1246_smasher_3cards_after.png) |
| 2020×1246 스매셔 7장 | — | 0 | 80.00px | [after](captures_final/2020x1246_smasher_7cards_after.png) |
| 2020×1246 바이퍼 5장 | 1,100 | 0 | 159.97px | [before](captures_final/2020x1246_viper_5cards_before.png) / [after](captures_final/2020x1246_viper_5cards_after.png) |

사용자 참조의 전통풍 고양이 배경은 기준선 HEAD에 없는 본 트리 미커밋 아트다. 해당 PNG 세 장만 읽기 전용으로 로드한 별도 리테인드 캡처도 남겼다: [4장 전](captures_reference_retained/3840x2160_smasher_4cards_before.png) / [4장 후](captures_reference_retained/3840x2160_smasher_4cards_after.png), [5장 전](captures_reference_retained/3840x2160_smasher_5cards_before.png) / [5장 후](captures_reference_retained/3840x2160_smasher_5cards_after.png). 이 배경을 후보 runtime에 복사하거나 통합하지 않았다. [참조 SHA](captures_reference_retained/read_only_reference_art.json)와 [리테인드 픽셀 측정](captures_reference_retained/capture_receipt.json)을 별도 보존했다.

새 v1b와 기준선 nekuring 이미지의 import는 작은 격리 프로젝트의 **비헤드리스** editor가 소유했다. source/sidecar 일치와 산출물 해시를 검사한 뒤 필요한 task-local cache만 materialize했다. [v1b receipt](import_materialization.json), [nekuring receipt](nekuring_import_materialization.json). 본 트리 `.godot` 쓰기 및 헤드리스 import 없음. 저장공간이 80GiB 미만으로 내려갔을 때 복사를 중단했고, 92GiB 이상으로 회복한 뒤 표준 reserve 안에서만 진행했다. 정책 예외나 타 워크트리 삭제는 사용하지 않았다. 캐시·기존 미추적 UID는 제출 대상이 아니다.

재현 순서는 `py -3.12 docs/qa_evidence/fb24_d_rev2_20260913/prepare_fixtures.py`, 저장소 smoke/load/warning wrapper, `FB24_D_EVIDENCE_DIR`를 지정한 `run_fb24_d_visual_qa.ps1 -Script res://tools/fb24_d_rev2_visual_qa.gd -Terminal 'fb24_d_rev2_visual_qa: ok'`이다. 리테인드는 `PILLAR_HUD_RETAINED_ENABLE=1`, 선택적 참조 아트는 `FB24_D_REFERENCE_ART_ROOT`를 사용한다. 모든 재실행은 현재 저장공간·측정 레인 guard를 따라야 한다.
