# 물음표 이벤트 저작 안내서

대상: `?` 노드에서 뽑히는 스크립트 이벤트를 직접 저작하는 사람.
기준: 배치 SE 착지분(`52222507a` / `f972c4cfd` / `e6546f925`).
정본 스키마: `godot/scripts/tower_ascent/tower_scripted_event_catalog.gd`

---

## 0. 한 이벤트를 추가하려면 건드리는 곳

**세 곳이다.** 배치 SE 가 나머지를 전부 공용화했으므로 여기서 늘어나지 않는다.

1. `scripts/tower_ascent/tower_scripted_event_catalog.gd` — descriptor 딕셔너리 1개
2. `scripts/tower_ascent/tower_ascent_node_modal_localization.gd` — 문자열 키(7개 로케일)
3. `scripts/tower_ascent/tower_noncombat_node_background_catalog.gd` — 배경 1줄

그리고 `?` 풀에 넣으려면 네 번째로 한 줄이 더 붙는다.

4. `scripts/tower_ascent/tower_ascent_question_node_pool.gd` 의 `EVENT_REGISTRY`

```gdscript
"my_event": {
    "modal_kind": "scripted_event",     # 항상 이 값. 새 kind 를 만들지 않는다
    "repeat_when_exhausted": false,     # 아래 3절 참조
},
```

**`modal_kind` 를 이벤트마다 새로 만들면 안 된다.** 그러면 허용 목록·렌더러
디스패치·저장 키가 함께 자라고, 공용화가 무의미해진다.

---

## 1. descriptor 스키마

### MF-A: 조건부 원숭이 이벤트와 아이템 지급

`monkey_forest`는 기본 서술자이며 `pet`은 MF-B의 실제 원숭이 전투로
이어진다. 승리 후 다음 전투용 `monkeyring/pending` 영수증은 MF-C가 맡는다.
`dance`의 `effect.items = {"fill_active_slots": "banana"}`는 경제 트랜잭션이
성공한 뒤 상점과 같은 `active_item_runtime`으로 빈 슬롯을 채운다.
`fill_active_slots` 단일 키와 액티브 카탈로그의 정확한 문자열 이름만 허용한다.
채운 개수는 `record.items_granted`에 저장하며 슬롯이 가득이면 0개로 완료한다.
실패한 결제·중복 요청·복원 후 재실행은 아이템을 추가하지 않는다.

풀의 `availability: "no_guardian"`는 컬렉션 수호령 0마리이면서 기존 동료
런타임이 없거나 `STATE_NONE`일 때만 허용한다. 영혼소환술 보유는 무관하다.
`resolve_node`가 한 번 해석한 노드는 이후 조건 변경과 저장 복원에도 고정된다.
풀 v4는 조건 때문에 제외된 항목과 당시 등록부 크기를 소진 영수증에 보존한다.
v1~v3 저장도 복원하며, 새 등록부로 재저장한 뒤 다시 복원할 수 있다.

초상 포즈는 종류별로 검증한다. `sanjeok`는 `neutral`, `closed_sleeve`,
`sleeve_raised`, `shadow`; `monkey`는 `shadow`, `neutral`, `angry`,
`laughing`, `absent`, `bananas`를 허용한다. `absent`는 텍스처를 조회하지
않으며 미착지 원숭이 아트도 초상을 생략한다. 준비는 부트의 유한 커서가 맡고
그리기에서는 캐시만 읽는다. 산적 v3 자산과 씬 초상 사각형은 유지한다.

### 최상위 (필수 9 / 선택 2)

| 키 | 내용 |
|---|---|
| `id` | snake_case 식별자. `EVENT_REGISTRY` 키와 같게 |
| `speaker_key` | 대사창 명패에 뜨는 이름의 로컬라이제이션 키 |
| `title_key` | 모달 상단 제목 |
| `description_key` | 노드 설명 |
| `background_kind` | 배경 카탈로그에 등록한 kind |
| `intro_line_keys` | 진입 대사 줄들. 배열 |
| `phases` | 문답 단계 배열. **비워도 된다** |
| `final_question_key` | 최종 선택 직전 질문 |
| `final_options` | 최종 선택지 배열 |
| `presentation` *(선택)* | 초상·배경 색 지정 |
| `context_line_keys` *(선택)* | 상황 치환 문장들 |

