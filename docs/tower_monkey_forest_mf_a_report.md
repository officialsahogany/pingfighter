# MF-A 원숭이 이벤트 검토 후보

2026-09-13. **review_pending**, 착지는 관제탑. 본 트리 편집·통합·푸시 없음.

- 기준선: `82dcba404d636455d9cf5cd7004fd9c23a04c056`
- 브랜치: `codex/tower-monkey-forest-a-20260913`
- 재사용 트리: `D:/codex_worktrees/tower-monkey-forest-b-20260912`
- A-1: `94781683948e25d127a27778eedfb8dde56b0fb2` — 조건부 풀 등록·해결 영수증.
- A-2: `33e59301f451ef1c2fac63122523c52cf8f922dd` — 종류별 초상·선택적 아트·산적 배치 유지.
- A-3: 이 보고서가 포함된 커밋 — 대사·아이템 효과·B/C 실물 연결·검증. 최종 SHA는 전달 응답과 worktree lifecycle record에 기록한다.
- 이전 브랜치 `claude/event-combat-match-reset-seal-20260913`의 `d6b3e943d3869064afab1d9ebfa987c42e1c5f4b` 보존. 새 트리 생성·삭제·예약량 변경 없음.

## 구현

물음표 풀은 실제 owner의 수호령 컬렉션이 비고 기존 동료 런타임이 없거나 `STATE_NONE`일 때만 원숭이를 후보로 삼는다. 영혼소환술 보유는 보지 않는다. 해석 결과는 노드별로 고정되고 저장 복원 후에도 유지된다. 원숭이는 반복하지 않고 기존 반복 후보는 휴식·산적이다.

풀 v4에 소진 당시 제외 항목과 등록부 크기를 남겼다. v1~v3 읽기, 구버전 소진 저장을 v4로 재저장한 뒤 재복원, 삭제된 이벤트 정리와 잘못된 영수증 거부를 검증했다. A-3에 이 이중 복원 보완이 포함된다.

기본 `TowerScriptedEventCatalog.new()`에 실물 `monkey_forest`를 등록했다. KO 25키는 지시문의 표기·대괄호·문장부호 그대로이며 7개 언어 테이블을 채웠다. `pet`은 MF-B 실물 인카운터로 진입하고 승리 후 MF-C의 `monkeyring/pending` 경로를 사용한다. B/C 공유 테스트 서술자 사전과 풀 우회 스텁을 제거했다.

`FlowNodeProgress → ScriptedEventNode.execute_action → 경제 트랜잭션 성공 → 기존 registry의 ActiveItemRuntime.fill_empty_slots_with_item`으로 바나나를 지급한다. 0/1/3칸 점유 시 3/2/0개를 지급하고 기존 아이템을 밀어내지 않는다. 가득 차도 완료하며 `record.items_granted`에 수량을 남긴다. 결제 실패·중복·복원 후 재요청은 추가 지급하지 않는다.

새 초상 카탈로그는 기존 산적 v3 캐시에 위임하고 원숭이 5장만 단계별로 확인한다. 종류별 포즈 검증, `absent` 조회 0회, 미착지 원숭이 초상 생략을 적용했다. 산적 자산 경로와 `SANJEOK_SCENE_PORTRAIT_RECT`는 변경하지 않았다. 새 배경 경로는 사전 로딩에서 확인하고 절차 배경으로 폴백한다.

## 기능 검증

로그는 격리 트리 `godot/.godot/`에 보존한다. [증빙 영수증](qa_evidence/tower_monkey_forest_mf_a_20260913/receipt.json)에 SHA-256을 고정했다.

| 게이트 | 실제 종료 / 터미널 종료줄 | 로그 |
|---|---|---|
| 최종 포커스 10종 | exit 0, `Smoke summary: PASS=10 FAIL=0 TOTAL=10`, `All Godot smoke tests passed.` | `mf_a_release_smoke.txt` |
| 전투·불씨·게스트 포함 7종 | exit 0, `Smoke summary: PASS=7 FAIL=0 TOTAL=7`, `All Godot smoke tests passed.` | `mf_a3_final_smoke.txt` |
| 터치 GDScript 전부 25개 | exit 0, `gd_warning_scan: checked 25/25`, `Godot warning scan passed with no GDScript warnings.` | `mf_a_release_warning.txt` |
| 헤드리스 로드 | exit 0, `Godot headless load check passed.` | `mf_a_release_load.txt` |
| 공백 검사 | `git diff --check` exit 0 | 커밋 직전 수행 |

최종 10종은 `tower_monkey_forest_event`, `tower_sanjeok_event`, `tower_event_encounter_catalog`, `tower_event_encounter_display_name`, `tower_ascent_scripted_event`, `tower_ascent_question_node_pool`, `tower_event_encounter_registry`, `tower_monkey_combat`, `tower_monkey_guest_save`, `tower_scripted_portrait_kinds`의 `_smoke.gd`다. 다른 묶음에서 `tower_monkey_combat_pipeline`, `tower_monkey_ember_persistence`, `tower_monkey_guest_lifecycle`, `lingpet_guest_companion`도 통과해 **중복 제외 14종**이다.

