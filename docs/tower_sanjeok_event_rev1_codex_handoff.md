# 지시문 배치 D rev1 — [P1] 「산적 노드」 착지 (반응 배열 + 원문 전사 + 불씨 3 배선)

- 발행: 관제탑 2026-09-09. 기준 HEAD `ba6dfa619` 이후 최신 HEAD.
  락스텝은 **작업 시작 시점에 직접 재측정하라**(발행 시점 451).
- 격리 워크트리: `D:\codex_tmp\bosspong_sanjeok_<HEAD7>`
  (브랜치 `codex/d-sanjeok-event-rev1-20260909`).
- 금지: 본 트리 편집·통합·푸시. 사용자 실창·에디터 종료 금지.
- 격리 브랜치에 **항목별 커밋**. 미커밋 후보로 두지 마라.

## rev1 재발행 사유

구 지시문(`tower_sanjeok_event_codex_handoff.md`)은 기준 HEAD `7280644bd` 였다.
그 뒤 리포가 크게 움직였고 **전제 세 가지가 바뀌었다.**

1. **「옛 제관」 descriptor 가 제거됐다**(9/7). 현재
   `tower_scripted_event_catalog.gd` 의 descriptor 는 **0개**이고
   `EVENT_REGISTRY` 는 `rest` / `taiji_elder` 2종이다. 구 지시문의 "옛 제관 무수정"
   조항은 무의미하다. 하위 호환 대상은 **문자열 방식 자체**이며, 저작 문서가 적은
   대로 태극 노인 번역을 재사용하는 테스트 전용 기술자로 검증한다.
2. **반응 배열 확장이 미착지다.** 구 후보 `2b2829f55` 는 객체로 남아 있으나 HEAD
   조상이 아니다. `_validate_dialogue_line`(`:367`)은 여전히 String | Dictionary 만
   받는다. **이번 배치에서 다시 구현한다.** 구 커밋을 참고해도 되지만 그대로 얹지 말고
   현재 HEAD 기준으로 재작성·재검증하라.
3. **사용자가 불씨 수치를 지정했다 — 「산적의 불씨: 3개」.** 이것은 구 지시문에 없던
   요구이며 **현재 배선으로는 표현되지 않는다.** §3 이 그 공백과 처방이다.

인프라는 살아 있다. `EFFECT_KEYS` 에 `combat`,
`PORTRAIT_POSES = ["neutral","closed_sleeve","sleeve_raised","shadow"]`,
`DIALOGUE_LINE_STYLES = ["normal","monologue"]`, 조우 등록부의 `sanjeok`
(`stage=1 / variant="podo"`, 표시명 7로케일 완비)이 모두 그대로다.

## 이 배치의 성격 — 전사이지 창작이 아니다

대사·선택지·흐름·수치는 사용자 소유다. §4 의 원문을 **한 글자도 고치거나 보태지 마라.**
맞춤법·띄어쓰기·물결표·느낌표·마침표 두 개까지 원문 그대로다.
7개 로케일 **번역은 허용**한다(창작이 아니다). 한국어 원문의 반말·건달투를 유지하라.

**대사·서사를 새로 짓지 마라.** 기획 밖 서사 자율 생성은 이 리포의 확정 금지 사항이다
(2026-09-05 사고로 「옛 제관」이 9/7 제거됐다). 원문에 없는 문장이 필요하면
**짓지 말고 보고하라.**

## 1. 반응 대사 다중 줄 (커밋 1)

`scripts/tower_ascent/tower_ascent_scripted_event_node.gd` 가 반응 대사를
`_localized_lines([option.get("reply_key", "")])` 로 **키 하나만** 감싼다.
건의서 선택지 1 의 반응은 **3줄**(산적 2줄 + 독백 1줄)이라 표현이 안 된다.

1. `reply_key` / `fail_key` / `combat.victory_reply_key` / `combat.defeat_reply_key`
   가 **String | Dictionary | Array[String|Dictionary]** 를 받게 넓혀라.
   배열 원소는 기존 줄 기술자(`text_key / speaker_key / style / portrait_pose`)와 같다.
2. **하위 호환 필수.** 기존 문자열·딕셔너리 단일 값이 그대로 동작해야 한다.
   현재 생산 descriptor 가 0개이므로, 검증은 **태극 노인 번역을 재사용하는 테스트 전용
   기술자**로 한다(저작 문서 `1-A` 절의 현행 관례). 생산 등록으로 통과시키지 마라.
