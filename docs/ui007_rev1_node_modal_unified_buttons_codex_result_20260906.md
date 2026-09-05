# UI-007 rev1 결과 — 노드 모달 통일 버튼

기준: `da851cabfdefed5476ad13be36c4b506b56ba97d` (지시문 발행 커밋 `081ea7fb0`의 부모).
브랜치: `codex/ui007-rev1-node-modal-unified-buttons-20260906`.
격리 트리: `D:/codex_tmp/bosspong_ui007_rev1_20260906`.
본 트리 편집·통합·푸시 없음. 승인된 v1 버튼 아트와 입력 오너는 수정하지 않았다.

## 변경과 생산 경로

`TowerAscentFlowRenderer`의 기존 `_campfire_unified_button_drawer`와 부트 프리웜을
공유한다. 글자 버튼은 라이브 라벨/비용의 실제 폭과 글꼴 ascent/descent를 측정해
드로어의 `label_rect` 안에 맞춘다. 말줄임/문자 제거는 하지 않는다. 새 draw 경로에서
리소스 로드·텍스처/드로어 생성은 없다. 정적 HUD와 고주사 LOD는 기존 컨텍스트를
따르며 엔딩은 같은 품질 오너의 LOD 판정을 사용한다.

아래는 실제 `draw_fullscreen_node_modal` / `draw` 실행에서 수집한 receipt다.
해상도 760×750과 2020×1246 모두 같은 경로를 통과했다.

| 표면 | 변경한 생산 소비처 | 화면당 receipt | 정방향 route | 역할/포인터 |
|---|---|---:|---|---|
| 상점 스택 나가기 | `_draw_modal_action_row` | 1 | `unified_nine_patch` | secondary, idle/hover/pressed |
| 파계승 업무 종료 | `_draw_modal_action_row` | 1 | `unified_nine_patch` | secondary, idle/hover/pressed |
| 샘터 첫 방문 떠나기 | `_draw_guardian_spring_menu_actions` → 공용 행 | 1 | `unified_nine_patch` | secondary, idle/hover/pressed |
| 샘터 캡슐 돌아가기 | `_draw_guardian_spring_capsules` → 공용 행 | 1 | `unified_nine_patch` | 실제 3캡슐 모드, secondary, idle/hover/pressed |
| 샘터 아니오/예 | `_draw_guardian_spring_confirmation` | 2 | `unified_nine_patch` | 아니오 secondary, 예 primary, 기존 확인 선택 인덱스 |
| 스크립트 이벤트 최종 선택 | `_draw_scripted_event_options` | 2 | `unified_nine_patch` | 선택 primary, 기존 모달 hover/pressed, disabled |
| 엔딩 선택 | `_draw_ending_choice` | 2 | `unified_nine_patch` | 기존 선택 상태 primary/hover |
| 샘터 카드 드로어 부재 fallback | `_draw_guardian_spring_menu_actions` → 공용 행 | 3 | `unified_nine_patch` | 선택 primary, 비용 우측 배치, 떠나기 secondary |
| 페이지 이전/다음 | `_draw_node_modal_page_controls` | 2 | `unified_nine_patch` | secondary, idle/hover/pressed, 첫 페이지 이전 disabled |

태극노인 카드 드로어 부재 fallback도 동일 인스턴스에 연결했다. 기존의 pressed 시
축소 rect를 hit rect로 잘못 전달하던 fallback 표현을 제거하고 원래 입력 rect를
receipt에 남긴다. 모닥불 프리젠테이션 비활성 시 공용 행 경로 역시 자동 적용된다.
상점 `draw_ops` 진단도 이전 평면 버튼의 4회 고정값에서 receipt 값으로 연결했다.
승인 아트 경로에서 비용 없는 나가기 버튼은 9개 텍스처 영역 + 라벨 1회 = 10회다.