`phases` 를 빈 배열로 두면 **인트로 직후 최종 선택으로 직행**한다. 문답이 없는
단순한 이벤트는 이렇게 만든다.

### phase (필수 3 / 선택 1)

```gdscript
{ "id": "q1", "question_key": ..., "options": [...], "context_line_kind": ... }
```

`context_line_kind` 는 질문 위에 붙는 상황 한 줄의 종류다. 현재 구현된 것은
`owned_source` 계열(플레이어가 가진 무공/수호령 이름을 치환).

### option (필수 8, 전부 있어야 함)

| 키 | 내용 |
|---|---|
| `action_suffix` | 액션 id 뒷부분. 최종 id 는 `scripted_event:<descriptor_id>:<suffix>` |
| `label_key` | 선택지 라벨. `[~한다]` 형식 |
| `cost` | 비용 딕셔너리. **없으면 빈 딕셔너리** |
| `conditions` | 개방·차단 조건 |
| `reply_key` | 고른 뒤 NPC 반응 대사 |
| `fail_key` | 조건 미달 시 대사 |
| `next_phase` | 다음 단계 id |
| `effect` | 효과 |

### conditions — 개방과 차단 양방향

```gdscript
"conditions": {
    "open_all":  [ {source, key, equals, reason_key}, ... ],   # 전부 참이어야 열림
    "block_any": [ {source, key, equals, reason_key}, ... ],   # 하나라도 참이면 닫힘
}
```

`source` 는 셋 중 하나다.

- `context` — 현재 런 상태(보유 무공, 수호령 등)
- `answers` — 이 이벤트에서 앞서 고른 답
- `history` — 이 이벤트의 과거 방문 기록

**`open_all` 을 적극적으로 써라.** 현행 탑의 조건부 7건이 전부 "안 됨" 게이트라,
빌드를 읽어 **더 좋은 제안이 열리는** 칸이 하나도 없다. 예를 들어 "수호령을
데리고 있을 때만 열리는 선택지" 같은 것이 그 공백을 메운다.

### effect.combat — 조우 왕복 (배치 A)

기존 option의 `effect` 안에 다음 선언을 넣을 수 있다. 새 이벤트와 대사는
저작자가 별도로 정하며, 이 채널 자체는 생산 조우나 descriptor를 등록하지 않는다.

```gdscript
"combat": {
    "encounter_id": "<등록된 조우 id>",
    "victory_reply_key": "<승리 결과 대사 키>",
    "defeat_reply_key": "<패배 결과 대사 키>",
}
```

결과 대사는 문자열, 기존 dialogue-line 딕셔너리, 또는 이 둘의 비어 있지 않은 배열을 받는다. `option.next_phase`가
승리 후 재개 지점이며, `__complete__`이면 결과 대사 뒤 이벤트가 끝난다.
선택 비용은 진입 전에 한 번, `effect.rewards`는 승리 정산 때 한 번 적용한다.
패배는 기존 탑의 기회 보석 규칙을 따른다. 재도전 확정으로 보석을 소비한 뒤
출발 이벤트의 패배 대사를 보여 주고 같은 전투를 재시작한다. 보석이 없으면
기존 런 패배 정산으로 간다. 패배 선택으로 행로를 건너뛸 수 없다.

조우 id 해석은 `tower_event_encounter_catalog.gd`가 소유한다.
`tower_ascent_flow_state.gd`가 이벤트 노드를 생성하면서 정적 `resolve`를 설치한다.
리셋과 스냅샷 복원은 같은 노드를 유지하므로 저작자가 해석기를 주입할 필요가 없다.
해석기는 id 하나를 받아
`{encounter_id, display_name_key, display_name, stage, variant, boss_ember}`를 반환한다.
일치하는 id와 이미 PORTED인 stage/variant 조합만 통과한다. 미설치·미등록·잘못된
런타임 참조는 선택지를 닫으며 기본 보스로 대체하지 않는다. 전투 콜백에서도
해석기를 다시 조회해 같은 id를 확인한다.