- MF-A: checks=338, authored_copy=25, locales=7, intro=5, dance_grants=3,2,0; `tower_monkey_forest_event_smoke: ok`.
- MF-B: descriptor_override=0, mf_a_registered=1, checks=259; `tower_monkey_combat_smoke: ok`.
- MF-C 저장: checks=68, production_descriptor=1, real_encounter=1; `tower_monkey_guest_save_smoke: ok`.
- MF-C 수명: checks=74; `tower_monkey_guest_lifecycle_smoke: ok`.
- 직접 동행 런타임: checks=47, zero_vitality_seconds=120, slots=2/2; `lingpet_guest_companion_smoke: ok`.
- 전투 파이프라인: assertions=201, 투사체 10프레임 0개 → 11프레임 1개, 리셋 owner 2곳.

### 의도한 역방향 RED

격리 테스트 기대값을 일시적으로 반대로 바꿔 wrapper 실패를 확인한 후 원복했다. 최종 GREEN에는 변형이 없다.

- 수호령 1마리를 원숭이 후보로 인정하라는 잘못된 기대: exit 1, `ERROR: COUNTERPROOF: collected guardian cannot enter monkey pool`, `Smoke summary: PASS=0 FAIL=1 TOTAL=1`. 로그 `mf_a1_guardian_red.txt`.
- 존재하지 않는 액티브 아이템이 유효하다는 잘못된 기대: exit 1, `ERROR: COUNTERPROOF: nonexistent active item cannot validate`, 같은 FAIL=1 종료. 로그 `mf_a3_items_red.txt`.

## Vulkan / 픽셀 검증

Godot 4.6.2, 실제 Vulkan Mobile / RTX 5070, 2020×1246. 산적은 기존 `run_tower_scripted_event_visual_qa.ps1 -Sanjeok`, 원숭이는 새 `run_tower_monkey_forest_event_visual_qa.ps1`를 사용했다.

산적 A-2 전후 `sanjeok_revealed_2020x1246.png`는 **RGBA 변경 픽셀 0**이다. 두 파일 SHA-256: `fd28573df51246e6fe62a41d36c46c1e1f64722abb85ac6d7addd6a678ed4d06`.

- 변경 전: `godot/.godot/mf_a_sanjeok_before/sanjeok_revealed_2020x1246.png`
- 변경 후: `godot/.godot/codex_captures/tower_scripted_event/sanjeok_revealed_2020x1246.png`
- 두 wrapper exit 0, `Tower sanjeok Vulkan visual QA passed.`

원숭이 캡처 루트: `godot/.godot/mf_a_visual_14264_20260913070822704/`.

- `monkey_intro_missing_art.png`: 실제 부팅 및 F5 노드 진입, 초상 생략·절차 배경·첫 대사 확인.
- `monkey_dance_absent.png`: 실제 렌더러의 absent 텍스처 요청 0회.
- `monkey_dance_three_bananas.png`: 실제 춤 선택이 준 바나나 3개를 생산 전투 HUD에서 확인.
- `monkey_dance_empty_slots_reverse.png`: 같은 HUD의 빈 인벤토리 역방향 캡처. 세 슬롯 영역 변경 픽셀 3945/3881/4287.
- 첫 표시 전후 초상 카운터는 probes=5, loads=0, ready=true로 동일. 배경 파일 조회·로드 카운터 증가 0.
- exit 0, `tower_monkey_forest_event_visual_qa: ok size=2020x1246 production_battle_renderer=1 dance_items=3 absent_requests=0`.
- `MF_A_ENGINE_EXIT=0 PRIORITY=BelowNormal SAMPLES=310`, `MF-A event Vulkan QA passed.`

## 범위 차이와 제한

- 사용자 후속 지시대로 기존 캐시 트리를 재사용했다. 원본 PNG 및 정규화한 `.import`가 본 트리와 일치하는 기존 HUD 캐시 1건만 보충했다: ctex 407442B + md5 91B. `mf_a_cache_repair.json`에 해시가 있다. 헤드리스 import·캐시 커밋·예약 정책 변경 없음.
- 명시 소유 파일 외에 flow의 owner/registry 전달, 공용 presentation state, 산적/공용 이벤트 fixture와 등록 목록 기대값, 문서와 QA 도구를 갱신했다. MF-B/C 생산 전투·게스트 구현은 수정하지 않았다.
- MF-ART 승격은 범위 밖으로 미수행. 이번 캡처는 아트 없음 상태의 기능 승인이다.
- 초기 QA 도구의 준비 대기·크기 오류와 기존 HUD 캐시 누락은 해결했다. 최종 Vulkan wrapper는 serious error 0으로 통과했지만 부팅에는 기존 owner의 `floor1_identity map_seed missing`, `smasher_void_phantom_writhe` preset, `PrewarmColdInstantiate` 127.4ms 경고와 종료 ObjectDB 경고가 남는다. MF-A 직접 스모크 누수 게이트와 전체 게임 종료 경고를 구분한다. 전체 프로세스 무경고·무누수 또는 성능 승인을 주장하지 않는다.
- 새 QA와 최종 smoke/warning/load는 `-AllowDuringPlay` wrapper에서 BelowNormal을 확인하고 호출자 우선순위를 복원했다. 새 QA는 자기 PID 트리만 낮추고 고유 engine log 및 별도 APPDATA를 사용한다. 사용자의 게임/에디터를 종료하지 않았다.
- nightly 전체, 전체 경고 스캔, MF-C 전체 lingpet 회귀 묶음은 이번 MF-A에서 재실행하지 않았다. 보고한 14종과 렌더 범위의 GREEN이다.
- 본 트리 HEAD는 별도 작업으로 `e9c77990234060cb5e5bf63814911261dfba68ce`까지 이동해 있었고 WIP/인덱스가 남아 있다. 해당 트리는 읽기만 했으며 MF-A 착지 대상으로 수정하지 않았다.