3. 다중 줄 반응은 인트로와 같은 **타이핑·클릭 진행** 규약으로 한 줄씩 나온다.
   `message`(상태줄)는 **마지막 줄** 텍스트로 둔다. 3줄 반응에서 독백이 상태줄이 되는
   것이 의도다. 현행이 첫 줄을 쓰는지 확인하고 바꾼 근거를 보고하라.
4. 배열은 **깊은 복사**로 넘겨 원본 카탈로그가 오염되지 않게 하라.
5. **저장 키를 늘리지 마라.** 반응 진행 중 저장·복원은 기존 `dialogue_lines` 스냅샷
   경로를 재사용한다(재진입 31 / 연출 5 / 타자 4 / 정규화 줄 4 유지).

## 2. 산적 descriptor (커밋 2)

### 2-A. 등록

- `EVENT_REGISTRY` 에
  `"sanjeok": {"modal_kind": "scripted_event", "repeat_when_exhausted": true}`.
  **`true` 근거:** 산적은 같은 런에서 또 만나도 말이 되고, 현재 반복 가능 이벤트가
  `rest` 하나뿐이라 소진 후 `?` 가 전부 모닥불로 붕괴하는 것을 완화한다.
  기존 `min_floor / max_floor / weight` 예약 키는 다른 항목과 같은 형태로 채운다.
- `tower_noncombat_node_background_catalog.gd` 에 `"sanjeok"` 을 **절차 폴백만**으로
  등록한다(현재 미등록 확인). 비트맵 경로를 예약하지 마라(GRT-004).
- `background_kind: "sanjeok"`. 배경 팔레트는 **밤 숲** 기준:
  `backdrop_top` `#0b1a14`, `backdrop_bottom` `#14251b`, `backdrop_accent` `#8fa38a`.
  ADD 발광 금지.
- `phases` 는 **빈 배열**. 인트로 직후 최종 선택으로 직행한다.

### 2-B. 인트로 4줄

| # | 화자 | 스타일 | 포즈 | 원문 |
|---|---|---|---|---|
| 1 | `???` | normal | `shadow` | `어이` |
| 2 | (없음) | `monologue` | (유지) | `숲속 멀리서 숲속 멀리서 호랑이가죽으로 된 거적대기를 입은 험상궂게 생긴 녀석이 다가온다` |
| 3 | `산적` | normal | `closed_sleeve` | `어이 형씨 좋게 협조하면 그냥 보내줄께` |
| 4 | `산적` | normal | (유지) | `다 먹고살자고 하는건데 서로 상부상조하자고~` |

- 1줄 화자는 건의서 표기 `????` 가 아니라 **`???`** 로 통일한다(공통 지침 3 표기).
  별도 로컬라이제이션 키를 두고 7로케일 전부 `???` 다.
  저작 문서가 명시하듯 **`shadow` 자체는 `???` 를 만들지 않는다.** 화자 키를 지정하라.
- 2줄의 `숲속 멀리서` 중복은 **원문 그대로 둔다.** 사용자 확정 사항이다.
- 3줄에서 `shadow` → `closed_sleeve` 로 공개된다. 공개되는 초상은 **현재 공용 절차
  인물**이다. 산적 얼굴을 만들지 마라(§6).

### 2-C. 최종 질문

`final_question_key` — 건의서에 질문 문장이 없다. 빈 문자열 키가 허용되는지 조사하고,
허용되지 않으면 **기존 시스템 문자열 키를 재사용**하라. 새 문장을 짓지 마라.

### 2-D. 최종 선택지 2장

**선택지 1** — 라벨 원문 `1000금화를 건내준다` (`건내준다` 표기 그대로)

```gdscript
action_suffix: "pay"
cost: {"gold": 1000}
conditions: {}
reply_key: [
  {text_key: <산적1>, speaker_key: <산적>},
  {text_key: <산적2>, speaker_key: <산적>},
  {text_key: <독백2>, style: "monologue"},
]
fail_key: <기존 금화 부족 시스템 키 재사용>
effect: {presentation: {currency_fx: {kind: "spend"}}}
```

- 산적1 `역시 대화가 통하는 녀석이잖아~!`
- 산적2 `무사히 살려는 줄께 ~ 지나가봐`
- 독백2 `산적이 흡족한 웃음을 지으며 가던길을 갔다`

