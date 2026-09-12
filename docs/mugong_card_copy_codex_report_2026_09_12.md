# MC-A · MC-B · MC-C 후보 보고서 (2026-09-12)

구현과 증거 수집을 완료했다. **통합 수락은 RED / blocked**이다. 관련 기존 씰 3개가 MC-C 변경 전 소유 코드에서도 같은 오류로 실패한다. 신규 계약, 문구 회귀, 경고, headless load, 4장 Vulkan 캡처의 GREEN과 이 RED를 구분한다. 본 트리를 편집하거나 통합·푸시하지 않았다. 착지는 관제탑이다.

## 브랜치와 커밋

- 격리 트리: `D:/codex_tmp/bosspong_mugong_card_copy_20260912`
- 브랜치: `codex/mugong-card-copy-20260912`
- 재개 시 기준 HEAD: `81fcd0664aab9a1200f83defdabad9646fc1c096`
- 용량 확보 전 시도는 보류 상태로 끝났고, 재개 시 최신 tip에서 새 트리를 만들었다.
- 순서대로 3개 커밋만 쌓는다. 보고서·캡처·새 테스트·툴은 MC-C까지 모두 커밋한다.

| 배치 | 커밋 식별 |
|---|---|
| MC-A | `a50b8025a4aa0b2fc7a2150990c52af4c9677eff` |
| MC-B | `4b66a29a5e60873c2a1c91660989e402f968c73c` |
| MC-C | 이 보고서를 포함하는 브랜치 tip. 전체 SHA는 아래 최종 확정 영수증의 MC-C 항목이다. |

세 SHA의 최종 정본은 커밋 직후 기록하는 [commits.json](D:/codex_tmp/mc_evidence_20260912/commits.json)과 최종 회신이다. 자기 커밋의 SHA를 자기 내용에 삽입할 수 없으므로, 보고서 본문에는 MC-C를 보고서 포함 커밋으로 식별하고 외부 확정 영수증을 연결한다. 네 번째 커밋이나 amend는 사용하지 않는다.

## 구현 범위

**MC-A.** 정본 §2의 detail 96개를 그대로 옮겼다. 판정 대상 81개와 제외 15개를 fixture에 표시했다. fine_print는 표에 실제 문장이 있는 27개를 그대로 보존했고, 이 중 판정 대상은 24개다. 나머지 3개는 제외 항목 item_cooldown_mastery / common_training / common_expansion이다. 표의 rev2 주석과 경고 메모는 플레이어 문구에 넣지 않았다.

카드 설명 캐시는 detail만 소비한다. 강화 툴팁과 캐릭터 정보 툴팁은 기존 본문 뒤 빈 줄과 fine_print 전체가 들어갈 때만 추가한다. 초과 시 fine_print 전체를 생략하며, 실제 append 행 수와 draw 행 수를 검사한다. 캐릭터 정보의 기존 캐시는 두 필드를 구분해 전달한다. 비한국어에서는 fine_print를 제거한다. 삼재개문의 원본 `{chance}` 자리표시자를 유지했다.

기존 5개 문구 씰을 새 문구 존재와 옛 문구 부재 양쪽으로 수정했다. 기준 코드의 3성급과 달랐던 이전 5성급 기대값, 비한국어 요약문 폴백 기대값, conversion flag 설정 순서를 맞췄다. MC-A에서 게임 수치는 바꾸지 않았다.

**MC-B.** 시작·보상 무공 카드의 hover를 기존 `_draw_perk_status_tooltip`에 연결했다. 별도 툴팁 드로어를 만들지 않았다. 전 성급과 제공 성급 이후 필요한 overflow를 기존 생성기로 만들고 제공 성급만 강조한다. 비성급 카드는 왼쪽 패널만 표시한다. 초식·합일·새로고침·골드·불씨·흡수/소비된 카드는 제외한다.

초식 S5의 좌·우·상·하 순서, clamp, 비중첩 계산은 `tower_card_tooltip_layout.gd`로 옮겨 두 소비자가 공유한다. 트리 안에서는 실제 viewport 크기를 우선한다. 2020×1246에서 81개 항목과 세 hover 위치를 검사했다. 새로고침을 포함한 제외 항목은 빈 상태가 정답이다. 실제 그리기 후에도 이전 hover 상태가 남지 않는지 검사했다.

**MC-C.** 카탈로그의 3성급 수치 줄과 overflow 템플릿에서 운기장막·능공허도·폭발 범위를 동기화했다. 호환 ID, `laser_chance`, `explosion_range_pct`, 저장 키, 리소스 경로와 Stage 6 레이저는 유지했다. 취금결의 접촉 금화 lane은 40/80/150%, 이후 +70%다. 기준 카탈로그는 수치 줄을 정적으로 보유하므로 해당 3줄도 동기화했다. 6개 비한국어 기존 요약문의 15/30/45만 40/80/150으로 교체했다.

