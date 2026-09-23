# 호란 화기 배치 3·4 관제탑 검수 (2026-09-23)

- 대상: 배치 3 `3999a7a68` (`codex/commando-hwangyeok-batch3-20260923`, 기준선 `0261e9333`),
  배치 4 `b92b2fcae` (`codex/commando-hwangyeok-batch4-20260923`, 기준선 `39bfb4625`).
- 지시문: `docs/commando_hwangyeok_batch3_4_codex_directive_2026_09_23.md` (`696da4a52`).
- 판정: 원화 채택. 착지 = 배치 3 원화, 배치 4 원화(배치 3 위로 재배치), 검수 수리 커밋 순서.

## 독립 판독

Codex 격리 트리의 실제 PNG 바이트를 다시 쟀다(`D:/tmp/horan_b34_review/verify_assets.py`).

| 자산 | 캔버스 | 판독 |
| --- | --- | --- |
| 벽력완구 조준 오버레이 | 448x800 | 알파 상자 (89,22)-(359,751), 가운데 x=224. 총구 행 y=64 폭 270px(나팔 아가리), 피벗 행 y=672 폭 66px(손잡이), 피벗 알파 254 |
| 질려포통 조준 오버레이 | 416x512 | 알파 상자 (32,26)-(385,457). 총구 행 y=64 폭 113px(통 아가리), 피벗 행 y=448 폭 34px(바닥 고리), 피벗 알파 252 |
| 화조뢰 조준 오버레이 | 704x640 | 알파 상자 (28,43)-(675,578). 총구 행 y=48 폭 6px(부리 끝), 피벗 행 y=576 폭 15px(연살 끝), 피벗 알파 255 |
| 무공 구슬 5장 | 1254 | 금테 채움 0.919~0.944. 기존 환격전 구슬(단총통·삼안속총·연주총통·투망총통·신기화전)은 0.923. 재장약 술과 화조뢰 날개가 금테 밖으로 약 1.7% 넘는다(HUD 48px 기준 1px 미만) |
| HUD 아이콘 3장 | 512 | 모서리 투명, 여백 30px 이상 |
| 벽력완구 반동 시트 | 2048, 4x4 | 16칸 모두 셀 경계에 닿지 않음. f15=f0(알파 차 0) |
| 질려포통 설치 시트 | 2048, 4x4 | 셀 경계 닿음 없음. 설치·점화·무장 일회성이라 f15≠f0 |
| 화조뢰 대기 시트 | 1024, 4x4 | 셀 경계 닿음 없음. f15=f0 |
| HUD 화기 틀 | 272x448 | 알파 상자 (8,9)-(265,437), 기존 틀 (8,10)-(264,437)과 같은 자리 |
| 질려포통 설치물 | 512 | 알파 상자 (56,75)-(456,474), 기존 (46,77)-(466,474)와 같은 발자국 |
| 질려포통 포획·발사 시트 | 2048, 4x4 | 셀 경계 닿음 없음. 가운데 x 흔들림 8px 이하 |
| 신기화전 편대 | 1024x512 | 불투명 픽셀 37,707개 전부 렌더러 소스 사각 (270,41,483,430) 안. 화살촉이 오른쪽(비행 방향) |
| 발화통 | 512x256 | 쇠마개(코)가 오른쪽 u=1, 불꽃·연기가 왼쪽 꼬리 |

임포트: 조준 오버레이·구슬·HUD 틀 9장은 무손실, 나머지 11장은 VRAM(`s3tc_bptc`+`etc2_astc`).
ETC2/ASTC를 켠 스크래치 프로젝트에서 다시 임포트하면 `.import` 20개가 Codex 파일과 바이트 동일하고,
ctex·md5도 정상이다. 새 UID 20개는 HEAD 추적 파일과 겹치지 않는다.

## 검수 수리

- 벽력완구 구슬 정규화 항목 제거. `SkillOrbTextureNormalizer` 의 `"bazooka"` 항목(crop_zoom 1.08,
  inner_fill 0.98)은 옛 256px 구슬의 모자란 채움(0.91)을 형제 구슬만큼 키우던 보정이었다. 새 구슬은
  형제와 같은 1254 캔버스·채움 0.92 라서, 이 보정을 거치면 256 으로 줄어든 뒤 채움 0.98 로 부풀어
  가장자리 여백이 2px 로 준다. 또 전투 스킬 아이콘 맵·원형 스킬 HUD·해금 별칭을 처음 쓸 때마다
  1254px `get_image` 읽기와 Lanczos 축소, 6만 5천 픽셀 GDScript 원형 마스크를 치른다.
  배치 3 착지만으로 `commando_skill_orb_texture_normalizer_smoke` 가 RED(해금 별칭 여백·가장자리·
  가로·세로 채움 4건)였다. Codex 집중 스모크 목록에 이 스모크가 없어 잡히지 않았다.