건의서의 "(산적이 만족해하는 일러스트)" 는 **아트가 없어 포즈 변화 없이** 유지다.
새 포즈 이름을 만들지 마라(`PORTRAIT_POSES` 화이트리스트 밖).

**선택지 2** — 라벨 원문 `산적과 맞서 싸운다`

```gdscript
action_suffix: "fight"
cost: {}                      # cost_text 빈 문자열. "무료" 금지
conditions: {}
reply_key: {text_key: <산적3>, speaker_key: <산적>}
fail_key: <기존 status.disabled 계열>
effect: {combat: {
  encounter_id: "sanjeok",
  victory_reply_key: {text_key: <승리>, speaker_key: <산적>},
  defeat_reply_key:  {text_key: <패배>, speaker_key: <산적>},
}}
```

- 산적3 `그 표정은 뭐야? 네놈이 실성했구나 !` (`!` 앞 공백 그대로)
- 승리 `잠깐만 .. 살려줘!! 그만해`
- 패배 `그러니까 왜 까불어?`

`next_phase` 는 `__complete__`. 승리 대사 뒤 이벤트가 끝난다.

### 2-E. 제목·설명

- `title_key` 한국어 **`산적`** (사용자 확정)
- `description_key` 한국어 **`숲길을 막아선 자가 있습니다.`**
  사용자가 "나머지 알아서" 로 위임했다. 대사가 아니라 **합쇼체 시스템 설명 문장**이며
  세계관 주장을 담지 않는다. **이 문장만 관제탑이 제안한 것이므로 보고서에 명시하라.**

### 2-F. 로컬라이제이션

`tower_ascent_node_modal_localization.gd` 에 키 신설. 한국어는 원문 **글자 그대로**,
나머지 6개 로케일 번역. `get_missing_translation_locales()` GREEN.

## 3. 불씨 3 배선 (커밋 3) — 신규 요구

### 3-A. 확정된 공백

- `tower_ascent_flow_economy_progress.gd:20-37` `configure_ember_battle()` 가
  `_get_node(_current_node_id)` 로 **현재 노드**를 잡고
  `score.configure_ember_goal(_run_state.get_ember(), TowerAscentTuning.ember_for_node(node))`
  를 호출한다. 이벤트 전투의 현재 노드는 **`?` 노드**다.
- `tower_ascent_tuning.gd:18` `ember_for_node()` 는 `node["boss_ember"]` 를 읽는데,
  `:22-31` `seed_node_embers()` 가 그 키를 **`["boss","combat"]` 종류에만** 심는다.
  `?` 노드는 없다.
- 따라서 `:10-15` `ember_range_for_node().x` 로 떨어지고, 관문이 아닌 노드는 `low-1`
  이라 **층에 따라 2 / 3 / 4 / 5** 가 된다. 의도된 값이 아니다.

즉 지금 산적과 싸우면 불씨가 **층마다 달라지고 3 이 아니다.**

### 3-B. 요구

1. 조우 등록부 `tower_event_encounter_catalog.gd` 의 항목에 **다섯 번째 키
   `boss_ember`** 를 추가하고 `REQUIRED_KEYS` 에 넣어라. `sanjeok` 은 **3**.
2. 부팅 검증에서 `boss_ember` 결손·비정수·1 미만을 거부하라. 기존 검증 관례를 따른다.
3. `configure_ember_battle()` 이 **이벤트 조우 전투일 때** `ember_for_node(node)` 대신
   해석된 조우의 `boss_ember` 를 쓰게 하라. 활성 조우 조회는 기존
   `get_event_combat_encounter()` **한 곳**만 쓴다. 조우 id 로 카탈로그를 다시 찾는
   두 번째 경로를 만들지 마라.
4. **일반 보스·전투 노드는 종전 그대로여야 한다**(역방향 레그 필수).
   `ember_for_node` 와 `seed_node_embers` 의 동작을 바꾸지 마라.
5. 플레이어 쪽 불씨(`_run_state.get_ember()`)는 건드리지 마라. 이번 지정은 **보스 쪽**이다.
6. 저장·복원으로 전투가 재개될 때도 같은 불씨 수가 적용되어야 한다.
7. 이 배선이 **없을 때 RED** 인 역패치 레그를 제시하라.

## 4. 원문 전사 대조표 (사용자 소유, 수정 금지)

