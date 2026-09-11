# 배치 D2 — 실판 판정 자동화: 플레이 로그 한 줄 명령으로 판정표

관제탑: `bosspong-c4`. 발행 2026-09-12. 선행 조건 없음. **레인 불필요**(Godot 을 띄우지 않는다).
격리 브랜치에 커밋해 SHA 를 보고하고, 본 트리는 편집하지 마라. 착지는 관제탑이 한다.

## 왜

오늘(9/11~12) P2·S5·M5·M6·M7 의 실판 판정은 전부 관제탑이 `D:/tmp` 의 손 스크립트와 awk 로 했다.
플레이 한 판이 끝날 때마다 사람이 돌려 읽어야 결과가 나온다. 그 사이 다른 레인의 착지가
필러 HUD 를 +0.5ms 무겁게 만든 것도 두 판을 손으로 대조해서야 알았다. 관측기는 계측까지는
됐고 **판정과 대조가 자동이 아니다.** 이 배치가 그 마지막 조각이다.

## 요구

### 1. 분석기 `godot/tools/analyze_live_play.py` (표준 라이브러리만, `py -3`)

입력: 로그 경로 1개(기본값은 `%APPDATA%/Godot/app_userdata/pingfighter/logs/godot.log`)와
선택적 기준선 로그 1개(`--baseline`). 5MB 로그를 5초 안에 처리한다.

출력(사람이 읽는 표 + `--json` 으로 같은 내용):

1. **세션 신원**: Godot 버전, 렌더러/디바이스 줄, 캐릭터·스테이지 집합, `[BattlePerf-Loadout]`
   진입 목록(entry·char·stage·active_slots·pet·equipped_player_skills·**신화/패시브 아이템** — 3항 참조).
2. **정본 더블링**: 스테이지×캐릭터별로 유효 창(`00.playfield_frame_total n ≥ 100`) 중
   `process.shell.delta max ≥ 27,776us` 인 창의 비율. 메타 제외 라벨 7종(아래) 중 하나라도
   `max > 1,000us` 인 창은 제외한다. 창 수·더블링 수·비율·flow/playfield 평균·n<100 창 수(정지
   블라인드 스팟)·정지급 창(≥60,000us) 수를 함께 낸다. 이 규칙은 관제탑 정본
   (`feedback_frame_drop_official_metric_and_attribution`)과 같아야 한다.
   메타 제외 라벨: `draw.scene.tower_reward_pick`, `draw.scene.tower_fullscreen_map`,
   `physics.update_driver.scoreboard_result`, `physics.frame_flow.victory_highlight`,
   `draw.scene.reward_external_modal`, `process.frame.stage_transition_loading`, `process.frame.intro`.
3. **득점 창**(`physics.score_event.match_flow.controller` 가 있는 창): 수·더블링·라벨 밖 잔여
   (`shell.delta − process.total − physics.total − draw.total`) 중앙값·`process.frame.combat_capture`
   max 와 하위 라벨 max·`physics.score_event.victory_highlight_record` max·
   `process.frame.victory_highlight_promotion` avg/max.
4. **영수증**: `[ResultTexturePrewarm]` 의 로딩 키 목록, 득점 phase 에서 `threaded_requests>0` 인
   건수/전체, 각 로딩 진입 뒤 첫 유효 창의 `process.frame.result_texture_prewarm max`.
5. **더블링 창 귀속**: 스테이지×캐릭터별로 더블링 창마다 최대 max 라벨(총계·shell·frame_controller·
   update_driver·frame_flow·callback·battle_scene·playfield/pillar 총계 제외)을 뽑아 라벨별 창 수와
   평균 max 를 표로. draw 하위(`draw.*`·번호 라벨·`actors.*`·`stage*.pillar.*`)만 따로 한 번 더.
   그리고 더블링 창 vs 정상 창의 shell/잔여/draw/physics max 중앙값.
6. **기준선 대조**(`--baseline` 있을 때): 같은 스테이지×캐릭터의 유효 창에서 라벨별 avg 를
   양쪽 창 수 ≥ 50 인 라벨만 Δ 로 정렬. `+0.3ms` 이상은 `REGRESSION?` 표시. 부트/인트로/프리웜
   라벨은 제외.
7. **판정 줄**: `godot/tools/live_play_policy.json` 의 항목마다 PASS/FAIL/UNOBSERVED 를 낸다.
   초기 정책(관제탑 값):
   - P2: 득점 영수증 threaded>0 = 0 · 첫 창 result_texture_prewarm max < 2,000us
   - S5: 득점 창 더블링 ≤ 30% · combat_capture 하위 라벨 어느 것도 단일 프레임 4,000us 초과 없음
   - M6: victory_highlight_record max < 1,000us · promotion max ≤ 2,000us
   - M7: viper S1 유효 창 더블링 ≤ 20% · `physics.player_control.controller`+`physics.ball.controller`
     avg 합 ≤ 500us
   - M5: `paddle_bounce.post_hit.air_strike` avg ≤ 100us · `physics.items.mythic_total` avg ≤ 200us
   UNOBSERVED 는 그 라벨/창이 로그에 없을 때다. 0 으로 적지 마라.

