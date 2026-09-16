# PW-11-b 물리 컨텍스트 빌드 회귀(HUD 장애물 3중 재빌드) 후보 — 2026-09-16

## 상태와 범위

- 상태: `review_pending`. 관제탑 착지 대상인 격리 후보이며 본 트리 파일은 편집하지 않았다.
- 기준선: `c5fa8ddc8` (PW-11-a 착지 직후). 브랜치: `claude/pw11b-physics-context-cache-20260916`.
- 지정 트리: `C:/codex_gate_trees/ember_top_hud_consolidation_20260911` (639fdcd03 착지 트리 재사용,
  `read-tree -m -u 639fdcd03 c5fa8ddc8` 로 이동, 임포트 캐시 9,193 유지, LFS 유령 M 외 porcelain 0).
- 범위: `physics.player_control.build_config` / `physics.ball.build_context` /
  `physics.boss_ai.build_context` 세 라벨. HUD 이중 드로우(PW-11-a, c5fa8ddc8)는 제외.

## 진단

세 라벨이 9/13 청정 판(238/121/181 = 540us) 대비 3배가 된 원인은 세 컨텍스트가 **각자** 매 물리
프레임 `HudObstacleContext.build` + `HudObstacleLayout.build_obstacles` 를 돌린 것이다
(245eab425 공 범퍼, 7e15a932a 로프 → 플레이어 config·보스 AI 각각 `HudRopeContext` 인스턴스).
실제 재빌드는 키가 막지만 **키 자체**가 무거웠다(같은 S1 세린 owner 로 직접 반복 호출, us/회):

| 구성요소 | 비용 |
| --- | --- |
| `HudObstacleContext.build` 키 평가(캐시 히트) | 108~172 |
| ├ 층 상태/렌더러 모듈 `str()` 연결 18회 | 26~38 |
| ├ 모듈 조회 18회 + 렌더러 rect 해시 11회 | 16 + 12 |
| ├ 액티브 아이템 슬롯 용량 질의(퍽 유효 레벨 callv 사슬) | 27~32 |
| ├ 수호령 `is_companion_active` | 7~12 |
| `HudObstacleLayout.build_obstacles` 키(geometry/cards 해시) | +48 |
| `HudRopeContext.apply` 1회(위 둘 포함) | 134~198 |

즉 소비자당 150~200us × 3 = 450~600us 가 매 프레임 순수 키 재평가였다.

## 구현

- 새 모듈 `scripts/hud/hud_obstacle_frame_cache.gd` (레지스트리 `hud_obstacle_frame_cache`,
  `battle_boot_warmup_plan` `ball_runtime` 그룹에서 프리웜): `Engine.get_physics_frames()` +
  owner id + 폭/높이/층으로 게이트해 프레임당 최대 1회만 컨텍스트 키를 평가하고, 컨텍스트 인스턴스가
  그대로면 레이아웃 키 평가도 건너뛴다. `invalidate()` 로 같은 프레임 강제 재평가.
- `ball_update_context`: 공유 캐시가 있으면 `hud_obstacle_layout`/`hud_obstacle_context` 를 공유
  빌더로 다시 묶는다(1층 HUD 타격 피드백 드로어가 `get_cached_obstacles()` 로 같은 목록을 읽는다).
- `hud_rope_context`: 공유 캐시의 목록으로 로프를 거르고, 키의 레이아웃 식별자에 `S/L` 출처를 넣는다.
- `battle_hud_obstacle_context`: 모듈 정체성 서명을 `str(Object)` 연결 대신 인스턴스 id 정수 접기로,
  대상 모듈을 **현재 층**의 카드 레일 상태/렌더러로 한정(HUD 드로어 `build_hud_obstacle_cards` 가
  현재 층으로 렌더러를 고르므로 의미 동일). 변경 감지 의미(모듈 교체·rect 변화 → 재빌드)는 그대로.
- 픽스처 레지스트리(캐시 모듈 없음)는 종전 로컬 빌더 경로 그대로라 기존 씰 무변.

## 실로드아웃 하네스 전후 수치

