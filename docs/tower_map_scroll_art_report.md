# 탑 등정 지도 방여도 아트 후보 보고

- 브리프: `docs/tower_map_scroll_art_brief.md`
- 지정 리비전: `993d505bd4bcf9b36511f45f4274049fa09b96ec`
- 상태: **후보 제출 완료 / 사용자 승인 대기 / 런타임 승격 안 함**
- 생성 방식: Codex built-in `image_gen` (`stylized-concept`), API/CLI 폴백 미사용

## 필수 제출 4종

| 제출물 | 파일 | 확인 내용 |
|---|---|---|
| 접촉 시트 | [`evidence_contact_sheet.png`](art_candidates/tower_map_scroll/evidence_contact_sheet.png) | 공용 종이, 인간계 3종, 신선계 3종, 편액, 경로 3상태 |
| 타일 이음매 3연 | [`evidence_tile_seams_3x.png`](art_candidates/tower_map_scroll/evidence_tile_seams_3x.png) | 인간계 마을·신선계 구름 밴드를 각각 세로 3회 반복 |
| 아이콘 합성 | [`evidence_icon_composite.png`](art_candidates/tower_map_scroll/evidence_icon_composite.png) | 승인된 실제 노드/보스 PNG 10종을 월드 1px 기준으로 합성 |
| 2.15배 줌 프리뷰 | [`evidence_zoom_2_15x_preview.png`](art_candidates/tower_map_scroll/evidence_zoom_2_15x_preview.png) | 692×326 월드 크롭을 2.15배로 표시한 1488×701 프리뷰 |

보조 증거:

- 정확한 월드 크롭: [`evidence_zoom_world_crop_692x326.png`](art_candidates/tower_map_scroll/evidence_zoom_world_crop_692x326.png)
- 경로 브러시 3상태 각각의 세로 3연: [`evidence_route_brush_seams_3x.png`](art_candidates/tower_map_scroll/evidence_route_brush_seams_3x.png)
- 현행 `_draw_immortal_realm_backdrop` 도형을 옮긴 정적 충돌 모의: [`evidence_immortal_backdrop_compatibility.png`](art_candidates/tower_map_scroll/evidence_immortal_backdrop_compatibility.png)

## 후보 자산

- 공용 종이: `common_hanji_paper_candidate.png` — 692×320 RGB
- 인간계: `human_realm_01_mountain_candidate.png`, `human_realm_02_village_candidate.png`, `human_realm_03_river_candidate.png` — 각 692×320 RGBA
- 신선계: `immortal_realm_01_islands_candidate.png`, `immortal_realm_02_cloud_cranes_candidate.png`, `immortal_realm_03_pavilions_candidate.png` — 각 692×320 RGBA
- 경로: `route_brush_unselected_candidate.png`, `route_brush_available_candidate.png`, `route_brush_completed_gold_candidate.png` — 각 72×320 RGBA, 상태를 색/재질 레이어로 분리
- 층 관문 편액: `floor_gate_plaque_candidate.png` — 620×48 RGBA, 문자·숫자 없음

선택 후보·증거·원본과 실제 아이콘 입력의 SHA-256은 [`candidate_manifest.json`](art_candidates/tower_map_scroll/candidate_manifest.json)에 기록했다. 선택 프롬프트는 [`prompt_set.md`](art_candidates/tower_map_scroll/prompt_set.md), 재현 빌드는 [`build_candidates.py`](art_candidates/tower_map_scroll/build_candidates.py)에 있다.

## QA 결과

- 공용 종이 위·아래 경계 행 RGB 평균 절대 오차: **0.0**.
- 경로 3상태 위·아래 경계 행 RGBA 평균 절대 오차: **각 0.0**.
- 모든 지형 밴드의 상·하 32px 비투명 픽셀: **0**.
- 노드 행 중앙 통로에서 `alpha >= 24` 점유율: 최대 **0.033%**.
- 종이는 `PAPER_DEEP #d7bd88`~`PAPER #f1dfb8`, 지형은 `INK #30271f`~`INK_SOFT #665343` 계열로 정규화했다. 인간계·신선계는 색이 아니라 소재로만 구분한다.
- 인간계·신선계 첫 생성본은 풍경화/원근 성향으로 내부 반려하고, 접촉 시트와 매니페스트에는 평면 고지도 기호로 다시 생성한 v2만 선택했다.
- 신선계 현행 연출과의 비교는 **정적 모의만 확인**했다. 실제 Godot 런타임 합성은 승인 전 승격 금지 때문에 의도적으로 미수행이다.

