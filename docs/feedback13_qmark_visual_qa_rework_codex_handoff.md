# 피드백13 물음표 노드 비주얼 QA 재작업 지시문 (Q-QA-rev1)

발행: 2026-08-31 관제탑. 대상: 물음표 노드/태극선인 담당 Codex 세션.

## 배경

Q·V 배치는 본 트리에 착지 완료됐고(41ee95e91·525a1257a·b0392d8e1·715ded236·5d23fbb41),
헤드리스 스모크 10/10 GREEN, V 계열 Vulkan QA 6/6 GREEN이다. 유일한 잔여 RED는
`tools/run_tower_feedback13_question_node_visual_qa.ps1` — 10캡처 중 6+가 픽셀 임계
미달이다. 캡처 산출물은 `godot/.godot/codex_artifacts/feedback13_question_node/`,
보존 로그는 `godot/.godot/codex_logs/tower_feedback13_question_node_visual_qa_45584_*.log`.

관제탑 선행 감정 결과(참고용 확정 사실):

- 보존 로그에 SCRIPT ERROR 0건 — 흑막은 드로우 중단이 아니다.
- 착지 3-way 병합 무죄 입증: `guardian_blind_preview`·`browse_candidate`·
  `tooltip_rect` 패턴이 base=후보 동일, HEAD만 진화. 후보 코드 탈락 없음.
- 스모크 세대의 동종 저작 결함 4종(JSON float 배열 비교·하네스 프로퍼티 미선언·
  RefCounted 순환·리드로우 캐던스)은 이미 `5d23fbb41`로 수리됨. QA 도구도 같은
  세대이므로 같은 부류의 미교정 가능성을 우선 의심하라.

## 관측 결함 3건

### R1. `dialogue_revealed` — 화면 전체 어두운 베일 (gold=0·light_text=0)

`dialogue_typing` 캡처는 프리미엄 품질 정상(황금 제목·달·명판·타이핑 텍스트).
그런데 `send_pointer_pair`로 줄을 공개한 직후 캡처는 **장면·패널·▼ 표식 전부가
균일하게 어두워진다**(추가 딤 레이어가 최상단에 한 겹 더 덮인 형상).

- 진상 규명: 실게임 경로(광장→탑→물음표 노드→태극선인)에서 클릭 공개 직후
  실제로 어두워지는지 윈도우드로 재현하라. 재현되면 프로덕션 결함(딤 레이어
  드로우 순서 또는 전환 트윈 상태 누출), 재현 안 되면 QA 하네스가 입력을
  이중 라우팅해 딤을 유발하는 도구 결함이다.
- 프로덕션 결함일 경우: 딤은 배경 뒤 한 겹만, 공개 상태에서 패널·텍스트는
  타이핑 상태와 동일 밝기여야 한다.

### R2. `exchange_decision` — 완전 흑막 (0/0/0)

`advance_dialogue_to_decision` 후 캡처가 배경 클리어색조차 아닌 전면 흑색.
태지 배경 비트맵·패널·결정 UI가 전부 부재한다.

- 결정 단계 UI의 draw 소유자를 명시하라(`tower_rpg_dialogue_renderer.gd`에는
  decision/exchange 드로우가 grep 0건). BattleSceneDrawer 전체화면 경로에서
  결정 단계가 어느 렌더러로 라우팅되는지 추적하고, QA 하네스 컨텍스트가 그
  경로의 요구 키를 결여했는지 대조하라.
- 실게임 경로에서 결정 화면이 정상 표시되는지 먼저 확인. 정상이면 QA 하네스
  보강, 비정상이면 프로덕션 수리 + 씰 추가.

### R3. 지도 상태 픽셀 임계 미교정

`_analyze_pixels` 임계(non_dark≥9000·gold≥220·light_text≥80)는 대화 장면
기준으로 저작되어, 희소·암색이 정상인 지도 상태(`question_map*`: non_dark
2483~2765)가 구조적으로 통과 불가다.

- 상태별 임계 테이블로 분리하라(지도 상태는 실측 기반 하한 + 노드 아이콘
  gold 표본 등 변별력 있는 축으로). 임계는 버그·정상이 갈리는 강한 값으로
  실측 후 고정(GRT-047 판정 원칙).
- 지도 캡처에 배경 아트가 없는 것이 의도(전용 캔버스)인지, 하네스 컨텍스트
  결여인지도 판정해 기록하라.

## 완료 기준

1. `run_tower_feedback13_question_node_visual_qa.ps1` 종단선 GREEN + 10캡처.
2. R1·R2는 실게임 윈도우드 재현 판정문(재현/미재현·근거 캡처)을 보고에 포함.
3. 프로덕션 수리가 발생하면 대응 씰(부정 레그 포함)과 CI 락스텝 등재 동반.
4. QA 도구 수정은 격리 후보 커밋으로 제출(본 트리 직접 편집 금지). 기준선은
   `5d23fbb41` 이후 최신 HEAD.
