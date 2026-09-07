# 지시문 불씨 배치 1 rev2 — 저장 스모크 2 회귀(P1)·2불씨 페이즈 종료 정책(P2)·R1 병합(청사진 캐시) (Codex)

발행: 관제탑 2026-09-08. 대상: `codex/ember-run-life-rules-20260907` tip `fd1575e7b`(rev1). rev1 은 결함 1~3(페이크 63 전수·경제 씰·드로우 deps)을 닫았고
관제탑 검수에서 통과했다. 그러나 rev1 은 `486f737de` 를 병합한 시점의 지시문(1~3절)만 반영했고, 그 뒤 붙은 4~6절(코덱스 착지 전 리뷰 P1·P2·R1 병합)은 미반영이다.
관제탑 클린 트리 검수(나이틀리 스냅샷 b1aa3b84a + 후보 오버레이, 씰 33종): **CI 등록 씰 2건이 불씨 기본값(on)에서 RED** 라 이대로는 착지 불가.
같은 브랜치 위에 rev2 커밋. 본 트리 편집·통합·푸시 금지. 레인 가드 준수(플래그가 자주 서니 기동 직전 재검사에 맡기고 차단된 씰만 재실행).

## 1. [P1] 저장 스모크 2건 — CI 등록 씰이 기본값에서 RED (착지 차단 사유)
- `tests/tower_ascent_snapshot_recovery_smoke.gd`: "tower defeat must consume one run-local retry / retry continuation must execute exactly once / retry must consume
  exactly one run-local gem" RED. `tests/tower_event_combat_lifecycle_smoke.gd`: "defeat must preserve outcome and open the existing retry prompt / same defeat must not
  reopen or count twice / confirmed retry spends one run gem and resumes at source event / result acknowledgment must invoke existing continue callback once" RED.
  둘 다 보석 컨티뉴를 기대하는 기존 계약이며 불씨 모드가 컨티뉴를 끄니 깨진다. 기준 HEAD 에서는 PASS.
- 수리: **기존 단언은 `TOWER_ASCENT_EMBER_RULES=0` 픽스처(OS.set_environment 로 씰 안에서 설정·복원; 플래그는 환경 변수를 매 호출 읽음)로 보존**하고,
  불씨 on 레그를 추가한다 — 패배 시 컨티뉴 프롬프트가 열리지 않고 정산으로 가며 보석은 소비되지 않고 콜백은 1회. 단언 삭제 금지.
- 전체 FlowOwner 스냅샷 왕복: 신규 씰이 RunState 만 복원하는 `ember_run_life_rules_smoke.gd:303/322` 를 **지도 전환·노드 모달·정산·이벤트 전투** 네 경계 각각에서
  `export_persistable_snapshot → 새 FlowOwner.restore_snapshot → 진행 재개` 로 확장: 현재치·최대치·게임플레이 층값·층 전환 지급 이력·카드 구매 횟수/이력 유지, 층 +2
  재지급 없음(ROUTE_AIM 은 저장 불가 경계라 대상 아님).

## 2. [P2] 2불씨 보스의 페이즈 종료 정책
- 환산(`get_boss_phase_score`)은 맞다. 그러나 `stage2_arachne_boss_state.gd:226` 은 종료 득점에도 `rage_pending` 을 예약하고 `stage4_ponk_runtime_coordinator.gd:121` 은
  종료 여부를 전달하지 않는다. **정책: 승리 확정 득점(종료 득점)에서는 새 페이즈 예약·실행 금지.** README GRT-053 표에 "종료 우선/예약 허용" 열을 추가하고 소비자
  (stage2 아라크네·청린귀 위기·두더지, stage3 쿠로미, stage4 퐁크 맵/환영, stage6 테트리서, stage7 아카무, stage8 미노타우로스)에 반영. 수치 재튜닝은 계속 보류.
- 씰: 2불씨 보스에서 마지막 득점 → 결과 화면 → 다음 전투까지 pending 페이즈·FX 정리(현재 `ember_run_life_rules_smoke.gd:220` 은 3불씨 퐁크 맵·아카무만).

## 3. R1 병합 — 관제탑이 착지용으로 풀어 둔 형태를 그대로 채택
- 본 트리 HEAD 는 R1 착지(`e0eeeba2a` 지도 생성 7단계 분할·청사진 캐시, `58f9d9568`) 뒤다. rev2 는 **HEAD(`b1aa3b84a` 이후)를 브랜치에 병합**한다.
- `tower_ascent_map_generator.gd`: 후보의 구 `generate()` 말미 훅은 R1 에서 사라진 자리다. 관제탑 병합본대로 옮긴다.
  ```gdscript
  # _tower_generation_inputs(): 캐시 키 마지막 원소에 플래그 추가
  		TowerAscentTuning.NORMAL_BOSS_ENRAGED_CHANCE,
  		# 불씨 규칙 on/off 는 청사진의 boss_ember 유무를 바꾸므로 캐시 키에 넣는다(코덱스 리뷰 3).
  		preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd").is_ember_rules_enabled()]
  # prewarm_tower_step() stage 6: 무결성 통과 뒤, 청사진 공개 전
  			if valid:
  				graph["integrity"] = integrity
  				# 불씨: realm 분리·무결성 뒤, 청사진 캐시 공개 전에 1회 배정. 캐시 반환은
  				# deep copy 라 재배정되지 않는다(생성 시 고정, 배지·저장 스냅샷 동일 값).
  				if bool(key[5]):
  					TowerAscentTuning.seed_node_embers(graph, map_seed)
  ```
- `tests/feedback23_r1_static_cache_smoke.gd`: 91f719e5e 기준 해시는 불씨 이전 청사진이라 기본값(on)에서 "graph parity"·"cannot poison blueprint" RED. 관제탑 개정대로
  `_run()` 첫머리에서 `OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")`(이전 값 보관), 끝의 `Audition.debug_clear_enabled_override()` 뒤에 복원. 불씨 on 청사진은
  신규 씰이 봉인(`boss_ember` 가 생성 시 고정되고 캐시 반환에서 재배정되지 않음을 단언).
- F 수정5(`dad7875e8`)는 아직 미착지. `godot/tools/run_stutter_f_probe.ps1` 은 `-SamplesOnly` 와 `--ember-rules` 가 공존하는 인자 처리로 정리(착지 시 관제탑 3-way).

## 확인된 통과(재작업 불필요)
관제탑 클린 트리 33종 중 30 GREEN: 판정·차감·캐리오버·경제 씰·페이크(승리 하이라이트·세로 슬라이스·F9 라우터)·프리웜 키·R1 청사진(개정 후)·지도 생성·기회 보석
패배(재실행 후)·상점·훈련·샘터·엔딩·정화 노드(선재 RED 제외). 접촉 .gd 경고 0(rev1 보고 기준). 선재 RED 2(`tower_ascent_rest_node`, `tower_reward_pick_upgrade_rework`)는
기준 HEAD 재현으로 분리 유지.

## 보고
P1 두 씰의 off/on 레그 라인, 네 저장 경계 왕복 라인, 보스별 종료 정책 표, R1 병합 후 청사진 씰 라인(off parity + on 고정), rev2 tip SHA·접촉 경로.
