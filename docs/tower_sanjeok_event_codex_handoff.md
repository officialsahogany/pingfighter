# 지시문 배치 D — [P1] 「산적 노드」 이벤트 착지 (건의서 전사 + 다중 줄 반응 지원)

- 발행: 관제탑 2026-09-05. 기준 HEAD `7280644bd` 이후 최신 HEAD.
  락스텝은 **작업 시작 시점에 직접 재측정하라**(발행 시점 405). 여러 세션이 동시에 커밋 중이다.
- 격리 워크트리: `D:\codex_tmp\bosspong_sanjeok_<HEAD7>`
  (브랜치 `codex/d-sanjeok-event-20260905`).
- 금지: 본 트리 편집·통합·푸시. 사용자 실창·에디터 종료 금지.
- **선행 착지: A `0e1336e33`, C `642bc5e5f`, B `b34a2d88c`.** 조우 `sanjeok`(stage 1 / podo)이
  등록돼 있고 생산 리졸버가 설치돼 있다. 저작 안내서 `docs/tower_scripted_event_authoring.md`.
- 격리 브랜치에 **항목별 커밋**. 미커밋 후보로 두지 마라.

## 이 배치의 성격 — 창작이 아니라 전사다

대사·선택지·흐름은 사용자 건의서 `산적 노드 .hwpx` 에 **이미 전부 있다.** 아래 §2 가 그 원문이다.
**한 글자도 고치거나 보태지 마라.** 맞춤법·띄어쓰기·물결표(~)·느낌표까지 원문 그대로다.
빠져 있는 것(§5)은 사용자가 채운다. Codex 가 대사를 지어 넣으면 지시문 위반이다.

7개 로케일의 **번역은 허용**한다. 번역은 창작이 아니다. 한국어 원문의 어조(반말·건달투)를
유지하라.

## 1. 틀 확장 — 반응 대사 다중 줄 (커밋 1)

현행 `reply_key` 는 단일 줄이다.
`scripts/tower_ascent/tower_ascent_scripted_event_node.gd:235-239` 가
`_localized_lines([option.get("reply_key", "")])` 로 **키 하나만** 감싸고
`_validate_dialogue_line` 도 String | Dictionary 하나만 받는다.

건의서의 선택지 1 반응은 **3줄**(산적 2줄 + 독백 1줄)이다. 표현이 안 된다.

1. `reply_key` 와 `fail_key` 가 **String | Dictionary | Array[String|Dictionary]** 를 받게 넓혀라.
   배열 원소는 SE-C 의 줄 기술자(`text_key / speaker_key / style / portrait_pose`)와 같다.
2. **하위 호환 필수.** 기존 문자열·딕셔너리 단일 값은 그대로 동작해야 한다. 「옛 제관」
   descriptor 를 수정하지 마라.
3. 다중 줄 반응은 인트로와 같은 **타이핑·클릭 진행** 규약으로 한 줄씩 나온다. `message`
   (상태줄)는 마지막 줄 텍스트로 둔다(현행 `reply_lines[0]` 관례를 마지막 줄로 바꿀지
   첫 줄로 둘지 조사해 결정하고 근거를 보고하라).
4. **저장 키를 늘리지 마라.** 반응 진행 중 저장·복원은 SE-C 의 `dialogue_lines` 스냅샷
   경로를 재사용한다.
5. `combat` 의 `victory_reply_key / defeat_reply_key` 도 같은 확장을 받게 하라
   (`:443` 이 같은 `_localized_lines` 를 쓴다).

## 2. 산적 descriptor (커밋 2) — 건의서 원문 전사

### 2-A. 등록

- `EVENT_REGISTRY` 에 `"sanjeok": {"modal_kind": "scripted_event", "repeat_when_exhausted": true}`.
  **`true` 인 이유:** 산적은 같은 런에서 또 만나도 말이 되고, 현재 반복 가능 이벤트가
  `rest` 하나뿐이라 소진 후 `?` 가 전부 모닥불로 붕괴하는 것을 완화한다.
  사용자가 `false` 를 원하면 바꾼다(§5).
- `tower_noncombat_node_background_catalog.gd` 에 `"sanjeok"` 을 **절차 폴백만**으로 등록
  (옛 제관 `:59-62` 와 같은 형태). 비트맵 경로를 예약하지 마라(GRT-004).