엔딩 입력 오너에는 원래 mouse-motion hover/press 유지 상태가 없다. 캡처의
`ending_hover_*`는 기존 키보드 RIGHT 입력으로 선택을 옮긴 결과이며, 새 마우스 입력
경로를 만들지 않았다. 샘터 확인은 기존 mouse-motion 선택 경로를 사용했다.

## 정방향 / 역방향 씰

- 정방향: `ui007_node_modal_unified_button_smoke: ok`, 래퍼
  `Smoke summary: PASS=1 FAIL=0 TOTAL=1`.
- 기본 7표면×2해상도, 생산 top-corner 선택/히트, 고정 hit rect, hover/pressed,
  disabled, reduced LOD, 7로케일 (`ko/en/zh/ja/es/pt-BR/ru`) 라벨 폭/높이 검사.
  샘터 fallback 비용 행도 7로케일 검사. 캡처 실행 receipt 총 157개.
- `ui007_page_seal: width=40 hit_rect=owner idle_hover_pressed=1 disabled=1 advance=1`.
  페이지 버튼 상단 모서리 press/release가 정확히 한 페이지를 전환한다.
- 역방향 환경 `FEEDBACK16_Q3_REMOVE_UNIFIED_BUTTON_ROUTE=1`: 7표면과 페이지 모두
  `route=removed`가 되고 `ui007_node_modal_unified_button_smoke: FAIL=157`,
  `Smoke summary: PASS=0 FAIL=1 TOTAL=1`, 내부 스모크 및 래퍼 실패를 확인했다.
  실행 후 환경 복원. 실패를 삼켜 GREEN으로 보고하지 않았다.
- 복원 후 회귀: `Smoke summary: PASS=10 FAIL=0 TOTAL=10`,
  `All Godot smoke tests passed.`
  신규 씰 + `tower_node_modal_pointer_smoke`,
  `tower_guardian_spring_presentation_smoke`, `tower_guardian_spring_runtime_path_smoke`,
  `tower_ascent_scripted_event_smoke`, `tower_scripted_event_dialogue_line_smoke`,
  `tower_scripted_event_currency_fx_smoke`, `tower_scripted_event_shadow_portrait_smoke`,
  `feedback17_w_campfire_rework_smoke`, `feedback16_q3_unified_button_smoke`.
- 상점 draw-op 계측 최종 검증: 신규 씰과 `tower_shop_owned_slot_capacity_smoke` 추가 실행.
  `Smoke summary: PASS=2 FAIL=0 TOTAL=2`. 상점의 기존 draw-op 상한도 통과했다.
- 경고/로드: 접촉 `.gd` 2개 focused scan, graceful headless load 통과.
- `git diff --check` 통과. CI/pre-push 등록 목록 414/414 동일, 신규 씰 각 1회.
  `agent harness verification: ok`.

전체 nightly 및 게임 전체를 인증한 결과는 아니다.

## Vulkan 캡처와 UI-009

Godot 4.6.2, Windows, Vulkan / Forward Mobile, RTX 5070.
새 래퍼의 terminal:

```text
ui007_node_modal_unified_button_visual_qa: captures=42 renderer=vulkan
ui007_node_modal_unified_button_smoke: ok
UI-007 node modal Vulkan visual QA passed. captures=42
```

캡처 루트:
`D:/codex_tmp/bosspong_ui007_rev1_20260906/godot/.godot/codex_captures/ui007_rev1/`.
정확한 42개 파일명·바이트·SHA-256은
[`capture_manifest.json`](qa_evidence/ui007_rev1/capture_manifest.json)에 보존한다.
전체 PNG는 37,554,608바이트이며 생성 캐시는 커밋하지 않는다.

| 파일 패턴 | 수량 |
|---|---:|
| `{shop,fallen_monk,spring_menu,spring_back,spring_confirm,scripted_event,ending}_{idle,hover}_{760x750,2020x1246}.png` | 28 |
| `pages_{idle,hover}_{760x750,2020x1246}.png` | 4 |
| `{shop,fallen_monk,spring_menu,spring_back,spring_confirm,scripted_event,ending,spring_menu_fallback}_locale_es_760x750.png` | 8 |
| `scripted_event_disabled_lod_760x750.png`, `page_secondary_40px.png` | 2 |

