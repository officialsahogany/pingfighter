# 스테이지5 묵현·단홍 폭 파생 기하 후보 (2026-09-16)

## 상태와 범위

- 상태: **review_pending**. 격리 브랜치 `claude/stage5-mukhyeon-wide-20260916`,
  트리 `E:/claude_tmp/bosspong_stage5_mukhyeon_wide_20260916` (LFS 스킵 스파스).
- 기준: `5f5599b19`. 본 트리 편집·통합·푸시 없음.
- ★대상 파일(`stage5_mukhyeon_*`, `stage5_danhong_*`)은 HEAD 에 없는 **본 트리
  미추적 WIP** 다. 첫 커밋은 그 사본(sha256 기록)이고 착지 대상이 아니다.
  관제탑은 두 번째 커밋의 diff 만 본 트리 WIP 파일 위에 얹는다.

## 변경

1. `stage5_mukhyeon_state.gd`: `PORTAL_X = [190, 570]` → `width × [0.25, 0.75]`,
   `SHARD_X = [130, 380, 630]` → `width × x / 760`. `update()` 가 컨텍스트
   `width` 를 `set_field_width()` 로 캐시(`width()` 접근자, 스테이지3 관례)하고
   `query_collision()`·파편 스폰·`portal_rect()` 가 그 캐시를 쓴다. 정적
   `portal_x_for / shard_x_for / boss_center_x_for(width)` 를 두어 FX 호스트와
   한 식을 공유한다. `get_actor_draw_context()` 가 `width / portal_x / shard_x`
   (캐시 배열, 프레임당 재할당 없음)를 내보낸다. 플레이어 rect 폴백도 폭 중앙.
2. `stage5_mukhyeon_fx_host.gd`: 포탈·파편 경고 스탬프의 절대 x 를 상태 배열
   (`portal_x / shard_x`) 로, 없으면 같은 정적 식으로 해석. `sync_state()` 가
   `_clip.size / _paint.size` 를 `Vector2(width, 750)` 으로 갱신(변경 시만 대입).
   보스 중심 폴백 = `width/2`. 디버그 상태에 `paint_size / field_width` 추가.
3. `stage5_danhong_fx_host.gd`: 같은 클립 갱신 패턴. 단홍 상태는 이미
   `context["width"]` 기반이라 손대지 않았다.
4. 씰 `tests/stage5_mukhyeon_wide_geometry_smoke.gd` (CI/pre-push 목록 동기 추가),
   실창 `tests/stage5_mukhyeon_wide_vulkan_qa.gd` + 래퍼 종단 마커 1줄.

## GREEN

| 검증 | 결과 |
| --- | --- |
| `stage5_mukhyeon_wide_geometry_smoke` | 760·1334 두 폭: 포탈/파편 x 비율, 스폰 위치, 포탈 판정·출구 x, 클립/페인트 크기 = (width, 750), 폭 760→1334→760 전환 반영, 스탬프 중심 == 판정 rect 중심, 단홍 클립. wrapper `PASS=1 FAIL=0` |
| 1334 Vulkan 캡처 | 1920×1080 Forward Mobile, `clip_size (1334, 750)`, 포탈 픽셀 333.5/1000.5 각 441px, 옛 190/570 = 0px, 파편 경고 3열 ~168px, 우측 낙하 파편 169px. `stage5_mukhyeon_wide_vulkan_qa: ok`, wrapper PASS |
| 터치 파일 경고 스캔 | 5 스크립트, 경고 0 |
| `git diff --check` | 통과 |

캡처: `docs/qa_evidence/stage5_mukhyeon_wide_20260916/mukhyeon_1334_1920x1080_vulkan.png`
(LFS), 리시트 `receipt.json`. 텍스처는 본 트리 미추적 원본 PNG 를 `--source-dir`
로 주입했고 sha256 을 리시트에 남겼다(사각형 폴백 없음). 액터 렌더러 대신
FX 호스트 `sync_state()` 를 직접 구동했다(렌더러의 호출 인자와 동일).

## 의도적 RED (인플레이스 토글 → 원복 cmp 확인)

1. `_apply_field_size(size)` 호출 제거 → 1334 클립/페인트/field_width/폴백 스탬프
   5건 FAIL, wrapper exit 1.
