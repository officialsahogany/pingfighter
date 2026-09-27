# G2 설명 숫자 착지와 본 트리 미커밋 작업의 겹침 (관제탑 기록, 2026-09-27)

Codex G2(`codex/copy-number-truth-20260926`, 끝 `3c5058b2f`, 기준 `8d21e065a`)의 파일 24개를 관제탑이 HEAD 에 착지했다.
혈영참 기력 150, 축뢰심법 실효 상한, 재장약 "최대치까지 한 번에", 천기보도 188/435/750% 뒤 유효 경지마다 +150 퍼센트포인트 등
설명 숫자를 생산 값에 맞추고 7개 언어를 같이 고쳤다. 월담야습 문구는 사용자 결정(2026-09-27, 진입 한 번 180)에 따라 G2 가 되돌렸다.

## 커밋 단계 병합

G2 기준 이후 G1(`c73561b42`)이 같은 파일 5개를 고쳤다. 표 파일은 G2 가 HEAD 판을 출발점으로 삼아 깨끗이 합쳐졌고, 나머지 4개는:

- `runtime_perk_overflow_descriptions.gd`, `perk_polish_amplify_smoke.gd`: G2 판. G1 은 축뢰심법 연마 문구에 원시 보너스(+450% 등)를
  보이게 하고 테스트로 요구했는데, G2 는 바로 그 값이 실효 최대 약 +15% 라 틀렸다고 고친 것이다(사용자 결정 2026-09-27 "G2 방식 채택").
- `mugong_card_copy_style_smoke.gd`: G2 판(G1 변경 포함, fine_print 카드 26장).
- `treasure_map_perk_port_smoke.gd`: 양쪽 단언을 모두 유지("절세무공" 확인 + "유효 경지가 오르면 더 증가" 확인).

## 본 트리 반영 범위

- 쓴 것: 새 파일 7개와 본 트리에서 깨끗했던 파일 3개(`commando_skill_config.gd`, `smasher_skill_orb_tooltip_renderer.gd`,
  `viper_skill_tooltip_preview_smoke.gd`).
- 쓰지 않은 것: 아래 14개. 다른 레인의 미커밋 수정이 G2 와 같은 줄을 다르게 고쳐, 줄 단위로 합치면 본 트리의 pre-push 등록 테스트
  `runtime_perk_overflow_description_smoke`(neural_helmet 템플릿 불일치)와 `mugong_card_terms_tuning_smoke`(레벨별 실제 값 계약)가
  깨졌다. 본 트리 사본에서 확인한 뒤 원본을 유지했다. 원본 백업: `D:/tmp/g2_landing_wip_backup_20260927/`(SHA256SUMS 포함).
- 본 트리에서만 실패하는 테스트(pre-push 목록 밖): `copy_number_truth_smoke`(본 트리 퍽 목록에 G2 문구가 없음),
  `commando_firearm_tooltip_smoke`(8/19 WIP 판이 옛 "정확도" 문구를 기대), `viper_skill_tooltip_preview_smoke`(근두운 미리보기 WIP 와 어긋남).

## 이 파일들의 미커밋 수정을 착지하는 세션에게

- **넘친 레벨 설명은 G2 방식이 정본이다**(사용자 결정 2026-09-27). 9/22~9/24 의 전문 번역 방식 WIP(`_localize_generated_text` 등)는
  G2 의 `runtime_perk_stats_localization.gd` + `runtime_perk_copy_number_values.gd` 로 대체된다. 천기보도를 "750% 상한"으로 적은 WIP 문구·테스트는
  생산 값(`TREASURE_MAP_MYTHIC_BONUS_PER_LEVEL := 1.50`, 상한 없는 레인)과 다르니 버린다.
- 작업 트리 파일을 통째로 올리지 말 것. 현재 HEAD 기준 3-way 로 합치고, G2 가 고친 숫자 줄을 되돌리지 않았는지 확인한다.
- `neural_helmet` 설명을 바꾸는 WIP 는 G2 생성기 템플릿도 함께 맞춘다.

## 겹친 파일 14개 (착지 시점 본 트리 수정량과 마지막 수정일)

| 경로 | 본 트리 수정 |
|---|---|
| `godot/scripts/characters/runtime_perk_catalog.gd` | +23-3 (09-25) |
| `godot/scripts/characters/runtime_perk_overflow_descriptions.gd` | +42-24 (09-24) |
| `godot/scripts/characters/smasher_skill_config.gd` | +2-2 (09-25) |
| `godot/scripts/characters/viper_skill_config.gd` | +3-5 (09-24) |
| `godot/scripts/core/battle_ui_localization.gd` | +21-0 (09-25) |
| `godot/scripts/core/language_settings_data.gd` | +1065-155 (09-26) |
| `godot/scripts/hud/commando_firearm_tooltip_renderer.gd` | +50-50 (09-24) |
| `godot/tests/commando_firearm_tooltip_smoke.gd` | +12-12 (08-19) |
| `godot/tests/fixtures/mugong_card_copy_20260912.json` | +1-0 (09-24) |
| `godot/tests/mugong_card_copy_style_smoke.gd` | +21-5 (09-24) |
| `godot/tests/perk_polish_amplify_smoke.gd` | +18-13 (09-19) |
| `godot/tests/runtime_perk_overflow_description_smoke.gd` | +19-16 (09-22) |
| `godot/tests/treasure_map_fusion_cost_smoke.gd` | +35-5 (09-20) |
| `godot/tests/treasure_map_perk_port_smoke.gd` | +6-4 (09-20) |
