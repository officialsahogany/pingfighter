# 상승무공 발현 3슬롯 UI 구현 보고

## 기준과 범위

- 현행 확인 기준: `0dcc7c062edfd37f3d0dbd313de11f37381247d7`
- 최초 구현 착지: `0cd9414772b4e8879f05f76a6948659236e21940`
- 런타임 기능은 현행 코드를 읽어 보고했으며, 이번 수리에서는 상승무공 코드를 바꾸지 않았다.
- 별도 씬 파일 수정은 없다. 기존 전투 오버레이의 절차형 UI 소유자를 유지했다.

## 수정된 씬과 스크립트

최초 3슬롯 구현에서 바뀐 운영 스크립트는 다음 네 파일이다.

1. `godot/scripts/characters/perk_fusion_modal_layout.gd`
   - 상승무공 발현 전용 3카드 가로 배치와 슬롯별 이름 15%, 아이콘 40%, 설명 45% 영역을 정의했다.
   - 기존 뒤로가기와 확인 영역 대신 화면 하단의 단일 계속 영역을 발현 화면에 연결했다.
2. `godot/scripts/hud/perk_fusion_overlay_renderer.gd`
   - `set_ascension_slot`과 `bind_ascension_slots`로 3개 슬롯을 같은 구조로 초기화하고 실제 상승무공 데이터를 주입한다.
   - 획득 슬롯은 이름, 아이콘, 슬롯 전용 설명을 그리고, 빈 슬롯은 프레임과 설명 상자만 남긴 채 텍스트와 아이콘을 그리지 않는다.
   - 발현 모델과 레이아웃을 애니메이션 단계에서 준비해 첫 공개 프레임의 동기 로드와 반복 조립을 피한다.
3. `godot/scripts/hud/perk_fusion_cold_boot_cinematic.gd`
   - 합일 결과 아이콘의 사전 준비 크기를 공용 `FUSION_PAIR_DEFAULT_SIZE` 정본에서 읽도록 연결했다.
4. `godot/scripts/hud/runtime_perk_icon_renderer.gd`
   - 중앙 완성 무공 아이콘의 확대 표시가 선명하도록 합일 쌍 기본 합성 크기를 120x120으로 올렸다.

회귀와 실화면 검증을 위해 다음 파일도 함께 추가 또는 수정됐다.

- `godot/tests/feedback15_ascension_result_redesign_smoke.gd`
- `godot/tests/perk_fusion_byproduct_icon_smoke.gd`
- `godot/tools/feedback15_ascension_result_visual_qa.gd`
- `godot/tools/run_feedback15_ascension_result_vulkan_qa.ps1`
- `.github/workflows/godot-ci.yml`
- `godot/tools/run_pre_push_checks.ps1`

## 실제 데이터와 슬롯 연결

정본 입력은 합일 완료 기록의 `committed_record.byproducts`다.
`PerkFusionOverlayRenderer._record_byproduct_ids`가 기록 순서를 유지하면서 빈 ID를 빼고 중복 ID는 첫 등장만 남긴다. 그 뒤 `_bind_ascension_slots`가 세 슬롯을 먼저 빈 상태로 초기화하고, 앞에서부터 최대 3개를 같은 인덱스의 슬롯에 넣는다.

각 획득 슬롯의 필드는 다음 경로로 채워진다.

- 이름: `PerkFusionLocalization.byproduct_name(byproduct_id)`
- 아이콘: `byproduct_id`를 `RuntimePerkIconRenderer`에 전달
- 설명: `PerkFusionLocalization.byproduct_detail(byproduct_id, payload, source_labels)`
- 개별 보정값: `committed_record.byproduct_payloads[byproduct_id]`

획득 개수별 매핑은 다음과 같다.

| 획득 데이터 | 슬롯 1 | 슬롯 2 | 슬롯 3 |
|---|---|---|---|
| 1개 `[A]` | A | 빈 프레임 | 빈 프레임 |
| 2개 `[A, B]` | A | B | 빈 프레임 |
| 3개 `[A, B, C]` | A | B | C |

빈 슬롯도 카드 프레임과 슬롯 전용 설명 상자를 유지한다. 다만 `occupied=false`이며 이름, 아이콘 ID, 설명은 모두 빈 문자열이다. 실제 그리기 경로도 빈 슬롯에서 텍스트와 아이콘 호출 전에 반환하므로 `-`, `???`, `미획득` 같은 대체 문구를 만들지 않는다.

## 생산 경로와 회귀 씰

생산 그리기 경로는 `BattleSceneDrawer`에서 `RuntimePerkOverlayRenderer`를 거쳐 `PerkFusionOverlayRenderer`의 상승무공 발현 분기로 이어진다. 발현 완료 입력은 기존 모달 입력 소유자가 처리하고, 새 레이아웃의 `ascension_continue_rect`는 기존 `confirm` 동작으로 연결된다.

`feedback15_ascension_result_redesign_smoke.gd`는 다음 계약을 고정한다.

- 1개, 2개, 3개 기록이 슬롯 1, 2, 3에 순서대로 연결됨
- 남은 빈 슬롯의 이름, 아이콘, 설명이 비어 있고 실제 텍스트 그리기 호출이 0회임
- 기존 공용 한 줄 결과 요약 경로가 호출되지 않음
- `BattleSceneDrawer`부터 실제 상승무공 렌더러까지 생산 경로를 통과함
- 발현 진입과 결정 입력 동작이 유지됨
- 760x750 및 2020x1246 화면에서 3카드 배치와 설명 영역이 계약 범위에 들어옴

실화면 도구 `feedback15_ascension_result_visual_qa.gd`는 1개 획득과 3개 획득 화면을 창 모드 Vulkan으로 캡처하고, 정적 LOD에서 슬롯 지오메트리가 흔들리지 않는지도 확인한다.

## 2026-09-04 현행 재확인

이번 보고서 작성 시 `feedback15_ascension_result_redesign_smoke.gd`를 현행 생산 경로로 다시 실행했다.

- `slots=1/2/3`
- `empty_text=0`
- `legacy_summary=0`
- `production_path=drawer/overlay/fusion`
- `removed_route_red=1`
- `feedback15_ascension_result_redesign_smoke: ok`
