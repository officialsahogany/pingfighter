# 배치 D rev1 — 산적 이벤트 격리 후보 보고서

2026-09-09. 요청: `docs/tower_sanjeok_event_rev1_codex_handoff.md`.

산적 이벤트, 반응 배열, 보스 불씨 3 배선을 구현했습니다. 필수 Godot 검증과
네 장면의 Vulkan 캡처는 통과했습니다. 본 트리에는 통합하거나 푸시하지 않았습니다.
추가 하네스 검사는 기준 커밋의 기존 결손 3건으로 실패했으며 아래에 분리했습니다.

- 기준: `d96b0415b4340b78f871e98803290fa94fd27658`.
- 작업 트리: `D:/codex_tmp/bosspong_sanjeok_d96b041`.
- 브랜치: `codex/d-sanjeok-event-rev1-20260909`.
- 커밋 1: `5d3398494682800a147a25aefe1bb19297ea4e00` — 반응 배열.
- 커밋 2: `640d1cf15ea937076b170f27514849170cba51be` — 산적 등록, 번역, 시각 QA.
- 커밋 3: 이 보고서를 포함한 브랜치 HEAD — 불씨 배선 및 최종 증거.
  정확한 tip은 최종 응답과 `git rev-parse codex/d-sanjeok-event-rev1-20260909`로 확인합니다.
- 상태: 격리 후보 검토 대기. 항목별 커밋이며 미커밋 구현 후보로 남기지 않습니다.

**구현 및 호환성**

`reply_key`, `fail_key`, `combat.victory_reply_key`, `combat.defeat_reply_key`는
`String | Dictionary | Array[String | Dictionary]`입니다. 배열은 비어 있으면 안 되며
중첩 배열, 결손 `text_key`, 미지 필드, null/정수 원소는 거부합니다.
단일 문자열/딕셔너리는 기존 형태대로 지역화합니다. 카탈로그 입력·반환·액션 payload의
배열은 깊게 복사됩니다. 테스트 전용 태극 노인 기술자를 사용해 네 채널의 세 자료형,
중간 문답, 최종 선택, 비용 실패, 승리·패배를 검증했습니다(160개 확인).
이 기술자는 생산에 등록하지 않았습니다.

기존 구현은 문답 반응과 최종 거래 반응 모두 `lines[0]`을 상태줄로 사용했습니다.
현재는 `lines.back()`을 사용하므로 지불 반응의 마지막 독백이 `message`입니다.
비용 실패 배열도 공용 타이핑 경로에 들어간 뒤 선택 단계로 돌아옵니다.
금화 부족 문구는 거래 결과의 `required=1000 / shortfall=1`로 기존 문자열을 채웁니다.
화자·스타일·포즈는 기존 정규화와 30cps, 첫 클릭 타이핑 완료/다음 클릭 줄 진행을 사용합니다.

빈 `final_question_key`는 기존 스키마에서 `descriptor_empty_final_question`으로
거부됩니다. 이를 완화하지 않고 `tower_ascent.node_modal.status.ready`의 기존 시스템
문구 **“할 일을 고르거나 업무를 마치세요.”**를 재사용했습니다. 새 질문 대사는 없습니다.

불씨는 `tower_event_encounter_catalog.gd`의 필수 다섯 번째 키 `boss_ember`에서
정수 1 이상으로 검증하며 산적은 3입니다. `configure_ember_battle()`은 상속된
공개 facade의 `get_event_combat_encounter()`를 `call`로 한 번 조회합니다.
활성 조우가 있으면 그 값, 없으면 기존 `TowerAscentTuning.ember_for_node(node)`를 씁니다.
별도 id 조회나 저장 키는 추가하지 않았습니다.
`ember_for_node`와 `seed_node_embers`, `tower_ascent_flow_renderer.gd`는 기준과 동일합니다.

**원문 전사 대조표**

키 접두사는 모두 `tower_ascent.node_modal.sanjeok.`입니다.
다음 한국어 문자열을 테스트의 독립 리터럴과 비교했습니다.

