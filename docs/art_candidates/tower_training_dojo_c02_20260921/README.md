# 수련장 도장 무드 업그레이드 (C02) — 2026-09-21

사용자 레퍼런스 목업(`reference/tower_training_dojo_mockup_reference_1672x941.png`)을
기준으로 수련장(탑 훈련 노드) 화면을 "한지 위 UI" 에서 "누각 마루에서 내다보는
수묵 도장" 으로 올린다. 레이아웃(카드 4장 좌 / 수련 무대 + 능력치 판 우 / 업무 종료
하단)은 C01 그대로이고, 아래 두 레인으로 나눠 착지한다.

## 레인 분할 (CLAUDE.md 픽셀 소스 기준)

| 요소 | 레인 | 상태 |
| --- | --- | --- |
| 카드 초점 후광(키보드 선택·hover·누름), 무대 명판 "수련 미리보기", 홍매화 꽃잎 드리프트, C02 선택 역할 카탈로그·그리기 자리 | Claude 절차 (이 배치) | 착지 |
| 풀블리드 도장 배경, 무대 안창(벽·족자·등잔·마루), 제목 구름 장식, 낙관 | Codex imagegen 비트맵 | 착지(Codex `1d973f89f` 검수 착지 2026-09-22) |

Codex 지시문: `docs/tower_training_dojo_c02_imagegen_codex_directive_2026_09_21.md`.

## 절차 레인이 붙인 것

- `scripts/tower_ascent/tower_training_ui_art_catalog.gd` — `OPTIONAL_ROLES`
  (`background_c02` / `stage_interior_c02` / `title_flourish_c02` / `title_seal_c02`),
  경로·승인 크기·조용한 부재 처리. C01 번들 준비 판정(`is_ready`)에는 관여하지 않는다.
- `scripts/tower_ascent/tower_noncombat_node_background_catalog.gd` — `training` 배경은
  C02 가 있으면 C02, 없으면 C01 한지.
- `scripts/tower_ascent/tower_training_presentation_renderer.gd` — 무대 안창(C01 액자
  속면 위, 액자 테 안쪽), 명판(액자 윗변 위, 판정 게이지가 보이면 숨김), 제목 장식
  (왼쪽 원본 + 오른쪽 미러, 낙관은 설명 오른쪽), 카드 초점 후광(2:1 둥근 사각 램프
  텍스처를 카드보다 24px 키워 그려 실루엣 바깥에서만 꺼지는 빛 — 상자 테두리 아님),
  꽃잎 드리프트 호출.
- `scripts/tower_ascent/tower_training_petal_drift_renderer.gd` — 승리 진달래 아틀라스
  재사용, 인덱스 해시 결정론 레인, 레터박스 띠 안에서만, 정적 LOD 6장 / 기본 14장,
  draw 경로 무할당.
- `scripts/tower_ascent/tower_ascent_node_modal_localization.gd` — `KEY_TRAINING_STAGE_TITLE`
  7개 로케일.
- 씰 `tests/tower_training_dojo_polish_smoke.gd` (CI/pre-push 등재).

## 캡처 (Vulkan, 2020x1246, `tools/run_tower_training_relayout_visual_qa.ps1`)

- `qa/01_idle_focus_halo_plaque_petals_2020x1246.png` — 유휴: 카드 1 은은한 후광,
  무대 명판, 양쪽 여백 꽃잎.
- `qa/02_hover_focus_halo_2020x1246.png` — 카드 1 hover: 후광 가득.
- `qa/03_c02_landed_idle_2020x1246.png` — C02 4장 착지 뒤 유휴: 도장 배경·안창·제목 장식·낙관.
- `qa/04_c02_landed_card_hit_gauge_2020x1246.png` — 카드 타격: 판정 게이지가 뜨고 명판은 숨음.
- `qa/codex/` — Codex 레인 자체 캡처 2장(격리 트리, 같은 QA 툴).
- `qa/05_c02_tone_v2_idle_2020x1246.png` — 배경 톤 v2(어둡게) 뒤 유휴. 상태 문구는 마루 위 한지색+먹 외곽선.
- `qa/05b_background_tone_compare_white_ball.png` — 원본(중앙 명도 0.95) / 후보 A(0.745) / 채택 C(0.70) 에 흰 공 표본을 얹은 비교.

