# 지시문 끊김조사 0902 배치 D — 구슬 액체 저충전 폴리곤 에러 1,560건 (GRT-006 회귀) + 인게임 예산 메모

발행: 2026-09-02 관제탑. 기준 HEAD `f1a28ebe5`. 증거 정본:
`D:\tmp\stutter_audit_0902\live_godot_2026-09-02_0521_editor_run.log`. 인게임 랠리 자체는
135창 중 117창 72fps 로 안정이다. 이 배치는 인게임에서 남은 결함 1건과 정보 2건이다.

격리 워크트리 `D:\codex_tmp\bosspong_stutter_d_f1a28ebe5`, 브랜치
`codex/stutter-d-orb-liquid-20260902`. **본 트리 편집·통합·푸시 금지.** 착수 전
`docs/godot_runtime_traps.md#grt-006`, `.claude/rules/godot-runtime-traps.md` GRT-006·GRT-043,
메모리 성격의 `docs/godot_perf_optimization_playbook.md` #5a 를 읽어라.

## D-1 (필수) — `_draw_fast_lod_liquid` 저충전 자기교차 폴리곤

소유자 `godot/scripts/hud/pillar_liquid_drawer.gd` `_draw_fast_lod_liquid` :193-250,
`canvas.draw_polygon` :246. 호출 경로 두 갈래: 활주 구슬 `pillar_dash_token_fill_renderer.gd`
:118 → `pillar_dash_token_renderer.gd` :30 → `pillar_dash_orb_renderer.gd` :87 (1,161건),
기력 구슬 `pillar_gauge_orb_fill_renderer.gd` :24 → `pillar_gauge_orb_renderer.gd` :119
(399건). 공통 진입 `pillar_orb_drawer.gd` :121 → `pillar_liquid_drawer.gd` :52.
도입 커밋 `fac0dc39c`(2026-08-20, 저품질 티어 물결 복원). 저품질 티어는 72캡 기본에서
항상 켜진다(`lod=0.58`), 즉 플레이어가 보는 경로다.

라이브: `ERROR: Invalid polygon data, triangulation failed.` 1,560건/판, 창 하나에 최대 160건
(프레임당 1건 수준의 버스트), 에러마다 GDScript 백트레이스 20줄이 콘솔·로그에 찍힌다.
fps 는 그 창에서도 72 였으나 **채움 폴리곤이 그 프레임에 사라져 깜빡인다**(GRT-006 클래스).

메커니즘(코드): 표면 샘플 13점을 `clamp(max(circle_top, wave_y), circle_top, center.y + y_limit)`
로 호에 클램프한다. 액체 높이 `2r·fill_ratio` 가 물결 총 진폭(주파 + 0.34 보조 + 0.08 잔물결
+ 0.5 오프셋, `wave_amp = max(3.5, 0.10r)`)보다 작으면 표면점이 바닥 호 위로 눌리거나
호를 넘어 자기교차 폴리곤이 된다. 대략 r≈20px 에서 fill_ratio 0.1~0.17 이하.

수정 방향(택일, 근거 회신): (a) 액체 높이가 진폭보다 작으면 진폭을 높이에 비례해 줄여
표면이 호 안에 머물게(물결은 유지), (b) 표면점을 바닥 호 아래로 내려가지 못하게 y 를
`center.y + y_limit - ε` 미만으로 두고 인접 호 점과 겹치는 점을 제거, (c) 최후 수단으로
`Geometry2D.triangulate_polygon` 검증 후 실패 시 평평한 수면 폴백. `draw_dash_sector_liquid`
의 기존 가드(:262-266, 반지름 ≤ 0.5 조기 반환)와 같은 정신.

씰: fill_ratio 0.00~1.00 을 0.005 간격, t 를 0~10초 0.05 간격, 반지름 12·20·32px 로 스윕해
생성 점 배열을 `Geometry2D.triangulate_polygon` 으로 검증, 실패 0건. 반증 레그: 가드 제거
토글 시 저충전 구간에서 실패 > 0 RED. 픽셀: 비헤드리스 캡처로 fill_ratio 0.08 에서 채움
픽셀 > 0(깜빡임 없음). 경고 스캔에서 이 에러가 0건인지 로그로 확인.

## D-2 (정보, 조치 없음) — 인게임 예산과 저하 창

draw avg 7.2~7.7ms + 물리 avg 4.3ms ≈ 13.89ms 예산의 86%. 저하 창 5개(60~66fps)는 전 라벨이
균일하게 ×1.2 느려진 형태로 단일 범인이 없다. 물리 자체가 2틱을 요구한 창은 0/126 이므로
`max_physics_steps_per_frame` 은 레버가 아니다. 이 항목은 수정 대상이 아니라 배경이다.

## D-3 (정보, 별건 후보) — 144Hz·vsync off·72캡 캐던스

탐색 보고(미검증): 72캡이 스캔아웃과 위상 고정되지 않아 늦은 프레임이 3리프레시를 차지한다.
GRT-002 는 표시 설정 매트릭스 재실험을 금지한다. 이 배치에서 다루지 말고 회신에서만 언급.

## 보고 형식·완료 기준

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load, CI/pre-push
락스텝 무손실, `git diff --check`) + D-1 픽셀 캡처 2장(저충전·정상). 격리 후보 커밋 tip 을
회신하라. 착지는 관제탑이 한다. GRT-006 원장에 이 회귀를 백필할 문안을 동봉하라.
