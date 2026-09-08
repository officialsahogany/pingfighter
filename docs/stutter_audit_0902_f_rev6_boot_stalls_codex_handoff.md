# 지시문 끊김조사 0902 배치 F 수정6 — 남은 정지는 전부 부트 구간이다 (전투는 8레그 0창)

발행 2026-09-09 (관제탑 Claude). 대상 Codex(F 수정5 세션 이어서, XHIGH). 선행 = `docs/stutter_audit_0902_f_rev5_followup_20260907.md`.
관제탑 착지: F 수정5 재기반본 `0abc98618`(33경로). 성능 수용은 미달 상태 그대로다.

## 0. 상태 (정확히)

재기반 소스 4e9630ace 정본 8레그(단독·companion 0·120초): **전투 관측 ≥250ms 창 0**. F5-1 S4 라운드 재시작 교차 1.549/1.594ms.
실패는 부트 구간뿐이다.

| 레그 | playable 초 | ≥250ms 창 |
|---|---:|---:|
| S1 L1 / L2 | 28.2 / 26.6 | 1 / 0 |
| S2 L1 / L2 | 27.5 / 27.4 | 0 / 0 |
| S3 L1 / L2 | 26.2 / 26.4 | 0 / 0 |
| S4 L1 / L2 | 26.5 / **49.2** | 0 / **3** |

S4 L2 의 세 창(서로 다른 창):

| 라벨 | 최대 ms |
|---|---:|
| `draw.shell.lookup_frame_controller` (상위 `draw.shell.total` 747.3) | 531.6 |
| `process.frame.intro` (상위 `process.shell.total` 612.3) | 598.3 |
| `02_texture_resources.sub_00_battle_resources_script_wait` | 318.4 |

S1 L1 의 한 창도 같은 `battle_resources_script_wait` 263.5ms 다. 첫 draw 는 `battle_scene_shell._get_battle_frame_controller()` 의
registry `get_instance → get_cached_script/load → new` 로 이어진다.

## 1. 요구

### F6-1 — 세 오너 수리 (차단급)

1. `battle_resources` 스크립트 대기 318/263ms: 확정 직후 요청 대상에 포함되는지, 대기가 컴파일 락인지 디스크인지 라벨로 가르고 선행 요청으로 이관.
2. 첫 draw 의 frame controller 콜드 생성 532ms: 부트 준비에서 생성하고 draw 는 준비된 인스턴스만 소비(GRT-003·GRT-042 계약). `_get_battle_frame_controller` 는 non-instantiating peek 로.
3. `process.frame.intro` 598ms: 하위 라벨로 분해해 주인을 지목하고 24ms 협력식으로 분할하거나 선행.

각 수리는 역픽스처 RED + 교차 ≥2쌍. 프리웜을 첫 사용으로 미루기 금지.

### F6-2 — S4 L2 부트 49.2초 이상치 (차단급)

다른 레그가 26~28초인데 한 레그만 49.2초다. 재현 조건을 찾아라(캐시 상태·컴파일 락·디스크·외부 경합). 재현되면 원인 수리, 안 되면 관측 횟수와 조건을 표로 남기고
"정본 레그의 부트 시간 분산" 항목으로 기록. 이 분산이 남으면 수용 판정이 계속 흔들린다.

### F6-3 — 포팅 요청 (HIGH)

착지에서 본 트리 타세션 WIP 와 구조 충돌로 워크트리를 WIP 로 유지한 4파일이 있다. 각 WIP 소유자에게 포팅을 요청할 수 있도록 **정확한 헝크와 이유**를 표로 정리하라.
대상: `stage1_pillar_background.gd`(ambient init 이관), `stage1_pillar_background_prewarm_smoke.gd`, `battle_resources.gd`(부트 텍스처 배치·트레이스), `character_info_overlay_prewarm_text_utils.gd`(트레이스 const).

### F6-4 — 판정

정본 8레그 재측정: 전투 ≥250ms 0 유지 + **부트 포함 전체 로그 ≥250ms 창 8레그 모두 0**, playable 초의 레그 간 편차 보고. 그 뒤 관제탑이 사용자 F5 체감을 요청한다.

## 2. 하지 말 것

수정5 §2 유지. 레인 토큰 프로토콜, 나이틀리 구간 측정 금지, 세트 사이 10분 해제. 본 트리 편집 금지, 격리 브랜치 커밋, 착지는 관제탑.

## 3. 회신

세 오너 전·후 표(역픽스처 포함), 49.2초 이상치 조사표, 포팅 헝크표, 정본 8레그 최종표. 확정/유예/차단/미검증.