하네스: `tools/pw11b_physics_context_cost_probe.gd` — M7 실 S1 프로브와 같은 부트(세린, 탑 시작 카드,
podo, entry1 초식/무공, 시드 549586487, 입력 주입 자동 플레이어). 전투 프레임의 배틀 퍼프 로거 샘플 증분
20초 평균. 격리 APPDATA. `floor` = 로프/범퍼 경로를 통째로 끈 임시 토글(이 레인이 닿을 수 있는 하한).
같은 세션에서 after→before 순으로 짝지어 실행(같은 머신 상태에서도 ±20~30% 편차가 있어 짝 비교만 유효).

| 실행 | cfg | ball | ai | 합 |
| --- | --- | --- | --- | --- |
| before headless #1 | 542.5 | 447.3 | 563.3 | 1553.1 |
| after headless #1 | 397.2 | 160.6 | 233.1 | 790.9 |
| before headless #2 | 468.5 | 408.5 | 501.8 | 1378.8 |
| after headless #2 | 448.2 | 212.4 | 306.9 | 967.4 |
| before headless #3 | 438.7 | 367.5 | 455.7 | 1261.9 |
| after headless #3 | 398.3 | 189.5 | 276.3 | 864.1 |
| floor headless | 214.4 | 162.7 | 236.1 | 613.3 |
| before windowed(Vulkan) | 378.0 | 298.2 | 377.1 | 1053.2 |
| after windowed(Vulkan) | 332.9 | 150.4 | 225.2 | 708.5 |
| floor windowed(Vulkan) | 186.4 | 134.6 | 199.9 | 520.9 |

- 짝별 합 감소: −49% / −30% / −32% / −33%(윈도우). 헤드리스 중앙값 1379 → 864.
- `ball`·`ai` 는 floor 수준으로 복귀. 잔여는 `cfg` 의 +150us = 프레임당 1회 남는 컨텍스트 키 평가
  (첫 소비자가 부담; 용량 질의 27~32 + 수호령 9 + 현재 층 조회/해시 ~15 + 나머지).
- **≤ 540us 는 이 레인으로 못 닿는다**: 로프/범퍼 경로를 통째로 꺼도 floor 가 613(헤드리스)/521(윈도우)
  이고, 이는 9/13 이후 세 빌더에 들어간 다른 성장(폭 전파·와이드 이동 배율·원숭이/이벤트 식별 등)의
  몫이다. 남은 150us 를 더 깎으려면 용량 질의를 퍽 서명 뒤로 캐시하거나(유효 레벨 보너스 원천이 많아
  이번엔 보류) 렌더러 쪽 rect 리비전 카운터(Codex HUD 레인)가 필요하다.
- 캐시 계수: after 20초 동안 `resolve_count` ≈ 프레임 수(1199~1280), 실제 컨텍스트/레이아웃 재빌드
  2~30회(카드 셔플·쿨다운 표시 변화).

## 게이트

- 씰 `tests/hud_obstacle_frame_cache_smoke.gd` GREEN + 반증 3건 RED(프레임 게이트 제거 → 5 RED,
  로프 컨텍스트 공유 우회 → 4 RED, 프리웜 항목 제거 → 2 RED).
- 관련 스모크 21/22 GREEN: 장애물 레이아웃·공 반동·이벤트 프로세서·페이로드·눌림·클러스터 탈출·게이지
  환급·카드별 범퍼·로프 리졸버·플레이어/보스 로프·루트 조준 게이트·전층 카드 콜라이더·바나나 미끄럼·
  와이드 이동 배율/플레이어 열·건곤환문 앵커/흡입·3·4층 와이드 HUD·보스 가드율.
- 기준선 RED 2건(HEAD 파일로 재현): `stutter_b_boot_warmup_smoke`(근두운 키),
  `stage1_boss_card_reencounter_prewarm_smoke`(달지 렌더러 조기 생성). 별건.
- 헤드리스 로드 체크 GREEN, 터치 파일 경고 스캔 0건, `git diff --check` 0.
- CI/pre-push 목록 lockstep 추가: `hud_obstacle_frame_cache_smoke`.
- 부수 관찰: 격리 트리 헤드리스 로드 체크가 공유 `user://` 의 탑 세이브를 `combat_node_encounter` 로
  거부·격리 이름으로 옮겼다(pid 25900). 그 세이브는 사용자 게임이 2초 뒤 쓴 tombstone(generation 6205)
  으로 이미 폐기된 상태라 실효 손실은 없다. 공유 user:// 비격리 위험은 기존 등재 사항.