## 승격 보류

`godot/assets` 복사, `.import` 생성, 로더/프리웜, 렌더러 배선, 절차 폴백 변경, 커밋, 푸시는 모두 수행하지 않았다. 사용자 승인 또는 수정 지시가 올 때까지 이 후보 상태에서 멈춘다.

---

## rev2 — 지형 밴드 6종 교체 후보 (2026-08-20)

- 개정 브리프: `docs/tower_map_scroll_art_brief_rev2.md`
- 기준 HEAD: `6c674ccb64e9cebdb8c4b09abd509e958e00a1ba`
- 완료 직전 확인 HEAD: `fac0dc39cfa550176567bc2937f8111528e55ad4` — 작업 중 외부에서
  기준 HEAD의 후손으로 이동했으며, 이 작업은 체크아웃·커밋을 수행하지 않았다.
- 상태: **rev2 후보 제출 / 사용자 판정 대기 / 승격 안 함**
- 교체 범위: 반려된 지형 밴드 6종만 새로 만들었다. 공용 종이, 층 관문 편액,
  경로 브러시 3상태는 후보 A 파일을 그대로 참조한다.

### 필수 제출 6종

| 제출물 | 파일 | 판정 초점 |
|---|---|---|
| 접촉 시트 | [`evidence_contact_sheet_rev2.png`](art_candidates/tower_map_scroll_rev2/evidence_contact_sheet_rev2.png) | 신규 지형 6종과 유지 자산을 한 화면에서 비교 |
| 타일 이음매 3연 | [`evidence_tile_seams_3x_rev2.png`](art_candidates/tower_map_scroll_rev2/evidence_tile_seams_3x_rev2.png) | 인간계 마을·신선계 운해를 각각 세로 3회 반복 |
| 실제 아이콘 합성 | [`evidence_icon_composite_rev2.png`](art_candidates/tower_map_scroll_rev2/evidence_icon_composite_rev2.png) | 승인된 실제 노드 PNG, 현행 반경 6/13px 및 아이콘 배율 1.55 적용 |
| 2.15배 줌 프리뷰 | [`evidence_zoom_2_15x_preview_rev2.png`](art_candidates/tower_map_scroll_rev2/evidence_zoom_2_15x_preview_rev2.png) | 692×326 월드 크롭을 실제 판정 배율인 1488×701로 표시 |
| v1 밀도 비교 | [`evidence_v1_density_comparison_rev2.png`](art_candidates/tower_map_scroll_rev2/evidence_v1_density_comparison_rev2.png) | v1 원본을 승인 종이에 놓은 화면과 인간계 산악 rev2를 같은 크기로 비교 |
| 아이콘 국소 저대비 | [`evidence_icon_local_contrast_closeup_rev2.png`](art_candidates/tower_map_scroll_rev2/evidence_icon_local_contrast_closeup_rev2.png) | 처리 전/후/6배 차분을 확대해 반경 32px 밖 무변경을 표시 |

보조 증거: 정확한 월드 크롭은
[`evidence_zoom_world_crop_692x326_rev2.png`](art_candidates/tower_map_scroll_rev2/evidence_zoom_world_crop_692x326_rev2.png)다.

### 신규 지형 후보 6종

- 인간계: [`human_realm_01_mountain_candidate_rev2.png`](art_candidates/tower_map_scroll_rev2/human_realm_01_mountain_candidate_rev2.png),
  [`human_realm_02_village_candidate_rev2.png`](art_candidates/tower_map_scroll_rev2/human_realm_02_village_candidate_rev2.png),
  [`human_realm_03_river_candidate_rev2.png`](art_candidates/tower_map_scroll_rev2/human_realm_03_river_candidate_rev2.png)
- 신선계: [`immortal_realm_01_islands_candidate_rev2.png`](art_candidates/tower_map_scroll_rev2/immortal_realm_01_islands_candidate_rev2.png),
  [`immortal_realm_02_cloud_cranes_candidate_rev2.png`](art_candidates/tower_map_scroll_rev2/immortal_realm_02_cloud_cranes_candidate_rev2.png),
  [`immortal_realm_03_pavilions_candidate_rev2.png`](art_candidates/tower_map_scroll_rev2/immortal_realm_03_pavilions_candidate_rev2.png)

