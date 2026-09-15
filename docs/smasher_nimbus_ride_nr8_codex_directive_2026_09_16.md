# NR-8 — 한미량 근두운비행 개편: 기력 200 소모·12초 지속·드레인 삭제·비행 중 기력 획득·방향전환 패널티 절반 (Codex 지시문, 2026-09-16)

기준선: 본 트리 `595cf3786` 이후 최신 HEAD. **한 세션·한 배치.**
지정 트리 `C:/codex_gate_trees/frame_cost_p1_20260911`(비스파스·완전 시딩) 에 브랜치 `codex/nimbus-ride-nr8-20260916` 을
기준선에서 만들어 체크아웃해 두었다(porcelain 0). 거기서 작업하고 커밋해 SHA 를 보고하라.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**

사용자 결정(2026-09-16): 1) 발동 기력 소모 200. 2) 지속 시간 12초. 3) 비행 중 초당 30 기력 드레인 삭제.
4) 비행 중 패들에 공이 닿으면 기력을 얻지 못하던 것 → 얻도록. 5) 방향전환 패널티 50% 감소.

## 계약
- 소유: `characters/smasher_nimbus_ride_state.gd`(`MIN_GAUGE 80`·`DRAIN_PER_SECOND 30`·`update_input` 드레인/0 착지·
  `get_movement_config` 반전 시 `/ 1.3`), `ball/paddle_bounce_event_router.gd` `_is_nimbus_gauge_gain_blocked`,
  `characters/smasher_skill_config.gd` `nimbus_ride`(cost 0·설명), `hud/smasher_skill_orb_tooltip_renderer.gd` `CONTROL_ROWS["nimbus_ride"]`
  ("기력 30/초"), `core/language_settings_data.gd` 의 nimbus 설명 전 언어(en/zh/ja/es/pt/ru + 툴팁 문구), 근두운 컷인/도움말 문구.
- N1 발동 비용: `cost 200`. 발동 프레임에 기력 200 을 한 번 소모(다른 초식과 같은 채널, `MIN_GAUGE` 는 200 = 비용). 기력 < 200 이면
  발동 거부(기존 거부 피드백 유지). 아이핑/연습모드 예외는 현행 그대로.
- N2 지속: `FLIGHT_SECONDS 12.0`. LAUNCH 시작 기준 12초가 지나면 자동 `_begin_land()`(현행 "기력 0 → 착지" 를 대체). S 더블탭
  도술 착지·A/D 활공·활주 유지락 등 조기 종료 경로는 그대로. 남은 시간은 PW-8 이 옮긴 지속 게이지 바 스택(`sustained_timer_gauge_drawer`,
  키 `nimbus_ride`, 근두운 아이콘)에 12초 → 0 으로 표시한다(지속형 초식 규약; 다른 지속 초식과 같은 스택·같은 앵커).
- N3 드레인 삭제: `DRAIN_PER_SECOND` 소비 제거(상수·분기·"기력 0 착지" 삭제). 결과 dict 의 `special_gauge` 는 입력값 그대로(비용 차감 프레임 제외).
- N4 기력 획득: `paddle_bounce_event_router` 의 `_is_nimbus_gauge_gain_blocked` 게이트 제거(활주 게이트는 유지). 비행 중 패들 히트로
  기력이 평소와 같이 오른다. 구름 잔상/파동 반사(잔상 1회·도술 착지 파동)는 패들 히트가 아니므로 획득 없음(현행).
- N5 방향전환: `get_movement_config` 반전 분기 `/ 1.3` → `/ 1.15`(패널티 30% → 15%, `paddle_turn_decel`·`paddle_accel` 둘 다). 이동속도 +80% 무변.
- 문구: 설명 "구름을 타고 12초 동안 자유롭게 이동합니다(기력 200). W/S 상승/하강. 이동속도 80% 증가, 방향전환 15% 느려짐. 비행 중
  한령탄·건곤환문 봉인. 공을 받아치면 기력을 얻습니다…" 취지로 ko 를 먼저 쓰고 en/zh/ja/es/pt/ru 동기(문구=다국어 동기화 규칙).
  툴팁 행 "기력 30/초" → "12초 · 기력 200". 한국어 카피에 엠대시 금지, 존댓말.
- 씰: `smasher_nimbus_ride_smoke` 개정(드레인 없음·12초 자동 착지·200 미만 거부·200 소모·툴팁 문구), 라우터 씰(비행 중 패들 히트
  기력 획득 = positive control, 활주 중 차단 유지), 지속 바 스택 씰(nimbus 키 등록·12초 잔여), 반증 3(드레인 복원 → RED, 획득 게이트
  복원 → RED, 12초 미착지 → RED). 다국어 씰(`language_settings_*`)·컷인 씰 갱신.
- 게이트: focused 스모크·`run_headless_load_check.ps1`·`run_warning_scan.ps1 -Paths`·`git diff --check`·CI/pre-push 락스텝·
  Vulkan 캡처 1(비행 중 지속 바 표시). 보고: SHA·씰·반증·캡처·가정.
