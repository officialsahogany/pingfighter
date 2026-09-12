# 스테이지2 보스 표기 복원 — 청린귀 → 악어장군 (Codex)

발행: 관제탑 2026-09-12. 사용자 결정: 스테이지2 보스는 악어장군 시트로 복원(착지 `0829f5d0d`)했고, 이어서 **플레이어에게 보이는 이름·스킬 문구도 악어장군으로 되돌린다**(별건 승인 "별건진행").
기준선: **`e8163869a` 이후 최신 HEAD**. 격리 워크트리 신규 `codex/stage2-alligator-identity-20260912`.
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 커밋 후 SHA 보고. 착지는 관제탑.

## 관제탑 확정 현황

- 몸 아트·전투 시트는 이미 악어장군(`battle_boss_sprite_paths.gd` STAGE2 8종, `0829f5d0d`). 스킬카드 비트맵도 HEAD 는 이미 악어장군
  (`stage2_boss_skill_hud_assets.gd:3-5` = `stage2_jungle_quake / speed_defense_v3 / water_cannon` imagegen). **아트 작업은 없다.**
- 남은 청린귀 표기는 문자열뿐이다(HEAD 기준):
  - 보스 표시명: `scripts/stages/common/stage_boss_variant_catalog.gd:48 "display_name": "청린귀"` (variant key `cheongringwi` 는 호환 식별자 — 유지)
  - 스킬 라벨·상태 문구: `scripts/stages/stage2/stage2_boss_skill_state.gd:171 HUD 보스명 "청린귀" · :423 "지맥진동" · :453 "용소격류" · :489 "용린호체" · :514-531 상태 문자열 9종 · :600 패링 게이트 표시명 "지맥진동"`
  - 스킬카드 툴팁 카탈로그: `scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd:333 "name": "용소격류"` · `:336 description "용소의 물을 끌어올려 … 충전이 중단됩니다."`
    (HEAD 기준 이미 혼합 상태: 정글지진·스피드디펜스는 옛 문구, 물대포만 청린귀 문구). 8a5d043c7 `:242-245` = `"물대포"` / `"물대포를 충전해 전장을 가로지르는 물줄기를 발사합니다."`
    — 현재 문구의 "보스가 타격당하면 충전이 중단됩니다." 꼬리는 실제 동작(`interrupt_charge_on_boss_hit`)이라 **유지**하고 앞 문장만 옛 문구로:
    `"물대포를 충전해 전장을 가로지르는 물줄기를 발사합니다. 보스가 타격당하면 충전이 중단됩니다."` (4개 로케일 번역은 8a5d043c7 첫 문장 + 현재 꼬리 문장을 잇는다).
  - 경고 배너: `stage2_quake_coordinator.gd:97 "지맥진동!"`, `stage2_boss_rage_coordinator.gd:83 "청린귀 폭주!"`, `stage2_water_cannon_coordinator.gd:84/117/189 "용소격류 조준!/발사!/중단!"`
  - 플레이어 비전 초식: `scripts/characters/common_skill_catalog.gd:158-163 "청린귀 비전 · 지맥진동"(+manual_name·description·perk_description, EN name :166)`
  - 로케일: `scripts/core/language_settings_data.gd` EN/ZH/JA/ES 4개 표(HEAD 기준 :3172-3252 / :3864-3944 / :4556-4636 / :5248-5328 부근)의 청린귀 키 묶음
    (`청린귀`, `지맥진동`, `용소격류`, `용린호체`, `용린호체!`, `용소격류 충전!/발사!/준비!/조준 중/조준!/중단!`, `지맥진동!`, `지맥진동 준비!`, `용린호체 준비!`,
    `청린귀 폭주!`, `용소의 지맥을 흔든다`, 스킬 설명문 3종, 비전 초식 명·설명)
- 로케일 표에 한국어 원문이 스크립트 어디에도 없는 고아 키 3개(`봉인석을 내려쳐…`, `용소의 물을 끌어올려 … 발사합니다.`(꼬리 없는 판), `용린의 호체를 둘러…`)가 있다 — 같이 제거.
- 옛 문구는 **`8a5d043c7`** 에 4개 로케일 번역까지 전부 있다(`language_settings_data.gd` EN :2130-2175 / ZH :2551- / JA :2972- / ES :3393-).
  새로 번역할 것 없음. 스킬 설명문도 `8a5d043c7` 의 것을 그대로 쓴다.

## 매핑 (한국어 정본 — 8a5d043c7 stage2_boss_skill_state.gd 와 동일)

| 현재 | 복원 |
|---|---|
| 청린귀 | 악어장군 |
| 지맥진동 / 지맥진동! / 지맥진동 준비! | 정글지진 / 정글지진! / 지진 준비! |
| 용소격류 / 충전! / 발사! / 준비! / 조준 중 / 조준! / 중단! | 물대포 / 물대포 충전! / 물대포 발사! / 물대포 준비! / 물대포 조준 중 / 물대포 조준! / 물대포 중단! |
| 용린호체 / 용린호체! / 용린호체 준비! | 스피드디펜스 / 스피드디펜스! / 방어 준비! |
| 청린귀 폭주! | 악어장군 분노! |
| 용소의 지맥을 흔든다 | 정글을 흔든다 |
| 분노 발구르기! · 방어벽 낙하! · 파편 주의! | 변경 없음 |
| 청린귀 비전 · 지맥진동 (비급·설명·EN) | **사용자 결정 대기** — 기본안 `악어장군 비전 · 정글지진` / `Alligator General Vision · Jungle Quake`. 결정 전에는 이 항목만 별도 커밋으로 분리 |

