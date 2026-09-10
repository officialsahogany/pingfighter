# S3 후보 검수 판정 — 수용. 착지는 선재 로딩 예산 게이트 해소 뒤 (관제탑)

작성: 관제탑 2026-09-10. 대상 브랜치 `codex/autosave-s3-trigger-fanout-20260910`, tip **`d52366d91`**. 기준 `7ca50a724`.

선행: [S3 지시문](tower_run_autosave_s3_trigger_fanout_codex_directive.md), [S2 판정](tower_run_autosave_s2_review_verdict.md), [후보 보고서](tower_run_autosave_s3_trigger_fanout_report.md).

## 판정 요약

**수용. 반송 없음.** 지시문의 두 핵심 요구를 모두 지켰다.

**착지는 보류한다.** 후보와 무관한 **선재 로딩 예산 게이트**가 RED 다. 후보가 그것을 우회하지 않고 멈춘 판단이 옳다.

---

## 1. 계약 준수 — 관제탑이 코드로 확인

| 요구 | 확인 |
|---|---|
| **헬퍼 일반화** | `after_action(flow, changed, result, source)` 신설. `after_scripted_event` 는 유지되나 범용 가드가 한 곳에 모였다. 20곳 복제 없음 |
| **`current_scene != source` 가드 보존** | `tower_ascent_run_save_trigger.gd:73-74` 에 그대로 있다. 헤드리스 픽스처가 실사용 슬롯에 쓰는 것을 막는 방어가 살아 있다 |
| R1 전수 판정 | 24행 각각 **배선 / 범위 밖(사유)** 판정. 판정 없이 넘어간 행 0 |
| 최외곽 1회 | 각 행에 "무엇이 끝난 뒤"인지 명시. 예: 새 런 지도는 overlay·intro·floor reveal·BGM·redraw 준비 완료 뒤, 상점 판매는 슬롯·골드·빌드·사운드 완료 뒤 |
| 복원에서 발행 금지 | `restore_snapshot` 을 `without_requests(...)` 로 감쌌다. **지시문이 요구하지 않았는데 후보가 찾아냈다.** 복원의 내부 생산 전이가 저장을 유발하면 안 된다 |
| 씰 비공허 | OFF 1,665 / ON 1,678 단언, 지점 제거 역레그 **65건** + 정책·효과 반증 14건 전부 예상 RED |
| 게이트 우회 금지 | 로딩 상한을 올리거나 allowlist 로 우회하지 **않았다.** 정확한 판단이다 |

### 1.1 범위 밖 접촉 3건 — 전부 팬아웃의 정당한 귀결

착지 전 관제탑이 개별 확인했다.

| 파일 | 변경 | 판정 |
|---|---|---|
| `tower_ascent_flow_snapshot_progress.gd` | `restore_snapshot` 을 `without_requests` 로 감쌈 | **필요.** 복원 중 생산 전이가 트리거를 깨우면 재개가 저장을 유발한다 |
| `tower_ascent_run_save_binary_guard.gd` | `TYPE_COLOR` 허용(+16바이트 skip) | **필요.** 팬아웃으로 상점 재고가 저장 대상이 됐고 그것이 `Color` 를 담는다. 가드가 거절했을 것이다 |
| `tower_ascent_run_save_codec.gd` | `_is_true_route_bridge` 예외 | **필요하며 완화가 아니다.** 아래 참조 |

`_is_true_route_bridge` 는 검증기를 느슨하게 푼 것이 아니다. 조건이 전부 걸려 있다. `active == 1`, `phase == 3`, `route_unlocked`, `current == source`, 목표가 정확히 1개이고 실재, **source_floor == 9 이고 target_floor == 10**. 생산 `_enter_true_route_transition` 이 9층 source 를 유지한 채 phase 1 과 10층 목표를 설치하는 **그 한 상태만** 통과시킨다.

이것은 팬아웃이 **S1 검증기가 거절하던 정당한 생산 상태를 드러낸 것**이다. 좋은 발견이다.

---

## 2. §8 생산 전제 재검사 — 관제탑 몫을 수행했다

S2 착지 사고(씰이 "카탈로그가 비었음"을 전제해 본 트리를 RED 로 만듦) 재발 방지로 §8 을 신설했다. 후보가 전제 **16항목**을 제출했고 관제탑이 현재 HEAD 에서 검사했다.

**대부분이 드리프트에 강한 형태로 쓰였다.** S2 교훈이 반영됐다.

- "시험용 이벤트 ID 가 생산 catalog 에 없다는 것만 고정한다. **catalog 총개수는 고정하지 않는다**" — S2 사고를 정확히 피한 형태다.
- "상품·훈련·초식 **목록 길이를 고정하지 않는다**", "연전 횟수는 **생산 sequence 크기에서 가져온다**" — 값을 박지 않고 유도한다.