- `background_kind: "sanjeok"`. 배경 팔레트(`presentation.backdrop_*`)는 **밤 숲** 기준:
  `backdrop_top` 짙은 청록 흑 `#0b1a14`, `backdrop_bottom` 이끼 먹 `#14251b`,
  `backdrop_accent` 흐린 달빛 `#8fa38a`. 발광(ADD) 금지.

### 2-B. 인트로 — 4줄

| # | 화자 | 스타일 | 초상 포즈 | 원문 |
|---|---|---|---|---|
| 1 | `???` | normal | `shadow` | `어이` |
| 2 | (없음) | `monologue` | `shadow` (유지) | `숲속 멀리서 숲속 멀리서 호랑이가죽으로 된 거적대기를 입은 험상궂게 생긴 녀석이 다가온다` |
| 3 | `산적` | normal | `neutral` (공개) | `어이 형씨 좋게 협조하면 그냥 보내줄께` |
| 4 | `산적` | normal | (유지) | `다 먹고살자고 하는건데 서로 상부상조하자고~` |

- 1줄의 화자 문자열은 건의서 표기 `????` 가 아니라 **`???`** 로 통일한다(지침 3 의 표기).
  화자 키를 별도 로컬라이제이션 키로 두되 7개 로케일 전부 `???` 다.
- 2줄은 원문에 `숲속 멀리서` 가 두 번 있다. **원문 그대로 둔다.** 고치지 마라(§5 에서 사용자 확인).
- 3줄에서 `shadow` → `neutral` 로 공개된다(지침 3 의 그림자→정체). **산적 전용 초상은
  아직 없다.** `neutral` 은 현행 공용 절차 인물을 그린다. 이것은 알려진 한계이며(§6) 이
  배치가 산적 얼굴을 만들지 않는다.
- `phases` 는 **빈 배열.** 인트로 직후 최종 선택으로 직행한다.

### 2-C. 최종 질문

`final_question_key` — 건의서에 질문 문장이 없다. **빈 문자열 키가 허용되는지 조사하고**,
허용되지 않으면 기존 시스템 문자열 키를 재사용하라(합쇼체 상태 문장). 새 문장을 짓지 마라.

### 2-D. 최종 선택지 2장

**선택지 1** — `[1000금화를 건내준다]` (원문 표기 그대로 `건내준다`)

```
action_suffix: "pay"
cost: {"gold": 1000}
conditions: {}          # §5-③ 참조. 기본은 커밋 시 거부
reply_key: [            # ← 커밋 1 의 다중 줄
  {text_key: <산적1>, speaker_key: <산적>, portrait_pose: "neutral"},
  {text_key: <산적2>, speaker_key: <산적>},
  {text_key: <독백2>, style: "monologue"},
]
fail_key: <기존 KEY_INSUFFICIENT_GOLD 계열 시스템 키 재사용>
effect: {
  presentation: {currency_fx: {kind: "spend"}},   # 지침 7: 차감 페이드+사운드
}
```

원문:
- 산적1: `역시 대화가 통하는 녀석이잖아~!`
- 산적2: `무사히 살려는 줄께 ~ 지나가봐`
- 독백2: `산적이 흡족한 웃음을 지으며 가던길을 갔다`

건의서의 "(대화창 왼쪽에 산적이 만족해하는 일러스트)" 는 **아트가 없어 포즈 변화 없이**
`neutral` 유지다. 새 포즈 이름을 만들지 마라(`PORTRAIT_POSES` 화이트리스트 밖).

**선택지 2** — `[산적과 맞서 싸운다]`

```
action_suffix: "fight"
cost: {}                # cost_text 빈 문자열. "무료" 금지
conditions: {}
reply_key: {text_key: <산적3>, speaker_key: <산적>}
fail_key: <기존 status.disabled 계열 시스템 키>
effect: {
  combat: {
    encounter_id: "sanjeok",
    victory_reply_key: <§5-① 사용자 제공>,
    defeat_reply_key:  <§5-① 사용자 제공>,
  },
}
```

원문 산적3: `그 표정은 뭐야? 네놈이 실성했구나 !` (원문의 `!` 앞 공백 그대로)

A 의 계약대로 반응 대사가 먼저 나오고 `entry_pending` → 전투 진입 → 승패 후 출발 노드 복귀.

### 2-E. 로컬라이제이션