2. `portal_x_for` 를 `760 × ratio` 로 되돌림 → 1334 비율·출구·옛 좌표 음성 leg
   6건 FAIL, wrapper exit 1.

## 환경 RED · 미실행

- `run_headless_load_check.ps1`: 이 트리는 LFS 포인터 트리라 부트 프리웜의
  `Not a PNG file` / `.ctex` 부재로 RED(선두 = `loading_ink_haze_host`). 후보와
  무관한 서명이며 SCRIPT ERROR 는 없었다. 본 트리 HEAD 기준 재실행은 관제탑 착지
  후 몫이다.
- 760 픽셀 비교·가드율·모바일 실측·실플레이는 미실행.
- 스모크 인벤토리(`verify_focused_smoke_inventory.ps1`)는 커밋 후 SHA 기준으로
  실행해 커밋 메시지에 결과를 남긴다.

## 후속: 변형 보스 레인 통합 실패 2건 수리 (코덱스 리뷰, 2026-09-16)

리뷰가 지적한 WIP 기존 실패(이번 델타의 회귀 아님):

1. `stage5_hongryun_boss_skill_hud_renderer.gd` 가 홍련 카드만 알아 묵현·단홍 카드
   3장씩의 아이콘/툴팁을 돌려주지 않았다. `VARIANT_SKILL_CARD_SOURCES` 표로 6장을
   보스 자신의 FX/초상 비트맵 셀(명시 grid, 치수 추론 없음)에 연결하고, 툴팁은 상태가
   발행한 `name / description` + 기존 번역 키(`자동`·`보스 타격`·`쿨타임 %s초`·
   `결계 종료`)로만 조립한다. 프리웜 단계 3 에서 선적재(액터 렌더러 로더 캐시 공유),
   `get_asset_status().variant_card_textures` 계수 추가. 전용 카드 아트는 비트맵 레인
   후속(Codex) — 오면 표의 경로만 바꾼다.
2. `stage_clear_result_scene_config_builder.build_config()` 가 `stage_boss_variant` 를
   넣지 않아 결과 씬(`stage_clear_result_config_scene_handler` 가 meta 로 소비)이
   식별자를 잃었다. owner 의 `stage_boss_variant`(1층은 `stage1_boss_variant`)를 전달.

씰 `tests/stage5_variant_boss_skill_card_hud_smoke.gd` (CI/pre-push 추가): 두 변형
카드 3장씩 아이콘 존재·grid 셀 rect·경로·툴팁 4필드·프리웜 선적재·계수 6·미지 id 음성·
홍련 무변 + 결과 config 식별자(5층 두 변형·1층 레거시 키·무변형 owner 빈 문자열).
GREEN: 이 씰, `stage_clear_result_scene_config_builder_smoke`, `boss_skill_hud_gauge_cover_smoke`,
기하 씰, 터치 3파일 경고 0. 반증: 툴팁 분기·config 키 제거 → 43 FAIL 후 원복.
기준선 RED(별건): `boss_skill_card_trigger_marker_contract_smoke` 가 본 트리·격리 트리
모두에서 9개 렌더러 전부 "exactly once" 실패(HEAD 동일 stage1 파일 포함).
환경 RED: `boss_skill_card_hud_spec_smoke`·`boss_card_collider_all_stages_smoke` 는
단언 ok 후 폰트 임포트 부재(스파스 트리)로 wrapper RED.
묵현·단홍 통합 씰 2종은 WIP 전체가 있는 본 트리에서만 돈다. 수리 2파일과 새 씰을 본 트리
워킹에 배치한 뒤(착지 커밋 동승용, 미스테이징) 표준 래퍼로 실행:
`stage5_mukhyeon_integration_smoke: ok` · `stage5_danhong_integration_smoke: ok`(RED 7→0 각각) ·
`stage5_variant_boss_skill_card_hud_smoke: ok` · `stage_clear_result_scene_config_builder_smoke: ok` ·
`boss_card_collider_all_stages_smoke: ok`. `boss_skill_card_hud_spec_smoke` 는 본 트리에서만 툴팁
줄수/래핑 6건 RED — 그 씰 자체와 `language_settings*.gd` 가 타 레인 WIP 로 더티(격리 트리의
HEAD 씰은 단언 ok) → 별건.
