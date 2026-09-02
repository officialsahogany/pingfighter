# 옥토선자 경화수월 — 쿨타임 70초 + 자동 발동으로 변경 (사용자 결정, 2026-09-02)

발행: 관제탑. 격리 워크트리 신규 `codex/alice-mirror-auto-70s-20260902`(기준 = 현재 HEAD).
사용자 원문: "옥토선자의 경화수월 쿨타임을 70초로 수정. 그리고 자동발동으로 변경."

## 현행 (`godot/scripts/stages/stage3/stage3_alice_boss_state.gd`)

- `MIRROR_COOLDOWN_SEC := 25.0`, `MIRROR_INITIAL_COOLDOWN_SEC := MIRROR_COOLDOWN_SEC`(15~16행).
- 발동은 **타격형**: `register_boss_hit()`(177행)에서 `_get_next_hit_skill_id()` 회전 순서가 `"mirror_world"` 일 때
  `_activate_mirror(deps)`. `can_trigger_mirror_world()` = `not mirror_active and mirror_cooldown <= 0`.
- 원본 pygame(174763행): 게이지 500 + 쿨다운(15초) 충족 시 **자동 발동**("궁극기, 자동 발동" 주석). Godot 은 보스
  게이지가 없으므로 쿨다운 단독 자동 발동이 원본에 가장 가깝다. 파리티 문서에 "원본=자동, 쿨다운은 사용자 지정 70초" 명시.

## 변경 지시

1. `MIRROR_COOLDOWN_SEC := 70.0`. 초기 쿨다운도 70초(현행 패턴 유지). 7로케일 설명/툴팁에 쿨타임 숫자가 있으면 갱신.
2. **자동 발동**: `update()` 에서 쿨다운 감산 후 `can_trigger_mirror_world()` 이고 공 활성·서브 대기 아님·경쟁 보스
   스크립트 없음(지굴왕 `can_activate_tunnel` 의 가드와 같은 문맥 키 사용)이면 `_activate_mirror(deps)`. 이미 `mirror_active`
   면 중복 없음.
3. 타격 회전에서 `"mirror_world"` 제거: `_get_next_hit_skill_id()` 는 크기 변환·토끼 투사만 회전. `register_boss_hit` 의
   `alice_mirror_triggered` 는 항상 false(반환 키는 호환을 위해 유지).
4. 스킬 카드(UI-003·GRT-060): ready = `can_trigger_mirror_world()`(자동이라 ready 순간 거의 즉시 casting 으로 넘어감).
   status `charging`→`ready`→`casting` 전이가 타격과 무관하게 일어나는지 씰.
5. 기존 스모크 갱신: `feedback13_v2_alice_mirror_modular_fx_smoke`·`feedback14_h2_alice_mirror_identity_cleanup_smoke`·
   `feedback14_h2_alice_mirror_shader_fallback_smoke` 와 픽스처 `tests/support/feedback13_alice_mirror_production_fixture.gd`
   (`mirror_cooldown = 0.0` 후 타격으로 발동시키는 경로)를 자동 발동 경로(update 1틱)로 바꾼다. 시각/셰이더 단언은 불변.

## 씰

- 쿨다운 핀 70.0 + 초기 70.0. 양성: 쿨다운 0 + 공 활성 상태에서 `update` 1틱 → `mirror_active`, 쿨다운 70 재설정,
  배너 "경화수월!". 음성: 서브 대기 중/공 비활성에서는 10초 갱신해도 미발동. 타격 회전: 타격 20회 연속에서
  `alice_mirror_triggered` 0회(역방향 RED = 회전에 mirror_world 를 되살린 사본). 크기 변환·토끼 투사는 타격형 그대로.
- Vulkan 실창 캡처 1장(자동 발동 배너 프레임). 표준 게이트 후 tip 회신.