`receipts.json`은 같은 폴더의 원시 receipt 모음이다.
`button_pairs_760x750.png`, `button_pairs_2020x1246.png`는 위 원본을 잘라 만든
검수용 비교표이며 42장 수에 포함하지 않는다. 두 해상도의 7쌍, 실제 3캡슐 화면,
페이지 화살표, 스페인어 선택지 및 라벨/비용 배치를 직접 확인했다.
측정한 최소 라벨 글꼴은 10px이며 7로케일 모두 문자열 전체가 안전 영역 안에 든다.

스크립트 이벤트 질문은 패널을 16×content_scale만큼 inset한 inner rect를 사용하고,
첫 기준선에 실제 font ascent를 더한다. context 문장이 있으면 실제 multiline 높이로
다음 기준선을 계산한다. 한글 첫 줄의 상단 테두리 겹침이 사라졌으며 스페인어
두 줄 질문도 패널 안에서 확인했다. 초상·제안 카드 미술은 그대로다.

페이지 화살표 **채택**: 40px 후보에서 화살표가 식별된다. 생산 화면의 시각 폭은
40×content_scale, 원래 68×40 hit rect는 유지한다. 글자 버튼의 34px 좌우 인셋을
기호 버튼에는 적용하지 않고 기존 중심을 쓴다. 두 해상도에서 idle/hover와 disabled
대비, press/release 전환을 확인했다.

## 기존 QA 래퍼의 선재 종료 오류 — 보류

아래 두 래퍼는 후보와 기준 렌더러 모두 캡처의 `: ok`까지 출력한 뒤 동일하게 실패한다.
동일 격리 트리에서 **렌더러를 `da851cabf` 원문과 완전히 같게 임시 역패치**하고
재실행했다. 이후 후보를 focused patch로 복원했다. reset/checkout/stash는 사용하지 않았다.

| 래퍼 | 후보 exit | 기준 exit | 동일 원인 |
|---|---:|---:|---|
| `run_tower_node_modal_feedback_visual_qa.ps1` | 1 | 1 | CanvasItem RID 1개 / ObjectDB 누수 / `1 resources still in use at exit` |
| `run_tower_guardian_spring_presentation_visual_qa.ps1` | 1 | 1 | 같은 종료 누수 |

이번 버튼 변경의 회귀가 아니므로 해당 QA 수명 문제는 수정하지 않았다. 신설 QA 래퍼는
그림·상태 검사를 수행하고 종료까지 exit 0이다.

## 실행 증거와 작업 범위

원시 로그: `D:/codex_tmp/ui007_regression.log`, `ui007_reverse_final2.log`,
`ui007_restored_final.log`, `ui007_vulkan_final2.log`, `ui007_warning_final2.log`, `ui007_load_final.log`,
`ui007_final_scoped.log`, `ui007_harness.log`,
`ui007_legacy_{node_feedback,spring_presentation}.log`,
`ui007_baseline_{node_feedback,spring_presentation}.log`.

완전 체크아웃 후 LFS 2160개(8.9GB)를 실물화했다. 원본 MD5와 `.import` 설정이 일치하는
형제 트리 캐시를 복사했고, 마지막 2개 원본의 호환 캐시도 F 게이트에서 확보했다.
본 트리와 타 세션의 `.godot`는 수정하지 않았다. H의 G 게이트 성능 프로브가
감지되면 Godot 실행을 대기했고, 자체 Godot 검증도 하나씩 순차 실행했다.

접촉 경로: 생산 `tower_ascent_flow_renderer.gd`, 신규 smoke/QA 래퍼,
`.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1`,
아키텍처/소유권 원장, 이 결과 문서와 캡처 manifest.
