# 지굴왕 땅굴파기 — 발동 메커니즘을 "타격 발동"으로 변경 (사용자 결정, 2026-09-02)

> 2026-09-14 번복: 사용자 결정으로 자동 발동형으로 되돌렸다(`docs/molewang_tunnel_auto_trigger_report.md`). 이 지시문은 이력이다.

발행: 관제탑. 격리 워크트리 신규 `codex/molewang-tunnel-hit-trigger-20260902`(기준 = 현재 HEAD).
사용자 원문: "지굴왕 땅굴파기 스킬을 타격 발동으로 발동 메커니즘 변경". 정의: **보스 패들이 공을 타격하는 순간**에
땅굴파기가 시작된다. 쿨다운이 차 있어도 타격 전에는 시작하지 않는다.

## 현행 (파일 `godot/scripts/stages/stage2/stage2_molewang_boss_state.gd`)

- 갱신 루프 164행: `elif can_activate_tunnel(context): _activate_tunnel(context, deps)` — 쿨다운 25초(초기 25초)가 0이 되고
  공이 살아 있으면(서브 대기 아님, 경쟁 스크립트 없음, 할퀴기 중 아님) **자동 시작**.
- `register_boss_hit()` 171행: 보스 타격 시 할퀴기(spinning claw)만 발동.
- 원본 pygame(`activate_tunnel_raid`, 188488행): 게이지 500 + 쿨다운 자동 발동. 즉 이번 변경은 **파리티가 아닌 설계 변경**.
  파리티 문서에 이 결정을 명시하라.

## 변경 지시

1. 갱신 루프의 자동 시작 분기를 제거하고, `register_boss_hit()` 에서 `can_activate_tunnel(context)` 이면
   `_activate_tunnel(context, deps)` 를 호출한다. `can_activate_tunnel` 의 조건(쿨다운·공 활성·서브 대기 아님·경쟁 스크립트
   없음·할퀴기 중 아님)은 그대로 둔다. 타격 문맥의 `boss_pos`·`ball_pos` 를 그대로 `_activate_tunnel` 에 넘긴다.
2. **같은 타격에 할퀴기와 땅굴파기가 둘 다 준비돼 있으면 땅굴파기 우선**, 할퀴기는 그 타격에서 발동하지 않는다(다음
   타격으로). 두 스킬이 한 타격에 동시 발동하는 경로 0.
3. 타격 직후 공은 보스 쪽에서 플레이어 쪽으로 날아가므로, 땅굴 파기 30f → 이동 40f → 출현 40f 동안 공이 플레이어에
   먼저 닿는 시퀀스가 자연스러운지 확인하고, 출현 위치 `_resolve_tunnel_emerge_pos` 가 타격 순간의 플레이어 위치 기준으로
   잡히는지 씰. 필요하면 `hit_emerge_timer`(0.65) 와의 충돌을 정리한다.
4. 스킬 카드(UI-003·GRT-060): `ready` = `can_activate_tunnel` 이 참인 "타격 대기" 상태. 카드 status 는 `ready`(대기) →
   `casting`(땅굴 중) → `charging`(쿨다운). 표시 ready 인데 타격해도 안 나오는 경우 0.
5. 리셋·득점·cancel(null)·라운드 재시작 불변식은 현행 씰 그대로.

## 씰

- 양성: 쿨다운 0 + 공 활성 상태에서 `register_boss_hit` 1회 → `tunnel_active`·status casting·쿨다운 25 재설정.
- 음성(핵심): 쿨다운 0 + 공 활성으로 갱신 루프를 10초 돌려도 타격 없이는 `tunnel_active == false`. 역방향 RED = 자동
  시작 분기를 되살린 사본.
- 우선순위: 할퀴기·땅굴 둘 다 준비 + 타격 1회 → 땅굴만, 할퀴기 쿨다운 불변.
- 카드 ready == 실발동 술어 (타격 시 발동 성공률 100%) + 서브 대기 중 타격 없음.
- Vulkan 실창 캡처 2장: 타격 프레임(카드 ready)·다음 프레임(파기 시작·마운드). 표준 게이트 후 tip 회신.