`tower_ascent_node_modal_localization.gd` 에 키 신설. 한국어는 §2 원문 **글자 그대로**,
나머지 6개 로케일은 번역. `get_missing_translation_locales()` GREEN.
제목·설명 키(`title_key / description_key`)도 필요하다 — **건의서에 없다.** §5-② 참조.

## 3. 검증 (커밋 3)

신규 `tests/tower_sanjeok_event_smoke.gd`. CI/pre-push **양쪽 락스텝 등재**.

1. `reply_key` 배열 확장 — 문자열·딕셔너리·배열 3형이 모두 검증 통과, 미지 키 거부.
   「옛 제관」 회귀 없음(기존 스모크 GREEN).
2. 인트로 4줄이 표 그대로 나온다: 1줄 명패 `???` + 그림자, 2줄 명패 없음 + 회색 + 그림자,
   3줄부터 명패 `산적` + 공개.
3. 선택지 1: 금화 1000 차감 1회, `currency_fx` 발동, 반응 3줄이 순서대로, 노드 소진.
   **역방향** — 금화 999 에서 `fail_key` 로 거부되고 차감 0.
4. 선택지 2: 반응 1줄 후 `entry_pending`, 조우 `sanjeok` 해석, 전투 전이에 `stage=1/variant=podo`.
   승리·패배 복귀 시 각각 다른 대사(§5-① 제공분). 층·행 불변, 보상 1회(A 씰 재사용 가능).
5. `repeat_when_exhausted: true` 가 소진 폴백 집합에 실제로 들어간다
   (`rest` 와 함께 2종이 되었음을 단언).
6. 저장 키 불변, SE1 계약(`modal_allowlist_entries=1` 등) 유지, 검증용 변형 커밋 미잔존.
7. **실창 캡처 4종** — (a) 1줄 `???` 그림자, (b) 2줄 회색 독백, (c) 3줄 공개+명패 `산적`,
   (d) 선택지 1 반응 중 금화 연출. 기존 `tools/run_tower_scripted_event_visual_qa.ps1` 확장.
8. 표준 게이트: 헤드리스 로드, 접촉 파일 워닝 스캔, `git diff --check`.
   **래퍼 종료 코드와 마지막 터미널 라인 원문** 첨부. 씰 `ok` 는 근거가 아니다.

## 4. 범위 밖

- **산적 초상 아트·산속 배경 아트.** 초상은 공용 절차 인물, 배경은 절차 팔레트로 간다.
- 다음-전투 수정자 채널, 배치 C 가 보고한 이중 초상 결함, B 의 조우 모드 RefCounted 후속.
- `flow_renderer.gd` 수정(다른 세션 WIP 상주).
- 건의서 지침 1(선택 버튼 브랜딩 통일)·4(5~5.5등신)·6(배경 테마)은 아트/UI 배치.

## 5. 사용자 확인 필요 (관제탑이 착수 전 받는다)

① **승리·패배 후 대사 각 1줄** — 스키마가 `victory_reply_key / defeat_reply_key` 를
  **필수**로 요구하는데 건의서에 없다. 사용자가 준다. 임시로 시스템 문장을 원하면 그렇게 적는다.
② **제목·설명** — 모달 상단 제목(예: `산적`)과 노드 설명 한 줄. 건의서에 없다.
③ **1000금 부족 처리** — 기본은 "클릭 시 거부 + 시스템 안내". 카드를 아예 닫길 원하면
  `conditions` 로 금화 조건을 건다(그 경우 `context` 가 금화를 노출하는지 조사 필요).
④ **`숲속 멀리서 숲속 멀리서`** 중복 — 원문 그대로 갈지 확인.
⑤ **반복 여부** — 기본 `true`.

## 6. 알려진 한계 (이 배치가 만들지 않는 것)

3줄째 공개 시 그려지는 초상은 **공용 절차 인물(제관 형상)** 이다. 산적 전용 초상은
아트 레인 후속이다. 배경은 절차 밤 숲 팔레트이고 비트맵 산속 배경도 후속이다.

## 보고 형식

`reply_key` 확장 스키마 최종형과 하위 호환 증명 / `message` 줄 선택 근거 /
빈 `final_question_key` 처리 방식 / 원문 전사 대조표(키 ↔ 원문) / 레그 8종 전후 표 /
역방향(999금) 원문 / 실창 캡처 4종 / 락스텝 시작·종료 / 래퍼 터미널 라인 원문 /
고정·보류·차단·미검증 / 격리 후보 tip.