등록된 조우는 다음과 같다. 조우 등록은 이벤트 대사·선택지 등록과 별개다.

| 조우 id | 한국어 표시명 | 재사용 런타임 |
|---|---|---|
| `sanjeok` | 산적 | `stage=1`, `variant="podo"` (포도대장) |

조우를 추가할 때는 카탈로그 `ENCOUNTERS`에 정확히 다섯 키
`encounter_id`, `display_name_key`, `stage`, `variant`, `boss_ember`를 등록한다.
`boss_ember`는 1 이상의 정수이며 산적은 3이다. 결손·비정수·1 미만은
부팅 검증에서 거부한다. Economy progress는 활성 이벤트 전투의
`get_event_combat_encounter()`에서 이 값을 읽으며, 일반 노드 계산과
플레이어가 가진 불씨는 유지한다. 복원도 같은 조우 해석 경로를 사용한다.
딕셔너리 키와 `encounter_id`가 같아야 하며, 빈 id·결손 키·미지 키·PORTED가
아닌 stage/variant 조합은 부팅 검증에서 거부된다. 표시명 키는
`tower_event_encounter_localization.gd`의 한국어·영어·중국어·일본어·스페인어·
브라질 포르투갈어·러시아어 표에 모두 추가한다. 보스 로스터 슬롯은 추가하지 않는다.

표시 이름은 전투 점수판 헤더까지 전달되고 저장 복원 후에도 같은 조우 이름을
사용한다. 일반 보스 노드의 이름은 기존 카탈로그를 따른다.
**조우 등록은 배경·초상을 바꾸지 않는다.** 이벤트 모달 초상은 저작 descriptor의
표현 지시가 담당하며, 산속 전투 배경은 아트가 준비된 뒤 별도 작업이다.
조우 항목에는 배경·초상 필드를 넣지 않는다.

방문 상태의 `combat` 안에 `encounter_id`, `source_node_id`, `resume_phase_id`,
`result`와 `status`, `attempt`, `node_resolution_id`, 보상·대사 선언이 저장된다.
기존 `scripted_event_state` / `scripted_event_history`만 사용한다. 전투 중
스냅샷은 조우 진행 저장이며 공·점수 물리 상태 저장은 아니다. 복원 콜백이 있으면
같은 조우를 새로 불러오고, 이미 기록된 승패는 다시 싸우거나 보상을 중복 적용하지
않고 해당 결과 경로로 이어진다.

### effect — 지금 표현 가능한 것

```gdscript
"effect": {
    "rewards":      { ... },   # 보상 지급
    "record":       { ... },   # 히스토리에 플래그 기록
    "presentation": { ... },   # 결과 연출
}
```

**이 셋이 전부다.** 자세한 한계는 4절 참조.

---

## 1-A. 대사 줄 기술자

`intro_line_keys`에는 기존 문자열과 다음 딕셔너리를 섞어 쓸 수 있다.
선택지의 `reply_key`와 `fail_key`, 전투의 `victory_reply_key`와
`defeat_reply_key`는 문자열, 동일한 줄 기술자, 또는 이 둘을 섞은 비어 있지
않은 배열을 받는다. 중첩 배열은 거부한다. 반응도 30cps 및 클릭 진행을
재사용하며, 상태줄 `message`는 마지막 줄이다. 비용 부족 반응은 기존 거래의
`required`와 `shortfall`로 시스템 문구를 채우고 선택 단계로 돌아온다.
배열은 깊게 복사되며 진행 저장은 기존 `dialogue_lines`를 사용한다.

| 키 | 허용 값 | 생략 시 |
|---|---|---|
| `text_key` | 비어 있지 않은 번역 문자열 키, 필수 | 검증 거부 |
| `speaker_key` | 번역 문자열 키. 빈 문자열은 화자 없음 | 이벤트의 `speaker_key` |
| `style` | `normal` 또는 `monologue` | `normal` |
| `portrait_pose` | `neutral`, `closed_sleeve`, `sleeve_raised`, `shadow` | 직전 포즈 유지 |