기준 커밋에는 `runtime_perk_stat_text.gd`, `runtime_perk_localization.gd`가 없다. 본 트리의 미추적 구현을 가져오지 않았다. 현행 LanguageSettings 요약문 폴백에서 7로케일 × 4무공 × 5성급, 140개 행의 한국어 누출 부재와 취금결 수치를 검사했다. [로케일 스냅샷](qa_evidence/mugong_card_copy_20260912/locale_snapshot.json)을 남겼다.

`viper_jetpack_tutorial_hint.gd`의 노출 문장은 이미 “체공”이고, `viper_input_reader.gd`의 “제트팩”은 주석에만 있다. 요청한 치환 대상 노출 문자열이 없어 새 안내문을 만들지 않았다. 입력 관련 3개 씰은 원문 상태에서 통과했다.

새 씰 4개는 CI와 pre-push 리터럴 목록에 각각 한 번만 등록했다. 실패 중인 기존 씰을 목록에서 제거하지 않았다.

## 게이트 결과

아래 파일명은 모두 [gates 폴더](qa_evidence/mugong_card_copy_20260912/gates/) 아래에 보존했다. 각 receipt에는 정확한 테스트/경로 목록, wrapper exit, 실행 당시 HEAD와 transcript 경로가 있다.

커밋한 로그 사본은 PowerShell이 붙인 후행 공백만 제거한 읽기용 사본이다. 원본 바이트는 외부 증거 폴더에 보존했다. 로그 사본의 공백 때문에 발생한 최초 staged diff check RED는 이 정규화 후 재검사해 통과했다.

| 게이트 | 실제 결과 | 증거 파일 |
|---|---|---|
| MC-A 신규 2개 | exit 0, PASS 2 / FAIL 0, SCRIPT ERROR 0 | `A_new_initial_14480_20260912024747856.*` |
| MC-A 기존 관련 6개 | 최초 3/3, 기대값 수정 후 실패했던 3개 모두 exit 0. 최종 재검사에도 포함 | `A_related_43164_20260912024909534.*`, `A_related_corrected_63508_20260912025237692.*` |
| MC-A 옛 문구 사본 | **의도한 RED**, exit 1, 옛 문구/정본/이름 반복 단언 검출 | `A_old_copy_reverse_45956_20260912024909526.*` |
| MC-A 경고 / load | 접촉 13개 및 수정 3개 경고 0, load exit 0 | `A_warnings_58712_20260912024910684.*`, `A_corrected_warnings_14884_20260912025308885.*`, `A_load_9348_20260912025609844.*` |
| MC-B 최종 관련 3개 | exit 0, PASS 3 / FAIL 0, All Godot smoke tests passed., SCRIPT ERROR 0 | `B_final_63100_20260912030927392.*` |
| MC-B 경고 / load | 접촉 4개 경고 0, load exit 0 | `B_final_warnings_50548_20260912030916791.*`, `B_final_load_9348_20260912031003839.*` |
| MC-C 최초 관련 10개 | **exit 1**, PASS 6 / FAIL 4. 새 테스트의 level-zero-first 기대 오류 1개는 수정, 기존 3개 RED는 아래 분리 | `C_focused_50820_20260912031418721.*` |
| MC-C 새 계약 수정 후 | exit 0, 실제 지도 지급 0~5성급, 무소유/0개/다른 통화 부정 레그, 7로케일 통과 | `C_corrected_59168_20260912032034320.*` |
| MC-C 옛 값 사본 | **의도한 RED**, exit 1, 1~5성급 실제 지급/bonus 단언 10개 검출, SCRIPT ERROR 0 | `C_reverse_corrected_42368_20260912032034320.*` |
| MC-C 부모 소유 코드 재현 | **기준 RED**, exit 1, PASS 0 / FAIL 3. 후보와 오류 28개 순서까지 동일 | `C_parent_owner_replay_38152_20260912031848545.*`, `C_parent_comparison.json` |
| 최종 문구·툴팁·수치 회귀 12개 | **exit 0, PASS 12 / FAIL 0**, All Godot smoke tests passed., SCRIPT ERROR 0 | `final_copy_terms_regression_66508_20260912032456688.*` |
| 최종 C 경고 / load | **접촉 9개 경고 0**, load exit 0, graceful shutdown 종단선 확인 | `C_final_warnings_39320_20260912032456688.*`, `C_final_load_64168_20260912032456688.*` |
| Vulkan 4장 | engine exit 0 / wrapper exit 0 / serious errors 0 / SCRIPT ERROR 0, ObjectDB leak 없음 | `C_vulkan_56368_20260912032310192.transcript.log` |
| harness / diff | A·B·C harness exit 0, agent harness verification: ok. 배치별 git diff --check 통과 | `A_harness.log`, `B_harness.log`, `C_harness.log` |