```
인트로1 (???)      어이
인트로2 (독백)     숲속 멀리서 숲속 멀리서 호랑이가죽으로 된 거적대기를 입은 험상궂게 생긴 녀석이 다가온다
인트로3 (산적)     어이 형씨 좋게 협조하면 그냥 보내줄께
인트로4 (산적)     다 먹고살자고 하는건데 서로 상부상조하자고~
선택지1 라벨       1000금화를 건내준다
선택지2 라벨       산적과 맞서 싸운다
반응1-1 (산적)     역시 대화가 통하는 녀석이잖아~!
반응1-2 (산적)     무사히 살려는 줄께 ~ 지나가봐
반응1-3 (독백)     산적이 흡족한 웃음을 지으며 가던길을 갔다
반응2   (산적)     그 표정은 뭐야? 네놈이 실성했구나 !
승리    (산적)     잠깐만 .. 살려줘!! 그만해
패배    (산적)     그러니까 왜 까불어?
제목               산적
불씨               3
```

## 5. 수용 기준

1. **반응 배열** — 문자열·딕셔너리·배열 3형이 모두 검증 통과, 미지 키·결손 거부.
   문자열 하위 호환이 테스트 전용 기술자로 증명된다. 깊은 복사 확인.
2. **인트로 4줄** — 1줄 명패 `???` + 그림자, 2줄 명패 없음 + 회색 + 그림자 유지,
   3줄부터 명패 `산적` + 공개.
3. **선택지 1** — 금화 1000 차감 1회, `currency_fx` 발동, 반응 3줄 순서대로,
   상태줄이 마지막 줄, 노드 소진.
   **역방향** — 금화 999 에서 `fail_key` 로 거부되고 차감 0.
4. **선택지 2** — 반응 1줄 후 `entry_pending`, 조우 `sanjeok` 해석,
   전투 전이에 `stage=1 / variant=podo`. 승리·패배 대사 각각. 층·행 불변, 보상 1회.
5. **불씨 3** — 이벤트 조우 전투의 보스 불씨가 **층과 무관하게 3**.
   저장·복원 재개 후에도 3. **역방향** — 일반 보스 노드 불씨가 종전 계산 그대로
   (층별 값 유지). 배선 제거 역패치 RED 원문 첨부.
6. `repeat_when_exhausted: true` 가 소진 폴백 집합에 실제로 들어간다
   (`rest` 와 함께 2종).
7. 저장 키 불변(재진입 31 / 연출 5 / 타자 4 / 정규화 줄 4),
   `modal_allowlist_entries=1 / renderer_dispatch_entries=1 / reentry_state_fields=1`.
8. 7개 로케일 GREEN.
9. **실창 캡처 4종** — (a) 1줄 `???` 그림자, (b) 2줄 회색 독백,
   (c) 3줄 공개 + 명패 `산적`, (d) 선택지 1 반응 중 금화 연출.
   기존 `tools/run_tower_scripted_event_visual_qa.ps1` 확장. 새 QA 래퍼 금지.
10. 표준 게이트: 헤드리스 로드, 접촉 파일 워닝 스캔, `git diff --check`.
    신규 스모크는 CI/pre-push **양쪽 락스텝 등재**, 시작·종료 수치 둘 다 명시.
    **래퍼 종료 코드와 마지막 터미널 라인 원문** 첨부. 씰 `ok` 는 근거가 아니다.

## 6. 범위 밖

- **산적 초상 아트·산속 전투 배경 아트.** 초상은 공용 절차 인물, 이벤트 모달 배경은
  절차 팔레트. 전투 배경은 stage 1 기본이며 아트 선행 별도 배치다.
- `effect.next_battle` 능력치 예약 채널.
- `ember_for_node` / `seed_node_embers` 의 일반 노드 동작 변경.
- 보스 로스터 슬롯 추가, `flow_renderer.gd` 수정.
- 건의서 공통 지침 1(선택 버튼 브랜딩)·4(5~5.5등신)·6(배경 테마)은 아트/UI 배치.

발견한 추가 결함은 **고치지 말고** 목록만 보고하라.

## 보고 형식

반응 배열 스키마 최종형과 하위 호환 증명 / `message` 줄 선택 근거 /
빈 `final_question_key` 처리 / 불씨 배선 지점과 역패치 RED 원문 /
일반 보스 불씨 역방향 증명 / 원문 전사 대조표(키 ↔ 원문) /
관제탑 제안 문장(노드 설명) 명시 / 레그 10종 전후 표 / 실창 캡처 4종 /
락스텝 시작·종료 / 래퍼 터미널 라인 원문 / 고정·보류·차단·미검증 / 격리 후보 tip.