### 2. 래퍼 `godot/tools/run_live_play_report.ps1`

- **로그를 먼저 복사**한다: `D:/tmp/live_play_reports/<yyyyMMdd_HHmmss>/godot.log` 로 복사한 뒤
  그 사본만 읽는다. 실사용 로그는 절대 쓰거나 지우지 않는다(8/14 사고 규칙).
- 회전된 로그(`godot<timestamp>.log`)도 `-Log` 로 지정할 수 있고, `-Baseline` 으로 이전 사본을
  지정한다. 기본 기준선은 같은 캐릭터로 기록된 직전 사본이다(없으면 대조 생략).
- Godot 을 띄우지 않으므로 레인·`-AllowDuringPlay` 와 무관하다. 종료 코드 0(전 항목 PASS/UNOBSERVED),
  1(FAIL 있음), 2(로그 파싱 불가). 마지막 줄에 `LIVE_PLAY_REPORT exit=<n> report=<경로>`.

### 3. 로드아웃 스냅샷 확장 (`battle_perf_loadout_snapshot.gd` 또는 그 소유자)

`[BattlePerf-Loadout]` 에 **장착 신화 아이템 id 목록·보유 패시브 아이템 id 목록·수호령 id 와
레벨·퍽 유효 레벨 요약**을 추가한다. 기존 키는 유지한다. 오늘 `mythic.soul_burst` 0.78ms/프레임을
로그에서 역추적해야 했던 것이 이 결손 때문이다. 씰: 실제 런타임 상태에서 스냅샷을 찍어 그 키들이
채워지는지, 아이템이 없을 때 빈 배열인지 단언한다.

### 4. 씰·등재

- `godot/tools/tests/test_analyze_live_play.py`: 합성 소형 로그 픽스처로 (a) n<100 제외,
  (b) 메타 라벨 1,000us 초과 제외, (c) 임계값 경계 27,776us 정확히 = 더블링·27,775 = 아님,
  (d) 잔여 계산, (e) 영수증 계수, (f) 기준선 Δ 정렬, (g) 정책 PASS/FAIL/UNOBSERVED 분기.
  각 항목에 역방향 레그.
- pre-push·CI 의 python 스텝(`test_frame_cost_p1.py` 와 같은 자리)에 락스텝 등재.
- 접촉 `.gd` 경고 스캔, headless load, `git diff --check`.

### 5. 실로그 재현 검증 (필수)

`D:/tmp/live_play_20260910_loadout/` 의 실로그로 오늘 관제탑 수치를 **그대로 재현**해야 한다.
아래 값이 나오지 않으면 규칙이 다른 것이다.

| 로그 | 기대값 |
|---|---|
| `run8_2029.log` | 정본 S1 19.57% (230창 중 45)·S2 11.25% · 득점 창 47 중 더블링 7 · viper S1 유효 창 93, 더블링 39.8% |
| `run9a_0218.log` | 정본 S1 6.90%·S2 4.11%·S3 48.89%·S4 10.19% · viper S1 유효 창 181, 더블링 13.8%, player_ctl+ball_ctl 합 ≈ 649us · 득점 창 67, threaded>0 = 0 |
| `run10_hanmiryang.log` | 정본 S1 58.21%·S2 73.13% · smasher S1 유효 창 113, 더블링 58.4% · 득점 창 20 중 13 |
| `run8_current.log` | 득점 영수증 threaded>0 = 1건(dalji 승/패 2장) — P2 rev1 이전 로그라 정책 P2 는 FAIL 이어야 한다 |

기준선 대조 예: `run10_hanmiryang.log` 를 `--baseline run8_2029.log` 로 돌리면 smasher S1 에서
`draw.frame.battle_scene +1.38ms`·`draw.scene.playfield +0.84ms`·`stage1.pillar.hud_scene +0.44ms` 가
상위에 나와야 한다.

## 참고 구현

관제탑 손 스크립트 `D:/tmp/live_play_20260910_loadout/analyze_live.py`(정본 더블링)와
`label_cost.py`(라벨 비용). 읽어도 되지만 그대로 복사하지 말고 위 규칙대로 다시 써라 — 손 스크립트는
출력 인코딩이 깨져 있고 항목 3~7 이 없다.

## 착지

격리 브랜치로 작업하고 본 트리는 편집하지 마라. 커밋해 SHA 를 보고하라. 게이트는 접촉 파일 경고
스캔, headless load, python 씰, `git diff --check`. 실사용 로그 경로는 읽기만 하라.