S2는 7로케일 1,505개 표본에서 현재 캐시의 discarded=0, overflow=0, floor_font=0이다. 로그의 “S2 baseline audit”는 이전 고정 줄 예산을 비교하는 반증이며 현재 카드 실패가 아니다. 사독귀일·혈영참·철포결을 포함한 새 본문을 검사했고 첫 캡처에서도 확인했다.

초기 MC-B 실행 한 번은 res://tests/ 접두사 누락으로 파일을 못 찾았다. 다음 실행의 새로고침 기대 오류도 수정 후 통과했다. 최초 MC-C 새 테스트는 순수 lane 조회의 기존 level-zero-first 규칙을 놓쳤다. 실제 runtime 무소유 효과 0을 유지하면서 lane lookup 기대만 수정했다. 이 실행들은 삭제하거나 GREEN으로 바꾸지 않았다.

전용 검증 래퍼는 표준 래퍼를 사용한다. 기준 guard가 같은 project 경로의 게임만 감지하여 초기 격리 실행의 우선순위 증명은 부족했다. B 최종부터 caller BelowNormal을 무조건 확인하고 finally에서 복구했다. 최종 headless 실제 엔진의 BelowNormal도 확인했다. 창 모드 엔진은 console launcher와 달리 우선순위가 바뀌어, 최종 캡처는 실제 엔진을 직접 시작하고 ready/priority 영수증을 교환한 뒤 100ms마다 BelowNormal을 확인했다. 최종 증거에 초기 실행의 우선순위 보장을 소급해 주장하지 않는다.

## 2020×1246 Vulkan 캡처

실제 창 / Vulkan Forward Mobile / NVIDIA GeForce RTX 5070. 생산 레이아웃과 생산 렌더러에 결정적인 카드·보유 상태를 공급한 QA fixture다. 라이브 전투 완주나 성능 실측으로 취급하지 않는다. 네 PNG를 직접 열어 문구, 줄 배치와 fine_print를 확인했다. [캡처 영수증](qa_evidence/mugong_card_copy_20260912/capture_receipt.json)에 크기, 카드 rect, 마우스 좌표, 실제 draw 행 수와 엔진 PID 62820의 BelowNormal 증명이 있다.

| 캡처 | 확인 내용 |
|---|---|
| [01 시작 카드](qa_evidence/mugong_card_copy_20260912/01_start_cards.png) | 사독귀일·혈영참 비급·철포결 새 본문. 카드 면에는 fine_print 없음 |
| [02 승리 보상 카드](qa_evidence/mugong_card_copy_20260912/02_victory_reward_cards.png) | rev2 환보결과 취금결, 운기장막, 취금결 2성급 접촉 +80% |
| [03 보상 무공 hover](qa_evidence/mugong_card_copy_20260912/03_reward_mugong_tooltip.png) | 환보결 본문 2행 + 빈 줄 1행 + fine_print 1행 = 실제 draw 4행. 1성·2성·극성 모두 표시, 제공 2성 강조. 세 카드와 비중첩 |
| [04 강화 띠 hover](qa_evidence/mugong_card_copy_20260912/04_upgrade_band_fine_print.png) | 기존 강화 띠 입력 경로. 본문 2행 + 빈 줄 1행 + fine_print 2행 = 실제 draw 5행 |

최종 Vulkan 로그에는 드라이버 manifest 조회와 RGB8→RGBA8 변환 경고가 있다. GDScript 경고/오류나 캡처 실패로 분류하지 않는다. 초기 전체 아이콘 prewarm의 stale-loading/ObjectDB 경고는 필요한 아이콘만 사전 준비하도록 QA를 수정한 최종 실행에서 없어졌다. 초기 캡처와 로그도 외부 증거 폴더에 보존했다.

## blocked / unverified

**blocked (통합 수락 RED).**

1. `runtime_perk_progression_equivalence_smoke`: 기존 knee_pads/knee_charge_pct 기대 18/41/70 및 overflow와 현행 50/100/170, +35의 불일치.
2. `gold_digger_port_smoke`: 기존 아이템의 일반 타격 게이지 기대 187 실패. 자체 “ok”와 engine exit 0 뒤 ERROR를 표준 래퍼가 검출해 wrapper exit 1이다.
3. `perk_polish_amplify_smoke`: 기존 증폭 대상 개수와 100% 확률 상한 표시 계약 실패.

