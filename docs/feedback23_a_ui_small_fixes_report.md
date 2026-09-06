# FB23-A UI 소수리 검증 기록

진행 상태: FB23-A 네 항목 구현·정/역 스모크·Vulkan 전후 검수 완료. 격리 브랜치의 착지 후보.

- 기준: `b13911a97fb20f962f0ef096c914c9474fbeb0ef`
- 브랜치: `codex/fb23-a-ui-small-fixes-20260906`
- 격리 트리: `D:/codex_tmp/bosspong_fb23_a_b13911a97`
- 본 트리 편집·착지·푸시 없음. 격리 브랜치에만 커밋하며 착지는 관제탑 소유.

## 구현

| 항목 | 변경 |
|---|---|
| A1 | 캐릭터 선택 주요 폰트 확대. 로스터 이름·리그 탭 실측 맞춤/말줄임. CJK 긴 단어 줄바꿈. 설명 15px 하한·최대 두 줄. 정보 행 32/52px, 아트 카드 최소 120px, 부족하면 정보 영역 전체 양보. |
| A2 | 수호령 스킬카드 성급 배지의 파란 외곽선만 제거. 어두운 채움과 성급 텍스트 유지. |
| A3 | 오른쪽 공통 열 마진 기본 50px, 가용 기둥 폭으로 제한. 보스·플레이어 구슬과 초상 정렬 유지. 모바일 터치 회피 영역도 같은 좌표 사용. 왼쪽 열 기존 25px 유지. |
| A4 | 세 대화 표면의 화면 내 배경 클릭 진행. 선택지·카드·버튼 영역 제외. 대화창 안/밖을 가로지르는 press/release와 미무장 release 거부. 기존 키 경로 유지. |

A1 실측에서 이름판 제목/라틴 이름/소속의 세로 간격을 폰트 ascent/descent로 확보하고, 일본어 이름이 설명 열을 침범하지 않도록 이름 열 폭을 설명 시작점까지 제한했다. 좌측 6% 시작점과 설명 `available_height` 식은 유지했다. 7개 언어 카탈로그 문구는 변경하지 않았다.

실측 주의: 전투 배치는 `BattleViewLayout`의 상하 여백을 포함한다. 활주구슬 아틀라스의 전체 draw 지름은 논리 반지름 55px 기준 181px이므로, A3 스모크는 실제 전투 배치와 아틀라스 외곽까지 검사한다.

## 환경 준비

- 전체 체크아웃 완료.
- 본 트리에서 소스·`.import` 해시가 일치하는 2,317개 임포트의 아티팩트 2,598개 씨딩.
- 누락된 53개 사이드카의 아티팩트 55개를 형제 트리에서 동일 해시 검증 후 추가 씨딩. 미해결 0.
- `.godot` 캐시와 검증 산출물은 커밋 대상에서 제외.

## 검증

| 게이트 | 상태 |
|---|---|
| 신규 3개 스모크 CI/pre-push 목록 일치 | 통과 |
| `git diff --check` | 통과 |
| Vulkan 래퍼 PowerShell 구문 | 통과 |
| 접촉 `.gd` 경고 스캔 | 15개 통과, 이후 변경한 최종 QA 드라이버 재검사 통과 |
| 신규/기존 생산 경로 스모크 | 신규 3개 + 기존 14개 통과 |
| A1/A2/A3/A4 역방향 RED | 4개 모두 해당 단언으로 exit 1; 복원 해시 일치 |
| headless load | 통과 |
| Vulkan 전후/모바일/툴팁/레일/대화 캡처 | before 3장 + after 8장, 래퍼 exit 0 및 이미지 검수 통과 |
| harness verifier | exit 0, `agent harness verification: ok` |

산출물 경로: `D:/tmp/fb23_a_qa`. `measurement lane is busy`는 제품 실패가 아닌 대기로 분류하며, 플래그 제거 후 재시도한다.

### 정방향 근거