- `commando_skill_orb_texture_normalizer_smoke` 를 새 계약으로 바꿨다. 등록부는 환격전 구슬을 가리키고,
  정규화기는 그 구슬을 같은 객체로 돌려준다. 목록에 남은 id(smasher_wheel)는 여전히 정규화돼 공허 GREEN
  이 아니다. 전투 아이콘 맵·해금 별칭 모두 1254 원본 캔버스를 유지하고, 형제(단총통) 구슬과 채움이
  ±0.02 안이며, 모서리는 투명하다.
- `horan_weapon_overlay_windowed_qa` 추가. 트윈스틱 실창 QA 는 단총통 하나만 본다. 이 QA 는 무기 8종을
  실제 1층 전투(760x750 Vulkan)에서 손에 쥐고 가운데·오른쪽 조준 대기를 찍는다. 그 무기의 오버레이를 뺀
  캡처와의 픽셀 차이가 앵커 표(draw_size·muzzle)로 계산한 총구 반경 안에만 있는지 본다.

## 배치 4 재배치

배치 4 기준선(`39bfb4625`)에는 배치 3이 없다. 선택기 포획 시트 경로 줄과 선택기 스모크 기대 2줄이 배치 3이
바꾼 줄과 맞닿아 cherry-pick 이 충돌했다. 배치 3 쪽 파일에 배치 4 자신의 줄 치환 3개만 다시 얹었다.
두 원화 커밋의 numstat 는 Codex 원본 커밋과 같다.

## Codex 전체 에디터 임포트 파서 오류 3건

Codex 격리 트리의 에디터 전수 임포트가 기록한 파서 오류 3건(`tower_ascent_resume_entry_fixture.gd`,
`smasher_void_phantom_smoke.gd`, `tower_ascent_run_settlement_smoke.gd`)은 배치 범위 밖이며 본 트리 HEAD
`3e5059899` 에서도 그대로 재현된다. `smasher_void_phantom_smoke` 는 `boss_ai_state.gd` 에 없는
`VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE` 를 참조하고, `tower_ascent_run_settlement_smoke` 는 코루틴
`begin_run_settlement()` 를 `await` 없이 부른다. 둘 다 이번 착지와 무관한 기준선 RED 다.

## 검증

게이트 트리(본 트리 HEAD `3e5059899` 와 같은 트리 위)에서 같은 집중 스모크 28개를 배치 전·후로 돌렸다.

| 스모크 묶음 | 배치 전 | 배치 3·4 + 수리 후 |
| --- | --- | --- |
| 호란 화기·HUD·조준·자원·무전·발사 시트·벽 미끄럼·선택 화면·Stage 1 액터·HUD 배치·승리 리플레이 등 24개 | PASS | PASS |
| `commando_skill_orb_texture_normalizer_smoke` | PASS | 배치만: RED(해금 별칭 4건) → 수리 후 PASS |
| `commando_firearm_tooltip_smoke` | FAIL(한글 무기 이름 기대값 5건) | 같은 FAIL |
| `stage1_pillar_scene_prewarm_smoke` | FAIL(300초 시간 초과) | 같은 FAIL |
| `smasher_void_phantom_smoke`, `tower_ascent_run_settlement_smoke` | FAIL(파서 오류) | 같은 FAIL |

- 수리 반증: `"bazooka"` 정규화 항목 복구 → RED(256px·채움 0.98), 등록부 옛 256px 구슬 → RED. 둘 다
  바이트 동일 복원.
- 수정·추가 `.gd` 12개 경고 0, headless load 통과, `git diff --check` 통과.
- 실창: `tools/run_horan_weapon_overlay_windowed_qa.ps1` 통과. 760x750 Vulkan, 무기 8종 × 가운데·오른쪽
  16캡처. 오버레이 차분은 전부 그 무기 키로 총구 반경 안에만 있다(반경 밖 0). 확대 보드
  [review_weapon_overlay_board.png](review_weapon_overlay_board.png). HUD 선택기와 현장 설치물·포획·발사·
  편대·발화통 실창은 Codex Vulkan 캡처(같은 PNG, 같은 프로덕션 렌더러)로 갈음한다.
- QA 첫 실행은 삼안속총에서 오버레이 차분 0 으로 실패했다. 원인은 QA 쪽이다. 컨트롤러가 매 틱 스킬 설정의
  장착 목록으로 무기를 다시 맞추므로(`sync_equipped_permanent`), 무기 컨트롤러에 직접 해금한 무기는 첫 틱에
  단총통으로 돌아갔다. QA 는 스킬 설정에 장착해 쥐여 주고, 캡처마다 쥔 무기를 확인한다.