모두 **692×320 RGB 불투명 타일**이다. 산·강·운해는 풍경화 원근이 남은 첫
시도를 내부 반려하고 직하 시점 등고선 도해로 다시 생성했다. 마을과 옥루각도
정면 입면이 남은 첫 시도를 내부 반려했다. 중앙에는 낮은 등고선, 안개, 물결,
구름 흐름을 계속 두고, 넓은 베이지 안전 띠를 만들지 않았다.

### 그린키 대안 판정

- **가. 승인 종이에 직접 굽기 — 채택.** 생성 원화를 휘도 기반 먹 농담으로
  정규화한 뒤 승인된 종이 픽셀에 바로 합성해 최종 RGB를 만든다. 알파와 색상
  키가 없으므로 v1의 빨강·노랑 매트 잔사가 생길 경로가 없다.
- **나. 휘도 차분 매트 — 별도 매트로는 미채택.** 휘도 차는 먹 농담과 팔레트
  정규화에만 사용했고, 투명 레이어를 만들지 않았다.
- **다. 직접 투명 생성 — 미채택.** 선택 원화가 진짜 알파가 아닌 RGB이므로
  투명 출력을 추정하지 않았다.

### rev2 QA

- v1 밀도는 승인 종이 대비 양의 휘도 차 평균으로 정규화했다. 6종 결과는
  **87.49~87.50%**로 목표 85~90% 안이다.
- 중앙 가로 60%의 평균 먹 밀도는 각 타일 전체 평균의 **76.51~95.54%**다.
  중앙을 비운 타일은 없다.
- 가능한 노드 좌표는 타일 로컬 `x=186/346/506`, `y=86/246`로 잡았다.
  반경 14px 안은 먹 대비 45%, 반경 32px까지 완만히 복귀한다. 실제 결과의
  원 안 밀도는 처리 전의 **69.26~71.80%**, 원 밖 최대 RGB 변화는 **0**이다.
- 모든 타일의 첫째·마지막 행 RGB 경계 오차는 **0.0**, 승인 종이 외곽 행과의
  오차도 **0.0**이다. 상·하 32px의 먹 밀도는 내부의 **22.88~53.47%**로
  낮아지며, 불투명 종이색으로 수렴한다.
- 6종 모두 `R >= G >= B`인 종이·먹 대역 픽셀 100%다. 초록·청록·빨강 매트
  잔사와 알파 채널이 없다.
- 생성물 14개(지형 6, 증거 7, 매니페스트 1)를 연속 두 번 재빌드해 SHA-256
  불변을 확인했다: **deterministic rebuild: ok (14 files)**.
- 유지 자산 SHA-256은 빌드 전후 동일하다.
  - 종이 `2f7400766d75d06485139f48701d3af265787da434f694807fb932e630525a9d`
  - 편액 `0dc67c57140145780dd000517e4c89548eff034187f129128e8f676c755ee82b`
  - 경로(미선택) `02adb5087bdba633815e11fe63838398639e44a31725f3c64af7d63848326a30`
  - 경로(선택 가능) `2bcaa75cd208634abb8a4e693e63a6033eef00862f4884646cf90b4b72a7d681`
  - 경로(완료 금박) `4dc59427b72739475680bfbb9659ecf3267a2c362493ee32275abf3cf73a9d47`

원화·후보·증거·승인 아이콘 입력의 해시는
[`candidate_manifest_rev2.json`](art_candidates/tower_map_scroll_rev2/candidate_manifest_rev2.json),
생성 계약은 [`prompt_set_rev2.md`](art_candidates/tower_map_scroll_rev2/prompt_set_rev2.md),
결정적 재빌드는 [`build_rev2_candidates.py`](art_candidates/tower_map_scroll_rev2/build_rev2_candidates.py)에 기록했다.

### rev2 승격 보류

정적 아트 후보만 만들었다. `godot/assets` 복사, `.import` 생성, Godot 배선,
런타임 교체, 커밋, 푸시는 수행하지 않았다. 따라서 승인 전 런타임 검증도
의도적으로 실행하지 않았으며, 사용자 판정이 올 때까지 이 상태에서 멈춘다.