- `smoke_focused_52296_20260906160540437.log`: `PASS=15 FAIL=0 TOTAL=15`, 래퍼 exit 0.
- `smoke_restored_37124_20260906161655007.log`: 모든 임시 역패치 복원 후 신규 세 스모크 `PASS=3 FAIL=0 TOTAL=3`, 래퍼 exit 0.
- A1: `feedback23_a_character_text_seal: draws=140 measured_texts=4857 overflow=0`. ko/en/zh/ja/es/pt-BR/ru × 5캐릭터 × 2020×1246, 1456×1086, 900×1200, 560×900. 실제 draw 텍스트의 폭·베이스라인 컨테이너 포함 검사와 이름판 텍스트 쌍의 겹침 검사. 데스크톱 아트 카드 292–532px, 정보 행 전 경우 3개 유지(영역 양보 미발생).
- A2: 기존 `feedback19_guardian_star_compression_smoke` 통과. 신규 배지 검사는 채움·텍스트 보존과 외곽선 부재 확인.
- A3: `feedback23_a3_gap` 2020×1246에서 72.400039px/기대 72.400000, 1456×1086에서 63.066700px/기대 63.066667. 기존 EI2, reactive portrait, feedback16 T2 통과.
- A4: `controller_to_node_progress=6 outside_skip_advance_complete=6 reserved=20 drag=52 unarmed=6`. 세 표면 × 마우스/터치, `BattleSceneInputController → node_progress` 생산 경로. 기존 scripted-event, 태극노인 RPG/node, campfire rework 씰 통과.
- 나머지 회귀: character-select layout/info panel/skill hover/language button, mobile touch accept/battle controller 통과.
- `warning_final_40472_20260906160551829.log`: `checked 15/15`, `Godot warning scan passed with no GDScript warnings.`, exit 0.
- `load_final_52424_20260906160755277.log`: `Godot headless load check passed.`
- `harness_final_44088_20260906160714134.log`: interactive-play guard fixture 및 하네스 검사 통과, exit 0.
- 최종 QA 코드: `warning_visual_resize_49292_20260906162742624.log` checked 1/1, exit 0. 최종 래퍼: `harness_final_wrapper_32060_20260906162814355.log` exit 0.
- 복원 후 load 재확인: `load_restored_46052_20260906162339882.log`, `Godot headless load check passed.`, 래퍼 exit 0.

### 역방향 근거

| 임시 복원 | 실제 실패 | 로그 (모두 래퍼 exit 1) |
|---|---|---|
| A1 로스터 맞춤 제거 | ru/1456×1086 이름 rect가 카드 밖으로 이탈 | `smoke_a1_red_53092_20260906161120608.log` |
| A2 파란 외곽선 복원 | `star badge must not restore the blue outline` | `smoke_a2_red_9560_20260906161147340.log` |
| A3 마진 25 복원 | 간격 36.199966/31.533374로 감소, 50px 기준 단언 실패 | `smoke_a3_red_41440_20260906161156551.log` |
| A4 배경 포인터 거부 복원 | 세 표면 모두 밖 클릭 skip/next/complete 실패 | `smoke_a4_red_40220_20260906161207522.log` |

네 역패치는 `apply_patch`로 한 번에 하나만 적용·복원했다. `FB23_RED_RESTORE_HASH_OK`와 신규 세 스모크 재통과로 수정본 복원 확인. 기준 버전 캡처용 임시 패치는 A1–A3의 런타임 6개 파일을 정확히 `b13911a97` 내용으로 바꾸며, A4와 테스트 도구는 유지한다.

### 캡처 절차와 한계

`godot/tools/run_feedback23_a_visual_qa.ps1`로 실제 창/Vulkan Forward Mobile/RTX 5070에서 실행한다. 래퍼는 `-AllowDuringPlay`, 고유 로그, 호출자 우선순위 finally 복원, 렌더링 자식 프로세스까지 지속적인 BelowNormal 검증을 사용한다. 캐릭터 선택은 실제 장면의 SubViewport 렌더, 전투는 실제 MainScene 초기화·pillar prewarm·수호령 보유 경로를 사용한다. 전투 시뮬레이션은 캡처 드라이버가 정지한다. 구슬 두 곳의 실제 색상 픽셀과 hover 툴팁 draw rect를 단언한다.