## 배경 톤 v2 (2026-09-22)

사용자: "배경이 너무 하얘서 노드 선택 공 발사 때 흰 공이 안 보인다". 원인은 지시문의 안전영역 명도 하한(0.78)을 Codex 가
0.95 로 과하게 밝게 잡은 것. 구도는 그대로 두고 채널별 곱(0.78, 0.73, 0.64)으로 중앙 명도 0.95 → 0.70(C01 한지 0.68 수준,
목업 0.60 보다 살짝 밝음). 흰 공 표본이 세 후보 위에서 어떻게 읽히는지는 05b 참고. 어두워진 마루 위에 놓이는 상태 문구는
C02 배경이 있을 때만 한지색 글자 + 먹 외곽선으로 그린다(`status_text_style = deck_paper_outlined`).

## C02 착지 기록 (2026-09-22)

Codex 커밋 `1d973f89f`(브랜치 `codex/training-dojo-c02-20260921`, 기준 8de3ae827)의 PNG 4장 + `.import` 4개 +
매니페스트 + 캡처 2장을 그대로 승격. 관제탑 검수: 크기 4/4 일치, 투명 자산 알파 bbox 여백·가장자리 알파 0(밝은/어두운
합성 프린지 없음), `.import` BOM 없음·uid 줄 없음·경로 MD5 해시 일치, 매니페스트 sha256 = 실제 파일. ctex/md5 는 Codex 의
격리 임포트 프로젝트(같은 Godot 4.6.2) 산출물을 본 트리 캐시에 시딩. 동반 코드: 카탈로그의 선택 역할 로드 계수를 C01
GRT-042 계수(`load_attempt_count == 4`)와 분리(`optional_load_attempt_count`), 씰은 착지 여부를 읽어 유휴 프레임 기대값을
정한다(착지 시 안창 1·장식 2·낙관 1, 역할을 비우면 0).

## C02 비트맵 계약 (Codex 산출물이 맞춰야 하는 것)

| 역할 | 경로 | 크기 | 알파 | 그려지는 자리 |
| --- | --- | --- | --- | --- |
| background_c02 | `godot/assets/ui/tower_training_screen/c02/tower_training_background_imagegen_c02.png` | 1920x1080 | 불투명 | 풀스크린 cover 크롭(중앙 기준) |
| stage_interior_c02 | `.../tower_training_stage_interior_imagegen_c02.png` | 1024x500 | 불투명 | C01 무대 액자 안창(기준 381x186, 액자 12px 안쪽) |
| title_flourish_c02 | `.../tower_training_title_flourish_imagegen_c02.png` | 512x160 | 투명 | 제목 왼쪽(원본)·오른쪽(미러), 높이 22 기준 px |
| title_seal_c02 | `.../tower_training_title_seal_imagegen_c02.png` | 160x160 | 투명 | 설명 문장 오른쪽, 20 기준 px |

크기가 승인값과 다르면 그 역할만 조용히 거부되고 C01 표시가 유지된다.

### 안전 영역(배경)

기준 캔버스 760x750 이 화면 높이에 맞춰 중앙 정렬된다. 1920x1080 에서 콘텐츠는
x 413~1507(21%~79%), 카드 열 x 488~841, 무대·능력치 x 862~1445, 제목 y 75~190.
따라서 배경의 **중앙 x 21%~79%, y 6%~92% 는 밝은 한지 톤(명도 0.78 이상)** 이어야
카드·판 위 텍스트가 읽힌다. 기둥·석등·꽃가지·현판 같은 강한 형태는 바깥 21% 와
아래 10% 에 둔다. 21:9 창에서는 위·아래 13% 가, 1:1 창에서는 좌우 22% 가 잘린다.