skill id(`jungle_quake`, `water_cannon`, `speed_defense`, `boss_rage`, `cheongringwi_vision_*`)·variant key·리소스 경로는 호환 식별자라 **건드리지 않는다**.

## 지시

1. 위 5개 스크립트의 한국어 문자열을 매핑대로 되돌린다. 문구 외 로직·상수·수치는 한 줄도 바꾸지 않는다.
2. `language_settings_data.gd` 4개 표: 청린귀 키 묶음을 제거하고 `8a5d043c7` 의 악어장군 키 묶음(같은 자리)으로 교체. 키 집합은 스크립트에서 실제 쓰는 한국어 원문과
   1:1 이어야 한다(`central_localization_complete_smoke` 가 판정). PT_BR/RU 표에는 이 키들이 HEAD 에 없으므로 추가하지 않는다(다른 스테이지와 동일한 커버리지 유지).
   **주의**: 본 트리에는 이 파일에 타 세션의 1,232줄 미커밋 WIP 가 열려 있다. 격리 트리는 HEAD 기준이므로 신경 쓸 것 없고, 착지 때 관제탑이 헝크 분리한다.
   같은 이유로 `stage2_boss_skill_hud_renderer.gd`(툴팁 카탈로그 2줄만 수정)·`stage2_boss_skill_hud_assets.gd`(**접촉 금지**, HEAD 는 이미 악어장군 카드 아트) 도 본 트리 WIP 가 열려 있다.
   격리 트리에서는 HEAD 기준으로 고치면 되고, 관제탑이 착지 때 그 2줄만 헝크 분리한다.
3. 씰 개정(문구만 바꾸고 판정 구조 유지):
   - `stage2_router_smoke.gd:407,640-644` — "물대포 조준!", "악어장군", "정글지진"/"물대포"/"스피드디펜스".
   - `variant_boss_display_name_smoke.gd:240,266-267,390,392` — 청린귀 → 악어장군(원문 부정 단언 `\t2: "악어장군"` 도 같이).
   - `serve_wait_indicator_localization_smoke.gd:176` — "악어장군 차례" (`hud.serve_wait.boss_turn_format` = `"%s 차례"` 에 display_name 이 들어가므로 구현 변경 없음).
   - `central_localization_complete_smoke.gd:15 PT_NAMES` — 청린귀 → 악어장군.
   - `cheongringwi_vision_chosik_smoke.gd:270` — 사용자 결정에 따라. 결정 전이면 이 씰과 catalog 변경을 같은 별도 커밋에 둔다.
   - 주석만 있는 씰(`battle_shake_unified_camera_pixel_smoke`, `stage_transition_boss_variant_intro_sync_smoke`, `stage2_molewang_tunnel_burst_rocks_smoke`)은 손대지 않는다.
   - 신규 부정 레그 1개: `stage2_router_smoke` 에 "Stage 2 HUD/배너 문자열에 `청린귀`·`지맥`·`용소`·`용린` 부분 문자열이 없다" 를 추가(런타임 컨텍스트 값 기준, 소스 grep 아님).
4. 역방향 RED: 코디네이터 배너 1곳을 청린귀 문구로 되돌린 사본에서 `stage2_router_smoke` RED, 로케일 키 1개 누락 사본에서 `central_localization_complete_smoke` RED. 둘 다 출력 첨부.
5. 게이트: 위 씰 6종 + `stage2_boss_idle_sprite_smoke` + `stage2_speed_defense_smoke` 포커스 GREEN, `run_warning_scan.ps1 -Paths` 터치 파일 전부, `run_headless_load_check.ps1`, `git diff --check`.
6. 캡처(Vulkan 실창, 2020×1246): 스테이지2 진입 인트로 보스명 1장, 정글지진 배너 1장, 물대포 조준 배너 1장, 스킬카드 트레이(라벨 3종 보이게) 1장, 언어 EN 으로 같은 트레이 1장.
7. 보고: 브랜치·SHA(비전 초식 커밋은 분리), 씰 출력, 캡처 경로, 매핑 외로 바꾼 문자열이 있으면 목록.

## 범위 밖 (관제탑 보류)

- 스테이지2 배경·필러·게임프레임·용소 바닥·소나무 수호석 등 청린귀 세계관 환경 아트, 결과 화면 패배 Live2D(청린귀 49f v10), 문서 59건의 청린귀 표기.
- 본 트리 WIP 가 `stage2_boss_skill_hud_assets.gd` 스킬카드 경로를 청린귀 imagegen 으로 바꿔 두고 있다(HEAD 는 악어장군). 그 WIP 레인의 처리는 사용자 결정.