초기 QA 드라이버의 HUD 준비 누락과 hover 상태 덮어쓰기를 이미지 검수에서 발견해 보완했다. 초기 캡처는 승인 증거에서 제외한다. 레일 확대 저장의 이미지 포맷 불일치도 래퍼의 오류 검사에서 RED가 되어 포맷 변환을 추가했다. 최종 A2 이미지는 실전 2020×1246 프레임의 생산 레일 rect를 crop하고 nearest로 확대해 760×750에 담은 것이며, 760px 폭 게임 레이아웃 검증을 뜻하지 않는다.

최종 로그는 `visual_before_16392_20260906162625941.log`와 `visual_after_8264_20260906162732402.log`이다. 두 래퍼 모두 `FB23_A_VULKAN_OK exit=0`, 실제 엔진도 exit 0. 자식 프로세스 BelowNormal 검증은 각각 177/172회. after에서 구슬 색상 픽셀 2020×1246 플레이어/보스 1276/1355, 1456×1086 1343/1404(각 최소 300)를 확인했다. hover 후 모바일 전환 시 생산 `_process`를 다시 켜고 preview rect의 화면 포함을 단언해, 캡처 드라이버 자체의 resize 누락도 막았다.

| 항목 | 최종 파일 (`D:/tmp/fb23_a_qa/`) | 이미지 검수 |
|---|---|---|
| A1 ko 전/후 | `before_a1_ko_2020x1246.png`, `after_a1_ko_2020x1246.png` | 폰트 확대, 텍스트 이탈·겹침 없음 |
| A1 ru 전/후 | `before_a1_ru_2020x1246.png`, `after_a1_ru_2020x1246.png` | 레일 라벨/값 열 분리, 설명/이름판 분리, 버튼 맞춤 |
| A1 모바일 | `after_a1_ko_mobile_900x1200.png` | 모바일 preview·정보·버튼·로스터 배치 정상 |
| A1 hover | `after_a1_ko_tooltip_hover.png` | 실제 hover 툴팁 표시, 확대 글자 컨테이너 안 유지 |
| A2 확대 | `after_a2_guardian_rail_760x750.png` | `1성` 어두운 채움·글자 유지, 파란 배지 외곽선 없음; 실전 원본 crop `(211,500,245,245)` |
| A3 전/후 | `before_a3_battle_2020x1246.png`, `after_a3_battle_2020x1246.png` | 상·하 구슬 및 초상 열 함께 이동, 벽 간격 증가 |
| A3 좁은 창 | `after_a3_battle_1456x1086.png` | 오른쪽 구슬 아틀라스·초상 기둥 안 유지 |
| A4 다음 줄 | `after_a4_outside_click_next_line_760x750.png` | 창 밖 클릭 후 실제 대화 두 번째 줄 표시 |

기준 전투/QA에서 발생하는 `floor1_identity`의 map_seed 부재, `smasher_void_phantom_writhe` preset 부재, `baekrin_mount_skill_pillar_renderer` 미등록, cold instantiate 및 ObjectDB 종료 경고는 범위 밖이다. 플레이어 초상과 NPC 초상은 기준 런타임의 기존 fallback을 사용한다. 이 검증은 FB23-A 범위이며 전체 nightly, 전체 게임 플레이, 성능 인과 측정의 완료를 의미하지 않는다.

### 접촉 경로

- 런타임: `scripts/ui/{character_select_screen,character_select_layout,character_live_preview}.gd`, `scripts/stages/common/lingpet_rail_card.gd`, `scripts/hud/stage1_pillar_ui_layout.gd`, `scripts/core/mobile_touch_controls.gd`, `scripts/tower_ascent/{tower_rpg_dialogue_state,tower_scripted_event_presentation_state,tower_taiji_elder_presentation_state,tower_campfire_presentation_state}.gd` (모두 `godot/` 아래).
- 테스트: `godot/tests/feedback23_a_{character_text,dialogue_pointer,pillar_and_badge}_smoke.gd`와 UID 3개, `godot/tests/backlog_ei2_dash_orb_state_atlas_smoke.gd`.
- 도구: `godot/tools/feedback23_a_visual_qa.gd`와 UID, `godot/tools/run_feedback23_a_visual_qa.ps1`.
- 목록/기록: `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1`, 본 보고서.