네 키 외의 키, `text_key` 결손, 미지 스타일, 잘못된 자료형은 검증에서 거부된다.
기존 문자열은 이벤트 기본 화자와 `normal` 스타일로 해석한다. 문자열 방식의 호환성은 기존 태극 노인 번역을 재사용하는 테스트 전용 기술자로 검증한다.

```gdscript
"intro_line_keys": [
    "...(기존 대사 키)",
    {"text_key": "...(대사 키)", "speaker_key": "...(화자 키)"},
    {"text_key": "...(독백 키)", "style": "monologue"},
    {"text_key": "...(대사 키)", "portrait_pose": "sleeve_raised"},
]
```

`monologue`는 `speaker_key`가 있더라도 화자를 비우고 명패 크롬을 숨긴다.
본문에는 `tower_ascent_flow_renderer.gd`의
`SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR` 회색 팔레트를 적용한다.
`speaker_key: ""`만 지정하면 명패는 숨기되 본문은 일반 색을 유지한다.
화자와 스타일은 줄마다 기본값으로 돌아간다. 포즈만 다음 명시적 지정까지 이어진다.
긴 화자 이름은 기존 RPG 명패의 글꼴 축소 계약을 따른다(기준 해상도 한글 14자 보장).

포즈는 해당 줄에 도달하는 순간부터 적용된다. 이후 줄에서 생략하면 계속 유지되며,
문답 선택 이후 `effect.presentation.portrait_pose`로 바뀐 포즈도 다음 대사에 전달된다.
`neutral`과 `closed_sleeve`는 현재 일반 초상, `sleeve_raised`는 기존 소매 걷기,
`shadow`는 얼굴·머리·옷 내부 디테일을 지운 어두운 단색 인간 실루엣이다.
명시한 네 값 이외의 포즈, 빈 문자열과 잘못된 자료형은 줄 기술자뿐 아니라
이벤트 기본 `presentation`과 `effect.presentation`에서도 스키마 검증으로 거부된다.

그림자에서 공개로 바꾸려면 공개할 줄에 일반 포즈를 명시한다.

```gdscript
"intro_line_keys": [
    {"text_key": "...(대사 키)", "portrait_pose": "shadow"},
    {"text_key": "...(대사 키)"}, # 그림자 유지
    {"text_key": "...(공개 시점 대사 키)", "portrait_pose": "closed_sleeve"},
]
```

그림자와 명패는 독립이다. `shadow` 여부는 화자를 바꾸지 않으며, 화자를 비워도
일반 초상이 그림자로 바뀌지 않는다. 두 초상 모드 각각에서 기본 화자 또는
`speaker_key`를 지정하면 명패가 있고, `speaker_key: ""` 또는 `monologue`이면 없다.
`???` 명패가 필요하면 해당 번역 키를 지정한다. `shadow` 자체가 `???`를 생성하지 않는다.
중간 저장·복원과 선택 대사 전환은 기존 포즈 유지 경로를 사용한다.
저장 필드는 늘지 않는다(재진입 31 / 연출 5 / 타자 상태 4 / 정규화된 줄 4).

범위의 한계: 공개는 현재 구현된 제관 형상으로의 복귀다. 인물별 초상, 산적 얼굴,
비트맵 초상, 새 물음표 이벤트·대사·descriptor 등록은 포함하지 않는다.
`portrait_kind`는 기존 descriptor 메타데이터로만 남아 있으며 초상 렌더러가 소비하지
않는다. 그림자 지목이나 인물 선택에 사용하지 말고 `portrait_pose`를 사용한다.
색상은 렌더러의 `SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR`와
`SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR`가 소유하며 ADD 발광을 사용하지 않는다.
그림자 모드에서 공용 대사 렌더러의 기본 노인 초상이 겹쳐 얼굴을 드러내지 않도록,
스크립트 이벤트 렌더러가 `portrait_already_drawn`으로 초상 소유권을 전달한다.
이 신호는 명패·본문·대사창 크롬을 숨기지 않는다.

중간 저장은 기존 `dialogue_lines` 안에 해석된 화자·스타일·유효 포즈를 보관한다.
현재 줄 인덱스와 타이핑 진행량을 복원한 뒤 같은 줄에서 이어간다.
기존 문자열 스냅샷도 복원된다. 재진입 필드는 31개, 이벤트 저장 필드는
`scripted_event_state` / `scripted_event_history` 한 쌍이며, 대사 표현 스냅샷은
5키, 타이핑 스냅샷은 4키를 유지한다. 30cps와 첫 입력의 타이핑 완료,
다음 입력의 한 줄 진행 규약도 유지한다.

