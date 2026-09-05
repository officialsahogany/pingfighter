# FB2-9 rev1 검증 보고 — 2026-09-05

- 브랜치: `codex/fb2-9-rev1-reward-map-preview-20260905`
- 기준: 최초 발행 `35c4921bb`의 부모 `93350c065142dfc0e98796090688bc546c357538`
- 워크트리: `D:/codex_tmp/bosspong_fb2_9_rev1_93350c065`
- 보존 증거: `D:/codex_tmp/fb2_9_rev1_evidence_93350c065_20260905` (`sha256.json` 포함)

A의 pending 조건에서 read-only 미리보기 면제와 B의 수납 별점 표시는 수정·정/역 검증했다. **A의 자연 발생 원인은 지정 기준에서 핸드오프 설명과 일치하지 않았다.** 아래 조건 픽스처 결과와 자연 경로 결과를 분리해서 판단해야 한다. 본 트리 편집·통합·푸시는 하지 않았다.

## 기준과 증거 범위

- 전체 체크아웃 완료 후 status 0, deleted 0, 미실체화 LFS 포인터 0을 확인했다.
- 첫 캐시 씨딩은 2,370개 import 중 소스/설정 SHA256이 일치하는 2,324개에서 산출물 2,605개를 복사했다. 누락 산출물 48개는 형제 워크트리에서 동일 소스·import 조건으로 추가 복사했고, 선언된 산출물 누락은 최종 0개다. 캐시·캡처는 커밋하지 않는다.
- 본 트리의 편집기/게임은 종료하지 않았다. headless import도 실행하지 않았다. 검증은 `-AllowDuringPlay`를 선언한 래퍼를 통해 BelowNormal 우선순위와 고유 로그를 사용했다.
- 기준의 `_update_map_transition_with_floor_reveal`은 전투 진입 전에 가시 지도에서 제목을 완료한다. `_complete_map_transition`과 `_finish_vertical_slice`에는 여전히 `cancel()`이 있다. 실제 생성 경로(seed 1)의 전투 도착에서 pending은 false였다.
- 따라서 새 input 씰은 실제 전투 도착 뒤 `begin_if_needed(2, 1)`로 pending 조건을 명시적으로 넣는다. 로그에 `injected=true natural_baseline_pending=false`를 남긴다. 타이머나 그래프를 수정한 생산 코드, 자연 재현에 성공했다는 주장은 없다. 관문 전투를 자연 플레이해 동일 회귀를 재현하는 증거는 **미확인**이다.
- 요청된 `character_info_guardian_egg_sync_render_smoke.gd`는 이 기준에는 없다. 확인 당시 본 트리의 미추적 WIP에만 있어 후보에 가져오지 않았다. 해당 씰의 후보 GREEN은 **미검증**이다.

## 생산 수정

| 항목 | 변경 | 유지한 계약 |
|---|---|---|
| A | `_open_map_overlay`의 pending 거부에 `not read_only` 조건 추가, 1줄 | 일반 지도 거부, route-arrival flash 거부, 기존 리빌 타이밍 |
| B | 표시 snapshot 함수에 기본값 1인 `guardian_star_rating` 인자/키 추가; 실제 호출자가 `_current_profile.get_guardian_star_rating()` 전달 | 수납 중 공개 전투 키 억제, 별점 산식 |
| B | 표시 snapshot이 merge된 후 `_resolve_stowed_title`에서 `format_name` 적용 | 표시 rating → panel rating → 1 우선순위; 탭이 없으면 pet_id 이름 fallback |

생산 수정은 4파일, +11/-5다. `character_info_display_snapshot`의 소비처는 HUD vitality projection 하나이며 게임플레이 읽기 경로는 추가하지 않았다.

## 정/역 검증

| 검증 | 실제 결과 |
|---|---|
| A 정방향 | `pending=true flash=false choice=true opened=true`; 실제 `BattleSceneInputController.handle_unhandled_input(M)` 사용 |
| A 상태 불변 | 150프레임 갱신(2.5초), Vulkan draw, M 닫기 후 `pending=true progress=0.0 mutation_delta=(0, 0, 0)`; begin-visible/update/cancel 호출 증가 0; 선택·run snapshot 불변 |
| A 역방향 | 면제만 임시 제거: `opened=false`, `pending reward M must open read-only map through BattleSceneInputController`, wrapper exit 1, PASS=0 FAIL=1 |
| 자연 층 경로 | 실제 노드 선택·모달 ESC·전투 완료 경계를 진행: 2·3층 각각 starts=1, duration=2.0, max_effective_alpha=1.0, obscured_frames=0; skip 2회·hitch 4조건·게임플레이 RNG 동일 |
| B 정방향 | 실제 grant → stow → panel build/merge: rating=3, display_rating=3, 제목 `마리보 ★★★`; 공개 skill id 빈값/방어율 0 유지; 수납 전후 표시값·스탯·스킬카드 동일 |
| B 역방향 | `format_name` 반환만 임시 제거: rating=3/display_rating=3인데 제목 `마리보`; 별점 제목 단언 및 fallback 단언 RED, wrapper exit 1, PASS=0 FAIL=1 |
| 복원 후 집중 묶음 | wrapper exit 0, `Smoke summary: PASS=6 FAIL=0 TOTAL=6`, `All Godot smoke tests passed.` |

