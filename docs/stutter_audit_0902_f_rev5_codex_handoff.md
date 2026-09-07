# 지시문 끊김조사 0902 배치 F 수정5 — S4 라운드 재시작 1.9초 정지(F-PROD-05)와 부트·인트로 ≥250ms 창 (사용자 F5 체감 판과 병행)

발행 2026-09-07 (관제탑 Claude). 대상 Codex. 선행 = F 수정4 보고서 `docs/stutter_audit_0902_f_rev4_followup_20260906.md`.
관제탑 착지: 런타임 `9d28bbb17`(계측기 display 캐시·입력/overflow/로그 수리·S5 실제 반경 캐시·트레이스), 도구·보고서 `2f02f5414`.
관제탑 판정: **S1~4 더블링 수용 기준 통과**(레그별 12/12 <15%, 합산 S1~3 0/177·S4 2/176. S4 의 177 미달 1창 = 아래 정지 창이라 비율이 아니라 정지 항목으로 다룬다).
정지(F8) 는 미통과: S4 라운드 재시작 1,900ms.

## 0. 상태 (정확히)

- 측정 소스 b4b0cf4ff 에는 FB23-C/D/E 착지분이 없었다. 착지 조합(HEAD 2f02f5414 이후)의 정본은 다시 재지 않았다. 사용자 F5 체감 판(플래그 전부 OFF)이 그 확인이다.
- 성능 플래그 5개(perf_log·samples·live_gate·victory_highlight 2)는 관제탑이 `D:\tmp\stutter_audit_0902\flags_off_for_f5_*` 로 옮겼다. 사용자 판이 끝나기 전에 되돌리지 마라.
- 본 트리 env RED: `battle_field_fx_scope.gd:30`(타세션 미추적) 컴파일 연쇄, FB23-D `d2_panel_imagegen_c01.png` 임포트 캐시 부재. F 범위 밖(기록만).

## 1. 요구

### F5-1 — F-PROD-05 (차단급)

`battle_scene_match_event_driver.gd:60 → battle_scene_match_flow_driver.gd:58 handle_round_restart() → _get_match_flow_deps(registry)` 의 1,900ms.
그 안의 콜드 생성 주인을 라벨로 지목(무엇이 처음 만들어지는가) → 부트/전환 준비 목록으로 이관 → 역픽스처 RED → S4 라운드 재시작 하네스 전·후 교차 2쌍(≤8ms).
GRT-003(핫패스 lazy init) 계열이면 GRT 증보 후보로 기록. 결과 화면·라운드 리셋의 동작 동일성(점수·RNG·연출 순서) 씰.

### F5-2 — 부트·인트로 포함 ≥250ms 창 (HIGH)

보고서 표의 modules_draw_runtime·battle_frame_flow_controller·S2 stage2_playfield 준비. 각 최대 ms 와 주인을 표로, 부트 사다리 안에서 분할(24ms 협력식) 또는 선행.
씰: 부트·종료 포함 전체 로그 ≥250ms 창 S1~4 각 ≤1(레그 2개). 프리웜을 첫 사용으로 미루지 말 것.

### F5-3 — 정리 (MEDIUM)

F7 은 종료: 사용자 F5 체감 판이 대체한다(보고서에 그렇게 기록). (b) 보상 카드는 유예 유지. F-VIS-01·F-PROD-04 는 별건 목록 유지.
계측 라벨 중 정본 오버헤드에 들어가는 것이 있으면 목록으로 보고(제거는 관제탑 결정).

## 2. 하지 말 것

수정4 §2 유지. 레인 = 토큰 프로토콜, 03:00~나이틀리 종료 사이 금지, **사용자 F5 체감 판 중에는 측정 창을 열지 말 것**(관제탑이 시작/끝을 알린다).
옮겨 둔 플래그 복원 금지. 타원 재시도·698 재적용 금지.

## 3. 회신 / 4. 트리 위생

F-PROD-05 주인·전후 표, 부트 정지 표, 게이트 최종 라인. 확정/유예/차단/미검증. 편집 sparse(`bosspong_stutter_f_rev5_<tip>`), 측정은 G 게이트(HEAD 정확 갱신).