---

## 1-B. 재화 변동 원샷

이미 적용된 거래에 표시할 원샷 연출은 선택지의 `effect.presentation`에 선언한다.

```gdscript
"effect": {
    "presentation": {
        "currency_fx": {"kind": "spend"},
    },
}
```

`kind`는 `spend`와 `gain`만 받는다. `amount` 등 다른 키는 받지 않는다.
금액은 기존 `cost` 또는 `effect.rewards`에만 작성한다.
거래가 실제 적용되고, 선택한 방향에 양수 `gold` 또는 `muhon`이 있을 때만 재생한다.
거절·잔액 부족·중복 처리·변동량 0에는 재생하지 않는다.
현재 중간 문답 단계는 거래를 적용하지 않으므로 이 채널도 발동하지 않는다.

탑 소비자는 광장의 코인 FX 상태·호스트·아우라 렌더러를 재사용한다.
현재 두 방향은 동일한 광장 버스트를 사용하며, 실제 금액·부호 표시는 기존 거래 UI가 맡는다.
소리는 기존 `trade.wav`와 거래 음량을 사용한 비반복 원샷이다.
탑 진입과 저장 복원 때 자원을 준비하고, 발동 경로에서는 로드하지 않는다.
오디오 자원이 없으면 소리만 생략하며 매 프레임 재시도하지 않는다.

모달 종료와 노드 이탈 때 입자·트윈·오디오를 정지하고 화면에서 숨긴다.
준비된 자원은 다음 거래를 위해 유지하며, 탑 종료·리셋·소유 노드 해제 때 호스트도 해제한다.
`currency_fx`는 거래 반환값에만 존재하는 일회성 신호다. 방문 기록·재진입 스냅샷에
저장되지 않으므로 불러오기나 중복 거래로 다시 발동하지 않는다.

---

## 2. 대사 규율

지키지 않으면 다른 NPC 와 다른 세계의 목소리로 들린다.

- **em-dash( — ) 금지.** 말줄임은 마침표 두 개(`..`), 필요하면 앞에 공백 하나.
  기존 태극노인 정본이 `그대라면 .. 어쩌면` 처럼 쓴다.
- **NPC 발화는 하게체.** 상황 서술은 해라체 현재형, 거부·완료·툴팁은 합쇼체.
  층을 섞지 않는다.
- **호칭은 `자네` 또는 `그대`만.** `너`·`당신`·`플레이어`·`용사` 금지.
- **대사 줄 끝에 마침표를 찍지 않는다.** 시스템 문장에만 찍는다.
- **한 줄은 30자 내외.** 타이핑 연출로 한 줄씩 나오고 대사창 한 줄에 들어가야 한다.
- **숫자·배수·슬롯 이름을 대사에 넣지 마라.** 규칙 문장은 카드 본문 키와 영수증
  키로 분리한다. 밸런스를 조정할 때 대사를 다시 쓰게 되는 것을 막는다.
- **비용 0 선택지에 "무료" 라벨을 붙이지 마라.** `cost` 를 빈 딕셔너리로 두면
  `cost_text` 가 빈 문자열이 되어 배지 자체가 안 그려진다.
  (모닥불 3종과 샘터 4종이 현재 이 정책을 어기고 있다. 복사하지 마라.)

**로케일은 7개 전부 채워야 한다.** 한국어만 넣으면
`get_missing_translation_locales()` 가 즉시 RED 다.
한국어 / 영어 / 중국어 / 일본어 / 스페인어 / 브라질 포르투갈어 / 러시아어.

---

## 3. `repeat_when_exhausted` 정하는 법

`?` 노드는 등록된 이벤트를 하나씩 소비하고, 전부 소진되면 **`repeat_when_exhausted`
가 `true` 인 것들 중에서** 다시 뽑는다. 그 집합이 비면 모닥불이 최종 폴백이다.