집중 6종: `tower_ascent_map_overlay_input_smoke`, `tower_floor_entry_title_production_smoke`, `character_info_lingpet_duration_bar_smoke`, `lingpet_one_guardian_roster_smoke`, `tower_map_floor_reveal_cloud_contract_smoke`, `tower_ascent_map_overlay_render_smoke`.

input 씰은 기존 층 타이틀 생산 씰의 생성 경로를 상속하고 전투 복귀 전 hook을 사용한다. 기존 가짜 입력 대역 레그도 유지했다. B의 오래된 씰 대역에는 별점 owner 속성을 추가하고 현행 카탈로그 상한인 Lv.3을 사용했다. 수납 캡처 도구의 제거된 친밀도 API 호출/조건도 정리했다.

## Vulkan 캡처

Godot 4.6.2, Vulkan 1.4.325, Forward Mobile, RTX 5070, 2020×1246. 두 스크립트 exit 0, 래퍼 마지막 줄은 `FB2-9 rev1 Vulkan QA passed: required_captures=3`이다. 세 PNG를 직접 열어 확인했다.

- [A: pending 조건의 보상 M 미리보기](D:/codex_tmp/fb2_9_rev1_evidence_93350c065_20260905/pending_reward_map_preview.png)
- [A: 이후 자연 경로의 2층 봉인된 용소 제목](D:/codex_tmp/fb2_9_rev1_evidence_93350c065_20260905/floor_02_title.png)
- [B: 수납 중 TAB 제목 마리보 ★★★](D:/codex_tmp/fb2_9_rev1_evidence_93350c065_20260905/stowed_tab.png)

2층 캡처는 pending 보존을 수정한 새 복귀 타이밍의 증거가 아니다. 해당 타이밍은 범위 밖으로 두었고, 동일 실행에서 이어지는 기존 자연 지도 경로의 제목 표시를 기록했다. 3층 제목 캡처도 보조 자료로 보존했다. 전체 게임 수동 플레이 인증은 아니다.

재실행: `godot/tools/run_fb2_9_rev1_live_qa.ps1 -OutputDir <새 증거 폴더>`.

## 표준 게이트와 남은 한계

- Headless load: exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.`
- 접촉 GDScript 8개 warning scan: exit 0, 8/8, 경고 없음.
- 전체 warning scan: **선재 RED**. 총 3,938개 중 2,250까지 진행한 chunk에서 `active_item_pokhwatan_rebrand_smoke.gd`, `active_item_throw_dynamite_renderer_smoke.gd`가 생산 렌더러에 없는 상수를 참조해 실패했다. 관련 파일은 기준과 동일하며 수정하지 않았다. 나머지 전체 스캔/전체 nightly GREEN은 주장하지 않는다.
- 일부 기존 경로는 `ObjectDB instances leaked` 경고를 내며, MainScene Vulkan 경로는 `smasher_void_phantom_writhe` 미등록 preset 경고를 낸다. 래퍼는 이를 경고로 분류해 통과했다. headless load 자체는 누수 경고 없이 종료했다.
- CI/pre-push: 새로 강화한 입력/수납 씰 2개를 양쪽에 등재. 409/409, 중복 0, 순서 동일.
- `tools/verify_agent_harness.ps1`: exit 0, `agent harness verification: ok`.
- `git diff --check`: 통과.

## 접촉 경로

```text
.github/workflows/godot-ci.yml
docs/feedback2_9_rev1_codex_report.md
godot/scripts/hud/character_info_overlay_lingpet_vitality_projection.gd
godot/scripts/lingpet/lingpet_egg_runtime.gd
godot/scripts/lingpet/lingpet_runtime_snapshot_builder.gd
godot/scripts/tower_ascent/tower_ascent_flow_map_overlay_runtime.gd
godot/tests/character_info_lingpet_duration_bar_smoke.gd
godot/tests/tower_ascent_map_overlay_input_smoke.gd
godot/tests/tower_floor_entry_title_production_smoke.gd
godot/tools/character_info_lingpet_stowed_capture.gd
godot/tools/run_fb2_9_rev1_live_qa.ps1
godot/tools/run_pre_push_checks.ps1
```
