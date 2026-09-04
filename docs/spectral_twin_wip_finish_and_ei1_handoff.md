# 지시문 — 허실쌍투 WIP 마무리 + EI-1(아이콘 승인분 배선) (본 트리 편집 중인 세션용)

발행: 관제탑 2026-09-05. 사용자 판정: "누가 하든 상관없다". 이 WIP 는 **본 트리에 미커밋 상태로
살아 있고 03:11 에도 편집되고 있었으므로**, 격리 트리의 새 세션이 아니라 **그 파일들을 편집 중인
세션이 그대로 마무리**한다. 다른 세션은 아래 파일에 손대지 마라.

## 현재 본 트리 WIP 범위 (관제탑 실측 2026-09-05 03시)

더티: `assets/ui/skill_cutin/drive/drive_cutin_character_manifest.json`, `smasher_ghost_smashing_cutin_sheet.png`
(+.import, manifest), `smasher_shield_kiting_cutin_character_manifest.json`, `scripts/hud/skill_cutin_drive_renderer.gd`,
`skill_cutin_overlay_host.gd`, `skill_cutin_standard_renderer.gd`, `scripts/resources/battle_skill_cutin_paths.gd`,
`scripts/ui/battle_entry_background_prewarm.gd`, `scripts/items/active_item_throw_controller.gd`(+26, 투척 복제
`_build_spectral_twin_throw_clone`), `scripts/effects/battle_feedback_state.gd`(+3 −4, 활주구슬 분할선 애니 제거),
`scripts/hud/pillar_dash_orb_renderer.gd`(+5 −10).
미추적: `assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb.png`(+.import), `drive_cutin_byeokryeok_mika_v1*.png`,
`smasher_binghon_bigeok_cutin_miryang_v2*`(manifest·page_01/02), `perk_fusion_spectral_twin_throw_state.gd`(추정).

## 지시

1. **완결 정의**: 허실쌍투(투척 복제) 부산물이 획득→발동→복제 투척→아이콘 표시까지 실플레이에서
   돌고, 컷인(ghost_smashing 시트)이 프리웜 경로로 뜬다. 03:11 에 headless 를 깨뜨렸던
   `GHOST_SMASHING_CUTIN_SHEET_PATH` 참조/정의 순서 같은 순간 불일치가 남지 않아야 한다.
2. **EI-1 흡수**: 승인된 허실쌍투 아이콘(EI rev1 판정 "EI-1 승인")을 `runtime_perk_icon_renderer`
   경로에 배선하고 아이콘 씰을 넣어라. 승인 후보 위치는 `docs/backlog_ei_rev1_art_verdict_codex_handoff.md`
   참조. 아이콘 SHA 를 보고에 적어라.
3. **관련 없는 WIP 분리**: `battle_feedback_state.gd` 의 분할선 애니 제거와 `pillar_dash_orb_renderer.gd`
   변경이 허실쌍투와 무관하면 **별도 커밋**으로 나누고 근거를 적어라. 관제탑이 착지한
   활주구슬 EI-2 rev1(`23a978626`)·R6 셰이크(`5d55a44f9`) 위에서 3-way 된 상태이니 그 착지분을
   되돌리지 않았는지 `git diff HEAD` 로 확인하라.
4. **씰**: 투척 복제 1회 발동에 복제 1발(중복 없음), 복제는 권위 RNG 미소모, 컷인 프리웜 도달
   (GRT-063 소유자), 아이콘 존재·치수. `tower_ascent_route_serve_smoke`·`lingpet_one_guardian_roster_smoke`
   등 **네가 더티로 만든 테스트 파일**은 그 의도대로 갱신해 GREEN 으로 만들고 CI 락스텝을 맞춰라.
5. **커밋**: 본 트리에서 관련 파일만 정확한 경로로 스테이징(`git add -A`/디렉터리 add 금지, 타 WIP
   쓸림 금지). 미추적 아트는 LFS 속성 확인. 커밋 후 관제탑에 sha 와 파일 목록을 보고.
6. 게이트 표준 전체 + 실플레이 캡처(복제 투척 순간·컷인).

## 보고
커밋 sha(들), 파일 목록, 씰 라인(정/역), 캡처, 아이콘 SHA.