| 키 뒷부분 | 한국어 원문 |
|---|---|
| `title` | 산적 |
| `description` | 숲길을 막아선 자가 있습니다. |
| `unknown` | ??? |
| `intro_1` | 어이 |
| `intro_2` | 숲속 멀리서 숲속 멀리서 호랑이가죽으로 된 거적대기를 입은 험상궂게 생긴 녀석이 다가온다 |
| `intro_3` | 어이 형씨 좋게 협조하면 그냥 보내줄께 |
| `intro_4` | 다 먹고살자고 하는건데 서로 상부상조하자고~ |
| `pay` | 1000금화를 건내준다 |
| `fight` | 산적과 맞서 싸운다 |
| `pay_reply_1` | 역시 대화가 통하는 녀석이잖아~! |
| `pay_reply_2` | 무사히 살려는 줄께 ~ 지나가봐 |
| `pay_reply_3` | 산적이 흡족한 웃음을 지으며 가던길을 갔다 |
| `fight_reply` | 그 표정은 뭐야? 네놈이 실성했구나 ! |
| `victory` | 잠깐만 .. 살려줘!! 그만해 |
| `defeat` | 그러니까 왜 까불어? |

`description`의 **“숲길을 막아선 자가 있습니다.”**만 관제탑이 제안한 시스템
설명입니다. 인트로의 “숲속 멀리서” 중복, “건내준다”, “보내줄께”,
“무사히 살려는 줄께 ~ 지나가봐”, “실성했구나 !”, “잠깐만 ..”을 그대로 보존했습니다.
한국어 외 영어·중국어·일본어·스페인어·브라질 포르투갈어·러시아어 표에
15개 키를 각각 명시했습니다. 누락/한국어 폴백 없이 완비됐으며 번역 자연스러움은
작성자 검토 범위이고 외부 원어민 검수는 진행하지 않았습니다.

**10개 수용 레그 전후**

“정적”으로 적힌 전 상태는 기준 소스 검사이며 실행 PASS를 뜻하지 않습니다.

| # | 레그 | 전 상태/반증 | 후 상태 |
|---|---|---|---|
| 1 | 반응 배열·호환성 | 배열 검증 제거 시 wrapper exit 1, shape 2 거부 | 세 형태·네 채널, 깊은 복사, 줄 진행·복원 PASS |
| 2 | 인트로 4줄 | 정적: 생산 descriptor 0개, 미등록 | ??? 그림자 → 명패 없는 회색 독백 → 산적 공개, 네 줄 PASS |
| 3 | 지불/부족/소진 | 정적: 해당 선택지 없음 | 1000금화 1회 차감, spend cue, 3줄 순서·마지막 상태줄; 999금화 거부·차감 0, 복원 후 소진 PASS |
| 4 | 전투 왕복 | 정적: 조우 등록만 존재 | 생산 선택→entry_pending→stage=1/podo 전이; 승리·패배 원문, 층·행·경로 보존, 보상 1회 PASS |
| 5 | 보스 불씨 3 | 실행 RED: 층별 2/3/4/5, 복원 2 | 1~12층 및 진입 대기/전투 중 복원 모두 3; 보유 플레이어 불씨 5 유지 PASS |
| 6 | 소진 후 반복 | 정적: rest 단독 | rest/sanjeok 정확한 폴백 집합 및 두 이벤트 실제 추첨 PASS |
| 7 | 저장·확장 표면 | 기존 31/5/4/4, 각 확장 표면 1 | 재진입31/연출5/타자4/정규화줄4; allowlist/renderer dispatch/reentry state 각각1 PASS |
| 8 | 로케일 | 정적: 산적 대사 키 없음 | 15키×7로케일 명시, 전체 Tower 지역화 1547개 출력 PASS |
| 9 | 실창 캡처 | 산적 캡처 없음 | 아래 4종, 760×750 Vulkan PASS; 기존 공용 12캡처도 PASS |
| 10 | 게이트·락스텝 | 시작 451, 허용 누락7 | 필수 smoke/load/warning/diff PASS, 종료454, 허용 누락7 유지; 별도 하네스는 기준 결손3 RED |

일반 노드 역방향은 실제 생성 맵의 보스/전투 노드 18개(목표값 6종)와
관문 기본값 1~12층의 `3,3,4,4,4,5,5,5,6,6,6,6`을 검증했습니다.
이벤트 테스트는 실제 산적 전투에 진입한 뒤 현재 질문 노드의 층 메타데이터를
1~12로 바꿔 동일 배선의 층 독립성을 검사했습니다. 12개 층을 각각 플레이한 증거는 아닙니다.
저장 검증은 생산 flow의 진입 대기와 전투 중 스냅샷을 새 flow로 복원했습니다.