재현은 격리 트리에서 MC-C의 catalog 수치·overflow·progression과 progression 씰을 MC-B 부모 상태로 임시 되돌려 실행했다. 네 경로가 부모와 같음을 diff exit 0으로 확인했다. 개광결 검사에는 MC-A 새 문구 기대만 유지했다. 세 실패의 ERROR 28개가 후보와 동일했다. 실행 뒤 MC-C 헝크를 전부 복구하고 최종 회귀/load를 통과시켰다. unrelated 수치나 동작을 바꿔 이 RED를 숨기지 않았다.

**unverified / 범위 밖.**

- 전체 nightly 및 전체 warning scan 수락은 미검증이다. 캐시 준비용 에디터의 전체 스캔은 기존 `lingpet_mokrin_transform_registration_smoke`의 누락 static method와 `smasher_void_phantom_smoke`의 누락 상수에서 SCRIPT ERROR 6개를 냈다. 에디터 exit 0만으로 전체 GREEN을 주장하지 않는다. 해당 파일은 변경하지 않았다.
- 6개 비한국어의 새 용어 절별 번역은 이 기준 코드에 해당 번역 모듈이 없어 검증할 수 없다. 현행 요약문 폴백과 한국어 누출 부재, 취금결 수치 동기화만 검증했다.
- 작은 창, 다른 GPU/플랫폼, 모든 카드의 수동 시각 승인, 라이브 전투/성능, 관제탑 통합 후 수락은 미검증이다. 81개 구조 검사는 2020×1246 범위다.
- 본 트리 동시 작업의 전체 dirty diff가 불변이라고 주장하지 않는다. 이 작업의 편집·스테이징·커밋 대상은 격리 트리뿐이다.

## 보존과 인계

80GiB reserve와 16GiB planned cache를 선언해 worktree를 만들었다. 소스와 import 설정 hash가 맞는 2,528개만 donor 캐시에서 복사했고 불일치 35개는 격리 에디터가 처리했다. headless import는 실행하지 않았다. 사용자 게임/에디터나 다른 세션 프로세스는 종료하지 않았다. 전체 원본 증거와 cache receipts는 `D:/codex_tmp/mc_evidence_20260912`에 있다.

격리 에디터가 만든 범위 밖 sidecar 217개는 SHA-256을 확인해 외부 archive로 옮겨 보존했다. 자동 변경된 기존 import UID 2개는 원래 헝크로 복구했다. 이 부수 파일과 .godot 캐시는 커밋하지 않았다.

커밋 후 브랜치와 worktree를 review_pending으로 보존한다. 통합·푸시 없이 SHA를 보고하고 관제탑 지시를 기다린다.

## 착지 메모 (관제탑, 2026-09-12)

- 본 트리 착지 `fd89ea1da`(3-way 72파일, HEAD 기준 충돌 0, 증거 `*.log` 32건 제외) + 정정
  `814b826cd`(프로브 뒤 착지된 2956f0df7 렌더러 변경을 후보 blob 이 덮어 복원). 미푸시.
- 표 대조: 후보 카탈로그 detail 96건·fine_print 27건이 정본 표 §2 와 글자 그대로 일치, 옛 용어 0.
- 워킹 트리: 다른 세션 WIP 9파일은 WIP 위에 후보 헝크만 얹음(원장·아키텍처는 Edit 로 절 삽입).
  분류기가 `checkout-index` 다경로를 막아 사용자가 Git Bash 로 물질화 스크립트를 실행했다.
- 본 트리 게이트(WIP 포함 워킹): 씰 11/13 PASS, 접촉 16 스크립트 경고 0, headless load 통과.
  실패 2건 `mugong_card_terms_tuning_smoke`·`common_mugong_dash_rebrand_smoke` 은 **워킹 트리
  전용**이다. 둘 다 "비한국어는 요약문 폴백" 전제(위 §MC-C)로 쓰였는데, 본 트리에만 있는 미추적
  `runtime_perk_localization.gd` 절 번역기(다국어 강화 WIP)가 성급별 정확 번역을 내놓아
  "40%·80%·150% 동시 포함"·리터럴 요약문 단언이 깨진다. HEAD 는 격리 12/12 와 같은 상태이며
  81fcd0664 이후 HEAD 델타는 `hud.top_bar.tooltip.*` 문자열뿐이다. 그 WIP 를 착지하는 세션이
  두 씰의 비한국어 기대값을 정확 번역 기준으로 갱신해야 한다.
- 기준선 RED 3(`runtime_perk_progression_equivalence`·`gold_digger_port`·`perk_polish_amplify`)은
  본 트리에서도 같은 오류로 재현(knee_pads 50/100/170 등). 후보와 무관, 별건.
