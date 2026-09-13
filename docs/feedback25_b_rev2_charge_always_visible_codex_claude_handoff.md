# 피드백25 B rev2 / E1 rev1 — 층 전환 불씨 충전 연출을 항상 보이게 (Codex B rev2 + Claude E1 rev1)

발행: 관제탑 2026-09-13. 사용자 실플레이 지적: "입장 전에 불씨가 상단 HUD 에 충전되는 연출이 보이지 않음".
관제탑 실측: 지급·수량 규칙은 실전 동작 중(세이브 이력 2→5·4→7·5→7·6→7), 본 트리 실창 QA 에서 배지·칸 점등 정상. 안 보인 원인은 연출 설계 쪽:
(1) 실지급 0(만석)이면 세그먼트 자체가 생략, 1개면 불꽃 1개·1.1초로 미약 (2) 전환 중 클릭/Enter 가 0.25초 뒤부터 스킵.
기준선: `51ada9184` 이후 최신 HEAD. B rev2 = `codex/fb25-b-rev2-charge-visible-20260913`(Codex, 트리 `E:/codex_tmp/bosspong_top_bar_cost_20260912` 재사용 가능),
E1 rev1 = `claude/fb25-e1-rev1-flight-scale-20260913`(Claude, 트리 `C:/codex_gate_trees/fb25_e3_fx_20260913` 재사용 가능). 둘은 파일이 겹치지 않는다(아래 접촉 목록). 병렬 가능.
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 커밋해 SHA 보고. 착지는 관제탑.

## B rev2 (Codex) — 항상 재생·최소 길이·스킵 규칙·줄 발광

관제탑 확정 현황(줄번호 HEAD 51ada9184 기준):
- 상수 `tower_ascent_tuning.gd` `EMBER_CHARGE_LEAD 0.30 / FLIGHT 0.42 / STAGGER 0.16 / HOLD 0.40`, `floor_ember_charge_duration(count)` 는 count 0 → 0.0.
- 충전 상태 `tower_ascent_floor_ember_charge.gd`: `prepare(floor, requested, before, max, origin)` → `_set_count(to - from)`; `begin(after, …)` → `model.active = count > 0`.
  count 0 이면 세그먼트 길이 0 = 연출 생략(설계).
- 스킵 `tower_ascent_transition_fade_state.skip_ember_charge()` 임계 0.25s; 입력 `tower_ascent_flow_runtime.handle_input` MAP_TRANSITION 분기(`_is_confirm_event` 또는 패드 A → `_skip_floor_ember_charge`).
- 표시 hold `ember_run_hud_projection.gd`(`begin/advance/clear_floor_display_hold`, `last_event kind="floor"` 재점등 포락), 줄 렌더 `ember_top_mini_row_renderer.gd`(`is_slot_lit`, `_draw_side`).

지시:
1. **항상 재생**: 예고 amount ≥ 1 이면 실지급 0(만석)·1개여도 세그먼트를 연다. `floor_ember_charge_duration(count)` = `max(기존 식, EMBER_CHARGE_MIN_SEC 1.20)`(count 0 도 1.20).
   모델에 `requested: int`(예고 수량)·`clamped: bool`(count < requested) 추가. count 0 이면 `model.active = true` 로 두되 targets/arrival_times 는 빈 배열 — E1 은 리프트 + 만석 발광만 그린다.
2. **줄 발광("충전")**: 세그먼트 시작 후 LEAD 부터 종료까지 플레이어 줄 **점등된 슬롯 전체**가 밝기 +35%·알파 맥동(0.6s 주기) — `ember_round_presentation` 에 side 단위 포락 `kind="floor_glow"` 를 추가해
   `_draw_side` 의 lit 슬롯 modulate 에 곱한다(새 텍스처 없음, 프레임당 할당 0). 만석(count 0)은 이 발광만으로 "가득 참"을 보여 준다(짧은 문구 없음). 도착 재점등 포락(B1)은 그대로.
   중앙 LED 숫자는 각 도착 프레임에 0.25s 스케일 펄스 1회(`scoreboard_top_mini_renderer` 의 기존 숫자 드로우에 스케일 인자, 없으면 생략하고 보고).
3. **스킵 규칙**: 임계 0.25 → **0.80s**. 세그먼트 시작 시점에 이미 눌려 있던 확인 입력은 무시 — 시작 프레임에 `Input.is_mouse_button_pressed(LEFT)`/확인 액션이 눌려 있으면 `_charge_skip_armed=false`,
   떼어진 뒤 `true`; 스킵은 armed 상태에서의 **새 press** 만. 패드 A 동일. 스킵 시 남은 도착 즉시 확정(현행) + 줄 발광은 0.25s 안에 소거.
4. 씰 `fb25_b_floor_ember_charge_smoke` 확장: (a) count 0(만석) 세그먼트 1.20s·active·targets 빈 배열·발광 포락 존재 (b) count 1 길이 ≥ 1.20 (c) 스킵: 0.5s 입력 무시, 0.9s 새 press 스킵, 시작 전부터 눌린 입력은 1.0s 에도 무시
   (d) 발광 포락이 종료·스킵·페이즈 이탈에서 해제. 역방향: MIN 을 0 으로 되돌린 사본 (a) RED. 기존 B/E1/F2 씰 GREEN.
5. 캡처(Vulkan 2020×1246): 만석 1장(발광만), count 1 중간 1장, count 3 중간 1장(E1 없이도 줄 발광이 보이는지).
접촉: tuning·floor_ember_charge·transition_fade_state·flow_runtime(입력)·flow_map_overlay_runtime·ember_run_hud_projection·ember_round_presentation·ember_top_mini_row_renderer·(scoreboard_top_mini_renderer)·씰·QA 도구.

## E1 rev1 (Claude) — 비행 가시성

관제탑 확정 현황: 호스트 `scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd`(E1 착지 e9c779902): 배지 리프트 1.0→1.3(8px), 베지어 비행 + ADD 스파크 꼬리, 도착 헤일로 0.25s.
지시:
1. 불꽃 스프라이트 비행 크기 **1.5배**(출발 1.2 → 도착 직전 1.6 → 도착 시 0.9 로 수축하며 슬롯에 흡수), 꼬리 파티클 수 2배·수명 +40%(LOD 절반 유지), 꼬리 색은 청백 그대로.
2. 리프트 구간(LEAD)에 배지 불꽃 아래 원형 글로우 조각 1(0.30s 부풀며 사라짐)로 "출발" 을 예고.
3. **만석/0개 모델**(B rev2 의 `count 0, active true, targets 빈 배열`): 리프트 + 배지 위치에서 짧은 소용돌이 스파크 0.5s 만 재생(비행 없음). `requested`·`clamped` 키는 읽기만.
4. 씰 `fb25_e1_floor_ember_charge_fx_smoke` 확장: count 0 모델에서 비행체 0·리프트/소용돌이 활성, 크기 곡선 3점 단언. 역방향: 크기 곡선을 상수 1.0 으로 되돌린 사본 RED.
5. 캡처 2020×1246: 비행 중간 1장(이전 캡처와 같은 프레임 시각, 불꽃 bbox 폭 비교 ≥ 1.4배), 만석 1장.
접촉: 호스트 1파일·씰·QA 도구만(B 파일·드로어 무편집).

## 보고
각 배치별 diff 요지·씰 정/역 라인·캡처·SHA. B rev2 가 먼저 착지되면 E1 rev1 은 그 위로 리베이스(모델 키 추가만이라 충돌 없음).