**불씨 배선 제거 역패치 원문**

신규 조우 스키마를 유지한 채 economy의 조회/분기만 이전 한 줄로 되돌려 실행했습니다.
그 뒤 정확한 배선을 복원하고 다시 PASS를 확인했습니다.
[전체 역패치 로그](tower_sanjeok_event_rev1_evidence/ember_reverse_removed_wiring.txt):

```text
tower_sanjeok_ember_event: floor=1 actual=2 expected=3 node_fallback=2 player=5
tower_sanjeok_ember_event: floor=6 actual=4 expected=3 node_fallback=4 player=5
tower_sanjeok_ember_event: floor=12 actual=5 expected=3 node_fallback=5 player=5
ERROR: event floor=1 boss ember expected=3 actual=2
ERROR: restored encounter boss ember expected=3 actual=2
Smoke summary: PASS=0 FAIL=1 TOTAL=1
Godot smoke suite failed: 1 of 1 tests failed
```

래퍼 exit **1**. [복원 후 로그](tower_sanjeok_event_rev1_evidence/final_restored_smokes.txt)는
exit **0**, `Smoke summary: PASS=4 FAIL=0 TOTAL=4`,
마지막 터미널 라인 `All Godot smoke tests passed.`입니다.
일반 노드 역방향은 배선 제거 중에도 통과하므로 해당 실패를 일반 불씨 회귀와 구분합니다.

**760×750 Vulkan 캡처**

- [1줄: ??? + 그림자](tower_sanjeok_event_rev1_evidence/sanjeok_shadow.png)
- [2줄: 회색 독백 + 명패 숨김](tower_sanjeok_event_rev1_evidence/sanjeok_monologue.png)
- [3줄: 공용 초상 공개 + 산적](tower_sanjeok_event_rev1_evidence/sanjeok_revealed.png)
- [지불 반응 중 금화 연출](tower_sanjeok_event_rev1_evidence/sanjeok_pay_currency.png)

네 파일을 직접 열어 확인했습니다. [캡처 로그](tower_sanjeok_event_rev1_evidence/sanjeok_vulkan.txt):
그림자 픽셀 21629, 그림자 얼굴색/머리색/공용 fallback 얼굴색 0,
회색 대사 픽셀 4278, 공개 변화 55792픽셀, 재화 연출 변화 4025픽셀, 잔액 0.
공용 생산 catalog→node→modal→renderer 및 지불 결과의 cue→기존 currency host 경로입니다.
캡처는 실제 Vulkan 창을 띄운 QA의 SubViewport 픽셀이며 전투 GPU 성능 측정은 아닙니다.

**래퍼 결과와 종료 문구**

모든 Godot 실행은 기존 래퍼의 `-AllowDuringPlay`, 별도 로그, BelowNormal에서
수행했습니다. 사용자 에디터/게임은 종료하지 않았습니다.
로그의 터미널 줄바꿈은 보존하고 저장용 사본의 행 끝 공백만 제거했습니다.
이 표에는 종료 문구를 한 줄로 표기합니다. 무가공 로그는
`D:/codex_tmp/sanjeok_rev1_evidence_d96b041`에도 보존했습니다.

| 검사 | 실제 래퍼 exit | 마지막 결과 문구 |
|---|---:|---|
| [반응 배열 및 단일 대사 2개](tower_sanjeok_event_rev1_evidence/commit1_smokes.txt) | 0 | `All Godot smoke tests passed.` |
| [산적 및 기존 등록 검증 4개](tower_sanjeok_event_rev1_evidence/commit2_smokes.txt) | 0 | `All Godot smoke tests passed.` |
| [공용 회귀 7개](tower_sanjeok_event_rev1_evidence/shared_regressions.txt) | 0 | `All Godot smoke tests passed.` |
| [역패치 복원 후 4개](tower_sanjeok_event_rev1_evidence/final_restored_smokes.txt) | 0 | `All Godot smoke tests passed.` |
| [반응 배열 제거 반증](tower_sanjeok_event_rev1_evidence/reply_array_reverse_guarded.txt) | 1 | `Godot smoke suite failed: 1 of 1 tests failed` |
| [불씨 배선 제거 반증](tower_sanjeok_event_rev1_evidence/ember_reverse_removed_wiring.txt) | 1 | `Godot smoke suite failed: 1 of 1 tests failed` |
| [헤드리스 로드](tower_sanjeok_event_rev1_evidence/headless_load.txt) | 0 | `Godot headless load check passed.` |
| [접촉 GDScript 18개 워닝](tower_sanjeok_event_rev1_evidence/warnings.txt) | 0 | `Godot warning scan passed with no GDScript warnings.` |
| [산적 실창 4종](tower_sanjeok_event_rev1_evidence/sanjeok_vulkan.txt) | 0 | `Tower sanjeok Vulkan visual QA passed.` |
| [공용 실창 12종](tower_sanjeok_event_rev1_evidence/shared_vulkan.txt) | 0 | `Tower scripted-event Vulkan visual QA passed.` |
| `git diff --check` 및 staged diff check | 0 | 출력 없음 |
| [추가 하네스 검사](tower_sanjeok_event_rev1_evidence/harness.txt) | 1 | `Agent harness verification failed with 3 issue(s)` |