- `true` — 같은 런에서 또 만나도 말이 되는 이벤트. 장사꾼, 판을 다시 벌이는 연희자,
  도구를 다루는 장인 같은 것.
- `false` — 서사가 1회로 완결되는 이벤트. 사연을 털어놓거나 정체를 밝히는 인물.

**현재 `true` 는 `rest`(모닥불) 하나뿐이다.** 그래서 이벤트가 소진되면 이후 모든
`?` 가 모닥불이 된다. 반복 가능한 이벤트를 몇 개 만들어 두면 이게 완화된다.

---

## 4. 지금 표현되는 것과 안 되는 것

| 지금 표현되는 것 | 현재 범위 밖 |
|---|---|
| 한 블록 안의 화자 변경, 무화자 일반 대사, 회색 독백 | 신규 이벤트·대사·선택지·수치의 자동 저작 |
| 지정한 줄부터 포즈 변경과 다음 줄로 유지 | 그림자 초상·신규 일러스트 생성, 임의 포즈의 아트 자동 연결 |
| 저장 시점의 줄·화자·스타일·포즈·타이핑 복원 | 새 대사 입력 체계나 타이핑 속도 변경 |
| 실제 재화 거래의 광장 버스트 및 거래 원샷 | 중간 문답의 새 거래 규칙, 재화량 중복 선언 |
| 기존 단일 이벤트 모달·렌더 분기와 저장 한 쌍 | 이벤트에서 전투 진입, `effect.next_battle`, 등장 층·가중치의 새 배선 |

검증 진입점은 `tower_scripted_event_dialogue_line_smoke.gd`,
`tower_scripted_event_currency_fx_smoke.gd`, 기존 `tower_ascent_scripted_event_smoke.gd`와
`tools/run_tower_scripted_event_visual_qa.ps1`다. 검증용 변형은 테스트 실행 중
`tests/support/tower_scripted_event_test_fixture.gd`의 태극 노인 기술자를 주입하고, 생산 등록 목록이나 별도 이벤트 데이터로 남기지 않는다.

---

## 5. 참고 구현

생산 대사 이벤트 카탈로그는 `sanjeok`, `monkey_forest`를 등록한다. 물음표 풀은
이 두 이벤트와 휴식·태극 노인을 포함하며, 원숭이는 수호령 없음 조건을 따른다.
태극 노인의 기존 전용 런타임과 대사에는 변경이 없다.

- 테스트 기술자: `tests/support/tower_scripted_event_test_fixture.gd`
- 공용 계약: 기술자 주입으로 문답 분기·이력·재화 효과·전투 복귀·그림자 초상을 검증한다.
- 저장 호환: 풀 v4는 v1~v3를 읽으며, 미등록 이벤트의 소비·해결 기록과 이벤트 방문·이력을 폐기한다. 조건부 소진과 구버전 등록부 크기는 해결 영수증에 보존한다.
- 승리 마진 무혼 보상: `max(0, player_score - boss_score)` 단일식.

---

## 6. 저작 후 확인

- `godot/` 에서 `./tools/run_smoke_tests.ps1 -Tests @("res://tests/tower_ascent_scripted_event_smoke.gd")`
- `./tools/run_warning_scan.ps1 -Paths` 로 건드린 파일만
- `./tools/run_tower_scripted_event_visual_qa.ps1` 로 760x750 실제 렌더 확인
- `./tools/run_headless_load_check.ps1`

배경 비트맵이 없으면 절차 폴백을 등록한다. 선택적 비트맵 경로는 배경 카탈로그의
사전 로딩에서 한 번 확인하고 폴백 결과까지 캐시한다. 매 프레임 파일 조회는 금지한다(GRT-004).

검증 진입점은 `tower_scripted_event_dialogue_line_smoke.gd`,
`tower_scripted_event_currency_fx_smoke.gd`, 기존 `tower_ascent_scripted_event_smoke.gd`와
`tools/run_tower_scripted_event_visual_qa.ps1`다. 검증용 변형은 테스트 실행 중
`tests/support/tower_scripted_event_test_fixture.gd`의 태극 노인 기술자를 주입하고, 생산 등록 목록이나 별도 이벤트 데이터로 남기지 않는다.
