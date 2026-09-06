# 지시문 불씨(ember) 표현 — 전투 시작·라운드 종료 차감 연출·마지막 불씨·지도 표시·정산 요약 (Claude, 배치 2)

> **초안 · 미발행.** 기획서 `docs/ember_run_life_design.md` 확정 전에 뽑은 초안이다. 세션에 전달하지 말 것. 확정 후 기획서 기준으로 재발행한다.

발행: 관제탑 2026-09-07. 짝 지시문(규칙·상태 필드): `docs/ember_run_life_rules_codex_handoff.md`(Codex, 배치 1). 이 배치는 **표시만** 담당한다.
판정·차감·회복은 배치 1 필드를 `get()` 으로 읽기만 한다. 사용자 결정(9/7): 스코어보드 LED 는 그대로 두고, 라운드 종료 뒤 왼쪽 플레이어·오른쪽
보스의 잔여 불씨를 보여 주며 진 쪽 불씨 1개가 꺼지는 연출을 넣는다. 관제탑 추천(사용자 승인): 개수 아이콘 나열 + 숫자 병기, 런 종료 화면은
기존 정산 화면 재사용.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `claude/ember-round-presentation-20260907`(형제 트리 임포트 캐시 씨딩, 트리당 Godot 1개).
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고. 레인 플래그 있으면 Godot 게이트 대기.

## 읽는 상태 (배치 1 이 레지스트리 `ember_run_life_state` 로 게시, 없으면 아무것도 그리지 않는다)
`rules_active:bool`, `player_current/player_max/boss_current/boss_max:int`, `last_event {side, from, to, msec, kind}`, `last_ember_both:bool`,
`battle_started_msec:int`. Codex 착지 전에는 **`get()` 기반 스텁 객체(맨 RefCounted 에 필드만 실은 픽스처)** 로 개발한다.
★ 생산 런타임을 상속한 픽스처에 같은 필드를 **재선언하지 말 것** — 배치 1 착지 후 "member already exists in parent class" 파싱 오류가 난다
(9/7 세린 표식 씰 사고). 필드 부재 레그도 맨 RefCounted 로 만든다.

## 표현 목표 (원칙: 선 하나·사각형 하나로 때우지 말 것 — `feedback_godot_vfx_no_cheap_stroke_outlines`)
1. **불씨 아이콘 2종(절차 베이크)**: 플레이어 = 푸른 도깨비불(백청 심지 + 청록 헤일로), 보스 = 붉은 불(주홍 심지 + 적갈 헤일로). LED 좌 파랑·우 빨강과
   같은 편색. 흔들림은 프레젠테이션 시간 sin 기반(게임플레이 RNG 0). 조각: 불꽃 본체(3 프레임 흔들림 아틀라스 1장)·헤일로·연기 한 줄기·불티 4점.
   4점 텍스처 쿼드는 `draw_primitive`(GRT-066), 발광은 배틀 캔버스에 드로 단위 블렌드가 없으니 밝은 MIX 워시(프리멀티 없음, GRT-065 비해당).
2. **전투 시작 1회**: 첫 서브 대기 창에 좌 플레이어(최대 14개 나열 + 숫자 `현재/최대`), 우 보스(최대 8개 + 숫자). 차감 없이 등장 0.15초 스케일 인,
   1.2초 뒤 페이드. `battle_started_msec` 로 판정.
3. **라운드 종료 차감**: 득점 직후 서브 대기 창(`serve_wait_indicator_renderer` 가 "플레이어 서브" 를 그리는 창)에 같은 배치로 표시. `last_event.kind == "round"`
   이면 진 쪽 마지막 불씨가 0.25초 흔들리다 꺼지고(본체 알파 → 0, 연기 0.5초 상승, 불티 4점 흩어짐) 숫자가 `from → to` 로 롤다운. 이긴 쪽은 0.2초 밝아짐.
   전체 1.2초. **서브 입력이 들어오면 즉시 닫히되 숫자는 이미 `to` 로 확정** 되어 있어야 한다(연출 상태 머신이 논리 값과 분리).
4. **마지막 불씨**: `last_ember_both` 가 true 로 바뀌는 프레임에 기존 연장전 배너(`serve_wait_indicator_renderer.gd` `DEUCE_ENTRY_*`, 미니 듀스
   불꽃 렌더러 `scoreboard_top_mini_deuce_*`)를 재사용해 "마지막 불씨!" 표시. 7언어 카피 동기화, 한국어 엠대시 금지. 새 자산 없음.