헤드리스 로드는 `[ApplicationQuitCoordinator] graceful headless shutdown complete`도
확인했습니다. 서로 다른 focused smoke 15개를 실행했고 모두 최종 PASS입니다.
이번 검증은 nightly 전체 완료 증거가 아니며 전체 워닝 스캔도 수행하지 않았습니다.

**시작·종료 락스텝**

[시작](tower_sanjeok_event_rev1_evidence/inventory_start.txt):
`tests=451 missing=7 allowed=7 new=0 stale=0 errors=0`.

[최종 코드의 staged tree](tower_sanjeok_event_rev1_evidence/inventory_final.txt):
`tests=454 missing=7 allowed=7 new=0 stale=0 errors=0`.

두 검사 모두 exit 0, 마지막 문구는
`Focused smoke inventory: ok tree=... tests=451/454 missing=7 allowed=7 new=0 stale=0`.
실제 tree hash가 포함된 줄은 각각의 첨부 로그에 있습니다.
신규 세 smoke는 CI와 pre-push 양쪽에 같은 커밋으로 등록했습니다.
기존 허용 누락 7건은 수정하지 않았습니다.

**범위 밖 관찰과 판정**

- 고정: 요청한 반응 배열, 원문·번역, 산적 등록·경제·전투 연결, 불씨 3,
  저장 키 불변 및 필수 Godot 검증.
- 보류: 본 트리 통합/푸시, 산적 전용 초상과 산속 전투 배경. 현재 전투는 stage 1
  기본 배경이고 모달은 지정한 밤 숲 절차 팔레트입니다.
- 추가 하네스 RED(이번 기능 게이트와 별개): 기준 커밋에는
  `tools/clear_verified_godot_cache.ps1`,
  `tools/remove_completed_agent_worktree.ps1`가 없고,
  `docs/agent_operating_posture.md`에 저장 수명 문서 연결이 없습니다.
  `git ls-tree`와 기준 파일 확인으로 기존 상태임을 확인했습니다.
  해당 하네스/운영 지침 파일은 이번에 수정하지 않았습니다.
  스킬 미러는 canonical에서 생성했고 64개 일치 검증은 통과했습니다.
- 추가 시각 결함: 공개된 공용 절차 초상에 두 인물 형상이 겹쳐 보입니다.
  기존 공용 QA에서도 같은 모습이며 renderer 소스는 기준과 동일합니다.
  지시된 범위 밖 결함이므로 수정하지 않았습니다.
- 미검증: 실제 전투의 GPU 성능, 전용 산적 아트, 외부 원어민 감수,
  전체 nightly 및 전역 워닝 스캔.

신규 워크트리 PreviewCreate는 source와 계획 캐시를 합산해
`estimated=65523784090 / remaining=136827659878 / reserve=85899345920 / Allowed=true`였습니다.
캐시는 에디터가 사용하는 원본을 읽기만 하고 source/.import 해시가 같은 것만 독립 복사했습니다
(2379 import 중 2331 일치, 2612 산출물, 12142356492바이트). 전체 캐시 공유나
헤드리스 import는 하지 않았습니다. 생성 시 기존 LFS 포인터 정책 경고 366개가 있었지만
그 자산은 수정/스테이징하지 않았고 이번 로드·렌더 검증은 통과했습니다.
