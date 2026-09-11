# D1 rev3 — 현재 HEAD 기반 재적용과 gauge-cover 증빙

- 브랜치: `codex/d1-pillar-retained-rev3-20260912`
- 격리 트리: `E:/codex_tmp/bosspong_d1_pillar_20260912`
- 시작 HEAD: `d452f6fb9ce4f9af027a2c6953629e7bd44b4338`
- 최종 기반 HEAD: `806250fbc15b9c2db40ad7876a5530b09da33ca2`
- 증거: `E:/codex_tmp/d1_rev3_evidence_20260912`

진행 중 본 트리에 등정 대시보드 커밋 806250fbc가 추가됐다. D1과 겹치는 경로가
없음을 확인하고 격리 브랜치만 fast-forward했다. 본 트리는 읽기만 했다.
이전 후보 d5af8dbf9와 기존 브랜치는 보존했다. 착지·push는 수행하지 않았다.

## 적용 범위와 확인된 소스

d452f6fb9의 rev2 착지 되돌림 39경로를 역으로 적용했다. 따라서 현재 HEAD에
이미 있는 수정은 보존하며, 과거 후보의 전체 파일로 덮어쓰지 않았다.
계수 3종, 동일 revision의 명령 생성 생략, 보스 HUD·액티브·미니판 확장은 유지한다.

관제탑의 RED 보고와 별개로, 이번에 읽은 d5af8dbf9 / a157b12f2 / d452f6fb9의
Stage4 `_draw_skillcard_gauge`에는 직접 텍스처 호출이 없었고 이미
`BossSkillCardHudSpec.draw_skillcard_gauge_fill`을 호출했다.
rev2를 재적용한 직후에도 gauge-cover 스모크가 PASS 1/1, 프로세스 exit 0이었다
(`rev2_replay_gauge.txt`). 따라서 관제탑 실패 당시 소스와의 차이는 미확인이다.
실패 당시 로그를 요청했지만, 이를 추정해 새로운 원인으로 단정하지 않는다.

최종 경로는 `_draw_card_parts(part=0) -> _draw_skillcard_gauge ->
BossSkillCardHudSpec.draw_skillcard_gauge_fill`이다. 이 경로에 씰 주석을 명시했다.
rev3에서 별도의 게이지 수학이나 직접 텍스처 draw를 추가하지 않았다.
CI/pre-push의 기존 gauge-cover 씰과 소비자 목록도 변경하지 않았다.

## Stage4 반증과 픽셀 씰

기존 Vulkan QA에 Stage4 실제 게이지와 공용 helper의 대응 픽셀 대조를 추가했다.
400x100 가로 패턴과 400x1600 패턴 아틀라스의 meditation 셀을 사용한다.
Stage4 선언인 4x4 그리드의 index 5 셀을 명시하며, fill 0 / 0.4 / 1의 6케이스다.

게이지 본문에 직접 stretch 호출을 임시 주입했을 때:
- 기존 gauge-cover 스모크: 정확히 직접 텍스처 호출 오류 1건, engine/wrapper exit 1.
- Vulkan: Stage4 대응 영역 270,000픽셀 차이, 해당 검사 1건 실패, engine/wrapper exit 1.
- `gauge_reverse.txt`, `gauge_reverse_vulkan_wrapper.txt` 및 PNG를 보존했다.

임시 호출 제거 후 원본 함수 파일 SHA-256 복원을 확인했다
(`stage4_before_counterproof.json`). 최종 정상 Vulkan에서는 6케이스 차이 0이다.
반증 주입은 커밋에 포함하지 않는다.

## 액티브 툴팁 WIP를 얹는 위치

본 트리의 +87 WIP는 복사·커밋하지 않았다. `draw_slots`에
`slot_rects`, `item_data_by_slot`, `slot_status_by_slot`, `scale_factor`를
계속 유지하고 다음 세 위치를 소스 주석으로 명시했다.

1. 상태 배열 생성 직후, cooldown frame 계산 전:
   `var hovered_slot_index: int = _get_hovered_slot_index(canvas, registry, layout, actual_item_count)`.
2. 슬롯 루프의 `draw_slot` 직후: 기존 WIP의 조건부 `_draw_hover_outline`.
3. flight 제출 직후, `RetainedHud.end_submit` 전, 아직 **draw_slots 내부**:
   `_draw_hover_tooltip(canvas, hovered_slot_index, slot_rects, item_data_by_slot, slot_status_by_slot, scale_factor)`.

tooltip 호출을 새 `_draw_panels` 함수 안에 넣으면 지역변수 범위를 벗어나므로
위 3번에 둔다. 실제 hover 소유자가 활성화되면 기존 retained policy의
active-item hover 인라인 경로가 부모/자식 그리기 순서를 보존한다.
미사용 지역변수를 경고 억제로 추가하는 대신, 사용자가 허용한 호출 지점 명시를 택했다.

## 검증

| 게이트 | 결과 | 증거 |
|---|---|---|
| 집중 HUD 스모크 10종 | PASS 10 / FAIL 0, wrapper exit 0 | final_smoke.txt |
| 변경 GDScript 35개 경고 | 경고 0, wrapper exit 0 | final_warning.txt |
| d452 기반 헤드리스 로드 | graceful shutdown, wrapper exit 0 | final_load.txt |
| 806250fbc 기반 헤드리스 로드 | graceful shutdown, wrapper exit 0 | base806_load.txt |
| Vulkan Mobile 2020x1246 | engine/wrapper exit 0 | final_vulkan.txt |
| 정적 명령 보존 N=60 | static redraw/build=0, mini build=0 | final_vulkan.txt |
| 기존 4상태·tooltip·modal 픽셀 | 차이 0 | vulkan_final/*.png |
| Stage4 공용 helper 대응 6케이스 | 차이 0 | stage4_gauge_production.png / stage4_gauge_shared_helper.png |
| 직접 stretch 반증 | 의도한 RED, 각 wrapper exit 1 | gauge_reverse*.txt |
| git diff --check | 통과 | 커밋 직전 재확인 |

첫 집중 검사와 픽셀 씰은 d452 기반에서 수행했다. 이후 806250fbc의 다섯 경로는
등정 종료 대시보드에 한정되며 D1 파일·게이지 씰·집중 HUD 경로와 겹치지 않는다.
최종 기반에서는 헤드리스 로드를 추가 확인했다.

표준 wrapper가 만든 일부 검증 프로세스의 Normal 우선순위를 발견해 이 작업이
소유한 PID만 BelowNormal로 낮췄다. 첫 감시기는 프로세스 종료 경쟁으로 끝났고,
해당 영수증을 보존했다. 최종 load 감시는 종료 경쟁을 처리하도록 보완했다.
Vulkan 전용 wrapper는 실제 엔진 PID의 BelowNormal을 캡처 전에 확인·감시했다.
진행 중인 사용자 게임/에디터는 종료하거나 변경하지 않았다.

사용자가 지정한 기존 RED 4건과 미추적 stage3 state-builder 테스트는 수정하지
않았다. 해당 4건을 다시 수리하거나 이번 후보의 새 실패로 분류하지 않는다.
본 트리의 HUD 43종 재검증은 관제탑의 착지 후 게이트로 남는다. 위 10종 통과를
43종 전체 통과나 nightly 완료로 해석하지 않는다. 실판 성능 <=1.0ms도 미검증이다.
