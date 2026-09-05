# 지시문 EF-3 rev1 — F5 디버그 스테이지 목록을 층 → 보스 2단으로 정리 (피드백22 원문 14) (Codex)

발행: 관제탑 2026-09-05. 원 지시 `docs/feedback22_ef_features_codex_handoff.md` §EF-3 는 본 트리 stage8 WIP 충돌로 보류됐고,
그 WIP 는 관제탑이 회수 착지했다(발행 커밋의 부모 계보). 기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규
`codex/fb22-ef3-rev1-stage-picker-20260905`. **금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고.
완전 체크아웃 + 형제 트리 임포트 캐시 씨딩. 에디터 열린 본 트리에서 `--import` 금지.

## 요구 (사용자 원문 14)
F5 디버그 스테이지 키 목록을 "1층 달지·각시탈·포도대장 / 2층 청린귀·지굴왕·거미각시 / …" 처럼 **층 → 보스** 2단으로
깔끔하게 분류. 개발 도구다 — 표시·탐색만 바꾸고 **진입 경로의 스테이지 ID·variant 는 그대로**.

## 현재 상태 (관제탑 확인)
- 소유: `godot/scripts/core/stage_debug_picker.gd`(레지스트리 키 `stage_debug_picker`, 물리 차단 모달 게이트 등재).
  목록은 평면 배열 `{"id", "variant", "name", "desc"}` 12행(1·1-B·1-C·2·3·4·5·6·7·8·10·11), `implemented = stage_id <= 8`.
- **층 → 보스 정본은 FB6-9 착지분**: `tower_ascent_boss_registry.gd` `FLOOR_BOSS_SLOTS`(1~8층 × 3슬롯, 빈 슬롯 null,
  각 슬롯 `slot_id`·`display_name`·`stage`·`boss_id`·`variant`) + 층 제목 `tower_ascent_floor_title_catalog.gd`(12층,
  7로케일). 피커는 이 둘을 **읽어서** 그룹을 만든다 — 피커 안에 보스 이름/층 표를 다시 적지 마라(중복 정본 금지).
  엔딩/4연전(10·11)은 `SPECIAL_FLOOR_ENCOUNTER_SLOTS` 로 별도 그룹.
- 스테이지 매핑 정본(AGENTS): Stage 5 홍련, Stage 6 테트리서, Python Stage 6 네메시스 제외. 어기지 마라.

## 지시
1. 목록 모델을 `[{floor, title, entries:[{id, variant, display_name, implemented}]}]` 로 재구성. 1층은 달지·각시탈·
   포도대장(variant dalji/gaksi/podo), 2층 청린귀·지굴왕·거미각시, 3층 연묘·곰인형·옥토선자, 4~8층 1보스, 10·11 특수.
   `implemented` 는 로스터 `status == STATUS_PORTED` 에서 파생(리터럴 `<= 8` 제거). 미구현 슬롯(null)은 표시하지 않는다.
2. 렌더링: 층 헤더 한 줄("N층 · 제목") 아래 보스 행 들여쓰기. 키 입력(위/아래·숫자·Enter·Esc)과 스크롤은 현행 동작 유지,
   헤더는 선택 불가. 폰트·크롬은 현행 재사용(미술 변경 금지).
3. 진입: 선택 행의 `stage`+`variant` 로 현행 진입 함수 호출 — 호출 인자·ID 매핑 변경 0. 프리웜 분기(`_prewarm_stage*_selected_modules`) 그대로.
4. 씰: `stage_debug_picker_runtime_reset_smoke` 유지 + 신설 씰 1(그룹 모델이 로스터·제목 카탈로그와 일치: 층 수·각 층
   보스 수·variant, 진입 ID 불변, 로스터에 보스를 하나 추가하면 자동 반영). 역방향: 피커에 보스 표를 하드코딩하면 RED.
   CI/pre-push 동시 등재(락스텝).
5. 실창 캡처 1장(F5 목록 전체가 보이는 프레임) + 7로케일 중 en·ja 헤더 1장씩(제목 카탈로그 로케일 타는지).
6. 표준 게이트 전체. `.gd` 편집마다 경고 스캔 `-Paths`.

## 범위 밖
스테이지 진입 로직, 보스 추가, 피커 미술, `implemented` 외 상태 표기 신설.

## 보고
모델 diff 요지, 씰 정/역 라인, CI 등재 diff, 캡처 3장, 브랜치 tip SHA·접촉 경로.