5. **0 도달**: 꺼짐 연출을 끝까지(0.8초 정지 포함) 보여 준 뒤 기존 승리/패배 흐름. 배치 1 이 `ember_presentation` 의 `is_final_extinguish_active() -> bool`
   을 `has_method` 게이트로 최대 900ms 기다린다 — 이 메서드를 **정확히 이 이름·인자 0** 으로 노출(GRT-048).
6. **지도 화면**: 상단(LED 아래, 층 제목 크롬과 겹치지 않는 자리)에 `불씨 현재/최대` 상시 표시(아이콘 1 + 숫자). 전투 노드 아이콘에 보스 불씨 수 배지
   (`TowerAscentTuning.ember_for_node(kind, floor, enraged)` 정적 질의, 배치 1 제공). 배지는 절차 드로우(작은 붉은 불씨 + 숫자), 노드 클릭 히트 rect 무변경
   (GRT-022 공유 레이아웃 빌더 함정: 그린 자리와 클릭 자리 분리 금지).
7. **정산 화면**: 기존 `defeat_settlement_screen` 에 "남은 불씨 n / 회복 m / 잃음 k" 요약 줄 1개(런 상태 이력 집계, 배치 1 API). 새 화면 없음.
8. **LOD**: 정적 HUD LOD·고주사 LOD 는 연기·불티·흔들림 생략, 본체·숫자 유지(UI-004).
9. **예산**: 연출 창(≤1.2초) 동안 draw ≤ 30(아이콘 22 + 연기·불티·숫자), 비활성 0. 베이크는 부트 스텝 선두(스코어보드 프리웜 사다리 또는
   `battle_boot_resource_prewarm_controller` 스텝 추가), draw 할당 0, 부트 소유자 등록(GRT-063). deps 빌더에 키를 추가하면 프리웜 키 목록도 추가(GRT-042).
10. **정리**: 득점·서브 대기·라운드 재시작·리셋·취소·전투 종료에서 연출 상태 즉시 0(GRT-062). 진행 중 연출은 다음 랠리로 새지 않는다.

## 지시
1. 신설 `scripts/hud/ember_presentation_texture_cache.gd`(베이크·프리웜), `scripts/hud/ember_round_presentation.gd`(상태 머신 + 드로어),
   `scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd`(지도 상단·노드 배지). 호출은 서브 대기 인디케이터와 같은 드로우 순서 자리,
   지도는 `tower_ascent_flow_renderer` 의 층 제목 크롬 **앞**(아래 겹). 기존 `serve_wait_indicator_renderer`·듀스 렌더러는 재사용만, 파일 접촉 최소.
2. 씰 `ember_round_presentation_smoke`: 필드 부재 → draw 0, 전투 시작 표시, 차감 이벤트 → 상태 머신 단계별 draw 수(≤30), 서브 입력 스킵 후 숫자 확정,
   마지막 불씨 배너 트리거 1회, `is_final_extinguish_active` 홀드 창, LOD 축소 분기, 리셋 후 0, 프레젠테이션 RNG 만 사용(게임플레이 RNG 스냅샷 불변),
   재베이크 0 receipt, 지도 배지 히트 rect 불변. 역방향: 정리 훅 제거 시 다음 랠리 잔존 RED, 홀드 메서드 이름 변경 시 배치 1 대기 0 RED.
   CI/pre-push 등재(현재 434, 락스텝).
3. 캡처(Vulkan 760×750·2020×1246): 전투 시작 표시, 차감 중간 프레임(꺼지는 순간), 마지막 불씨 배너, 0 도달 정지, 지도 상단+노드 배지, 정산 요약 줄.
   연속 30프레임 gif 가능하면 첨부.
4. 효과음: 꺼지는 소리 1종. 사용자 WAV 가 오면 사운드작업1 인테이크 도구(착지 후) 로 편입, 없으면 기존 `game_audio.play_round_defeat` 계열 재사용.
   원샷이라 루프 정리 등록 불필요.

## 범위 밖
판정·차감·회복·상점·보상(배치 1), 불씨 퍽/아이템, 스코어보드 LED 개편(사용자 결정: 그대로), 정산 화면 재디자인.

## 보고
draw 수 표(단계별), receipt, 씰 정/역 라인, 캡처, 브랜치 tip SHA·접촉 경로, 배치 1 과의 필드 계약 준수 여부.