**고정값을 쓰는 전제 2건을 관제탑이 실물 확인했다.**

| 전제 | 확인 |
|---|---|
| 태극 노인 fixture 가 `item_luck` Lv2·`dash_acceleration` Lv3 을 준비하며 생산 prerequisite 를 전제 | 둘 다 생산에 실재. `runtime_perk_catalog.gd`·`runtime_perk_progression.gd` 의 `item_luck`, ball 경로의 `dash_acceleration_*` |
| `Color` wire 단언이 Godot 4.6 계열 형식에 의존 | 엔진 고정 전제로 수용. 엔진 승급 시 재검사 대상으로 등록 |

나머지는 fixture 국소값이거나 "고정하지 않는다"는 진술이다. **착지를 막는 전제는 없다.**

---

## 3. ★착지 차단 — 선재 로딩 예산 게이트

`loading_i_budget_tripwire_smoke` 가 **기준 HEAD 와 후보에서 동일하게** RED 다.

```
LOADING_I_BUDGET scripts=349 audio=220 textures=59
ERROR: confirmed audio budget exceeded      (MAX_CONFIRM_AUDIO := 214)
```

### 3.1 관제탑이 원인을 특정했다

상한 214 는 `dcde9b488` 에서 측정된 값이다. 그 커밋 이후 부트 확정 오디오가 **정확히 6개** 늘었다.

```
A  godot/assets/sounds/tower_spring_chosik_learn.wav
A  godot/assets/sounds/tower_spring_palm_touch.wav
A  godot/assets/sounds/ui_button_click.wav
A  godot/assets/sounds/ui_button_hover.wav
A  godot/assets/sounds/ui_card_select.wav
A  godot/assets/sounds/ui_overtime_notice.wav
```

**사운드작업1 효과음 6종**이다(연장전판·샘터손바닥·초식학습예·카드선택·버튼호버/클릭). 214 + 6 = 220. 정확히 일치한다.

### 3.2 판정

- **S3 의 결함이 아니다.** 후보는 오디오를 하나도 추가하지 않았고 기준 HEAD 에서 동일하게 실패한다.
- **트립와이어가 제 일을 했다.** 부트 로딩 비용의 계획 없는 증가를 잡는 장치이고, 여섯 개가 계획된 증가라면 **소유자가 재측정해 상한을 근거와 함께 올리거나, 부트 확정 집합에서 빼야** 한다.
- **관제탑이 상한을 올리지 않는다.** 그것은 후보가 옳게 거부한 우회를 관제탑이 대신 하는 것이다. 로딩 예산은 성능 도메인 소관이고 오디오는 사운드작업1 소관이다.
- **소유자에게 통보한다.** 해소되면 S3 를 착지한다.

---

## 4. 착지 절차 (해소 후)

검수 시점 드리프트 **0커밋**(후보 기준 == 현재 HEAD). 착지 시점에 재측정하라.

| 경로 | 본 트리 더티 | 방법 |
|---|---|---|
| 신규 씰·픽스처(+uid), `qa_evidence` JSON | 없음 | 신규 추가 |
| 트리거 배선 `.gd` 다수 | clean | 그대로 |
| **`tower_ascent_event_combat_lifecycle.gd`** | **★더티**(`BattleFxRegistry.suspend_from_canvas` 3줄) | **임시 인덱스**. 착지 후 그 3줄을 작업본에 재병합 |
| **`docs/godot_module_ownership_ledger.md`** | **★더티** | 동일 |
| **`docs/godot_port_architecture.md`** | **★더티** | 동일 |
| CI/pre-push 2종 | clean(현재) | 착지 직전 재확인 |

`.tmp/s3_validation/**` 는 후보 커밋에 들어 있지 않다. 확인했다. 착지 대상 아니다.

**검수는 5축으로 한다.** 경로 집합 · 제외 대상 부재 · 형제 항목 계수 · **blob SHA 대조** · **§8 전제 재검사**(§2 에서 수행 완료, 착지 시점 HEAD 에서 1회 더).

---

## 5. 관제탑 자체 정정

지시문에 R1 을 **26행**이라고 썼으나 실제 데이터 행은 **24개**다. 표 서식 줄을 함께 센 관제탑 착오이며 후보가 보고서에서 지적했다. 커버리지 판정은 24행 기준으로 완결됐다.

---

## 6. 남은 상태

- inventory 누락 7건, 성능 수용 보류, 본 트리 Ponk 선재 RED 유지. 모두 S3 범위 밖이다.
- S3 착지 후에도 **플레이어 체감 변화는 없다.** 저장은 쌓이지만 불러오기가 없다. 재개 진입은 S4 다.
- 사용자 결정 3건(전투 중 종료 정책·새 여정 UI·전시 모드)은 **S4 에서 필요**하다.
