# PW-9 — 전 층 풀블리드 확폭: 스테이지 2~7 을 스테이지 1 과 같은 개방 전장으로 (Codex 지시문, 2026-09-16)

기준선: 본 트리 `73defdafd` 이후 최신 HEAD. 사용자 결정(2026-09-16): "다른 스테이지 맵들도 다 스테이지 1 처럼".
스테이지 1 이 PW-1~8 로 얻은 것(폭 1334 풀블리드·내부 테두리 없음·세로 여백 0·HUD 부유·HUD 범퍼/로프/눌림·
보스 열 49/플레이어 열 688·이동/활주 노브·ROUTE_AIM 와이드)을 스테이지 2~7 전부에 적용한다. 760 은 모바일 경로로만 남는다.

**배치 0 이 먼저 착지한 뒤 층 배치가 병렬로 돈다.** 배치마다 지정 트리·브랜치를 쓰고 커밋해 SHA 를 보고하라.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** 스파스 트리에서 `git read-tree -u`·`checkout`·`sparse-checkout reapply`
금지(실체화 자산이 지워진다). 트리의 ` M godot/assets/**` LFS 유령 더티는 손대지 말고 커밋 제외.

| 배치 | 내용 | 트리 | 브랜치 |
| --- | --- | --- | --- |
| 0 기반 | 정책 전 층 1334·스테이지1 게이트 해제·공용 바닥 확장·축약 컨텍스트 폭 감사 | `C:/codex_gate_trees/d0_render_timing_20260912` | `codex/all-stages-wide-base-20260916` |
| 2 | 청린귀·지굴왕·아라크네 | `C:/codex_gate_trees/m6_highlight_20260911` | `codex/stage2-wide-20260916` |
| 3 | 연묘·곰인형·앨리스 | `C:/codex_gate_trees/mt_d_8b29f013_20260910` | `codex/stage3-wide-20260916` |
| 4 | 우레·퐁크·비연 | `C:/codex_gate_trees/m7_viper_73c911437_20260911`(비자산 더티 `LEGENDARY_ITEM_TEMPLATE.md` 1건은 무시) | `codex/stage4-wide-20260916` |
| 5 | 홍련·단홍·묵현 | 배치 0 착지 뒤 d0 재사용 | `codex/stage5-wide-20260916` |
| 6 | 테트리서(격자) | NR-8 착지 뒤 `frame_cost_p1_20260911` | `codex/stage6-wide-20260916` |
| 7 | 아카무 | 비는 트리 아무거나(관제탑 지정) | `codex/stage7-wide-20260916` |

---

## 배치 0 — 기반 (먼저)
- 정책 `battle_playfield_width_policy.width_for_stage(stage)`: 모든 층 `WIDE_PLAYFIELD_WIDTH 1334`(스테이지1 상수 일반화). 튜토리얼/연습(50 등
  특수 스테이지 id)은 현행 판정 유지 여부를 보고. `get_boss_lane_y/get_player_lane_y/get_boss_orb_y` 는 이미 폭 기반.
- 스테이지1 한정 게이트 해제(폭 기반으로): `ball/ball_update_context.gd:43`(HUD 범퍼 enable `current_stage == 1`),
  `hud/hud_rope_context.gd:18`, `tower_ascent/tower_ascent_route_serve_runtime._configure_hud_bumpers`(`current_stage != 1` + `"current_stage": 1`),
  `effects/battle_effects_update_controller.gd:285`. 다음은 스테이지1 콘텐츠라 유지: 풍선 상호작용, 스코어보드 헤더, 서브 대기 표시,
  리소스/프리웜, AI 컨텍스트 `stage1_boss_variant` 키. 그 외 `current_stage == 1` 은 판정해 보고.
- 공용 바닥 확장: 스테이지1 `stage1_pillar_background.gd` 의 미러 스트립 런타임 확장(760x750 원본을 좌우로 거울 이어붙임)과 내부
  테두리 스킵·세로 여백 0 을 공용 헬퍼(`stages/common/wide_floor_extension.gd` 등)로 뽑아 `stage2~7_*_pillar_background.gd`/
  `*_playfield_renderer.gd` 가 같은 규약으로 쓰게 한다(층별 아트 없이도 즉시 와이드). 층별 전용 와이드 바닥 아트는 별도 ART 배치.
- 축약 컨텍스트 폭 감사(오늘 3회 재발): `context.get("width", 760.0)`/`FIELD_WIDTH` 폴백을 읽는 소비자를 전수 조사해, 그 컨텍스트를
  만드는 호출자가 폭을 싣지 않는 경로를 모두 고친다(`ball_frame_motion_controller` 의 축약 dict 들, 스킬 상태 `update_input/apply_motion`
  컨텍스트, 보스 AI/예측 `boss_ai_prediction_state`, `stages/common/stage_playfield_bounds.gd`, 날씨 렌더러). 각 경로에 1334 씰 레그.
- 씰: `all_stages_width_policy_smoke`(층별 1334·모바일 760), `wide_context_width_audit_smoke`(축약 컨텍스트 경로별 폭 도달), 공용 바닥 확장 씰,
  기존 `stage1_*` 씰 무변. 반증 2. Vulkan: 스테이지 2~7 각 1장(16:9 1920x1080, 배경 확장·HUD·테두리 없음 육안용) — 보스 기믹은 층 배치에서.

## 층 배치 공통 계약 (2~7)
- 리터럴 감사: 층 스크립트의 760/380/680(그리고 700·25 열 상수) 전수 → 폭·열 정책/owner 값 또는 폭 분수(PW-5 의 표적 220/760 방식)로.
  폴백 상수는 정책 기본값을 가리키게. 보스 기믹의 레인/격자/스폰 위치는 폭 분수로 늘리고, 크기(반경·두께)는 무변.
  현재 계수: 2층 26줄/14파일, 3층 31/20, 4층 35/21, 5층 24/12, 6층 21/11(테트리서 `FIELD_WIDTH` 4 스크립트·`LOGICAL 760x750`), 7층 18/13.
- 보스 이동: 정책 배율(×1.755)은 공용. 변형별 가드율 하네스(`stage1_wide_boss_guard_rate_smoke` 방식, 200랠리·시드 고정)로 84%±5 안에
  들도록 예측 벽/속도 프로필 확인. 로프 클램프(`boss_rope_left/right`)·보스 오브 반사 무변.
- 스크린 스페이스 FX 클립(GRT-045/046): 층 FX 호스트(4층 파문·5층 지옥불·7층 구름 장막 등)가 정책 폭의 클립 rect 를 쓰는지 캡처로 증명.
- 배경: 공용 확장 규약 적용 + 층 고유 장식(틀·기둥·사이드 아트)의 와이드 처리 판단(스킵/미러). 상단 띠 겹침 0(보스 열 49 는 공용).
- 수용: 변형별 Vulkan 캡처 16:9(1920x1080·3838x2157) 서브/랠리/보스 기믹 1장 이상, 기하 JSON(가림 0), 모바일 760 무변(픽셀/RNG 씰),
  변형별 가드율 표, 씰(층당 `stageN_wide_*_smoke` 1+ 개정 n), 반증 2.
- 보고: 배치별 SHA·씰·반증·캡처·가드율·가정·미실행 범위.

## 공통 게이트
- focused 스모크·`run_headless_load_check.ps1`·`run_warning_scan.ps1 -Paths`·`git diff --check`·CI/pre-push 락스텝
  (`verify_focused_smoke_inventory.ps1`)·Vulkan 캡처. 별건 기준선 RED(pso coverage·lingpet_mokrin 파스 에러 등)는 분리 기록.
