# 지시문 상단 띠 프레임 비용 봉인 — 원인 = D1 rev5 옵트인 전환으로 상단 미니판이 매 프레임 즉시 드로우로 떨어짐 (Codex, D1 소유 세션)

F1 NODE_MODAL 가시성은 [별도 지시문](top_bar_node_modal_visibility_directive_2026_09_13.md)에서 처리하며, 이 문서의 F2~F5 비용 봉인 범위는 그대로 유지한다.

발행: 관제탑(Claude, 상단 띠 담당) 2026-09-12. 대상 = D1 리테인드 필러 HUD 소유 세션(rev6 `fa25b2282` 진행 중). 기준 HEAD 최신.
사용자 신고: 실판 `stage1.pillar.top_mini_scoreboard` 9/11 새벽 314µs → 9/12 1,068µs(간섭 보정 후 +640µs), 하위 라벨·예산 씰 없음(GRT-043).
격리 워크트리·자기 브랜치 커밋 후 보고. 본 트리 편집·통합·푸시 금지. 상단 띠 접촉 파일은 이 세션이 아니라 **D1 세션이** 고친다(같은 파일에 두 세션 금지).

## 관제탑 실측 (2026-09-12, HEAD 17989c564, 1080p 정지 7/7, 60프레임 평균, 프로브 = 아래 첨부)

| 조건 | scene_drawer.draw | redraws/60 | 비고 |
|---|---:|---:|---|
| `PILLAR_HUD_RETAINED_ENABLE` 미설정 (= **제품 기본**) | **6,038µs** | – | `scoreboard_renderer._draw_top_mini_body:101` `if not RetainedHud.is_enabled(): top_mini_renderer.draw(...)` **즉시 드로우 매 프레임**. 픽스처는 붓숫자 텍스처 미프리웜이라 7세그 폴백 폴리곤까지 그려 과대(실판 ≈1,068µs 가 실제값) |
| `=1` (= **씰 조건**) | **175µs** | 60 | 리테인드 경로. 그런데 정지 상태에서도 매 프레임 redraw(키 변동 원인 미상, parts 모드 `state_key.size()==36`) |
| 하위 독립 측정 | `build_top_bar_hud_rects` 52~78µs · `update_presentation` 13~21 · stakes+state_key 16~30 · `get_snapshot` 6~11 · `chrome.build_layout` 3~5 | | 매 프레임 준비 비용 합 ≈ 120µs |

**원인.** 배치 3(9/11)의 상단 미니판은 자기 리테인드 자식 호스트를 **항상** 썼다(정지 재발행 0, 씰 `redraw_request_count=1/121`).
D1 rev3(`e34d1de3f`)이 그 호스트를 D1 리테인드 체계 밑으로 넣고, D1 rev5(`dae7703ee`)가 체계 전체를 **옵트인(기본 OFF)** 으로 돌리면서
상단 미니판까지 함께 즉시 드로우로 떨어졌다. 씰은 전부 `OS.set_environment("PILLAR_HUD_RETAINED_ENABLE","1")` 로 켜고 돌아 GREEN —
**제품 조건(미설정)에서는 한 번도 재지 않은 공허 GREEN** 이다(선언≠실행 축).

**따라서 (2) "크롬을 한 장으로 베이크" 는 처방이 아니다.** 리테인드가 살면 정지 상태 draw 명령은 0회라 베이크할 대상이 없고, 남는 건 준비 비용 ≈120µs 다.
베이크는 재발행 빈도(금화 픽업·호버·툴팁 키 변동)가 실판에서 높다고 실측되면 그때 별건.

## 작업

### F1. 상단 미니판 리테인드를 D1 옵트인에서 **분리**한다 (회귀 복구)
- `scoreboard_renderer._draw_top_mini_body` 의 `if not RetainedHud.is_enabled(): 즉시 draw; return` 을 제거하고, D1 OFF 에서도 배치 3 의 자기 호스트
  (`_get_or_create_top_mini_retained_host`)로 간다. D1 ON 이면 지금처럼 `pillar_host` 계수·parts 모드에 합류.
  `host.metrics/key_fields/accounting_host` 는 `pillar_host == null` 가드 그대로. 즉시 경로는 트리 밖 캔버스·`force_immediate/frame_immediate` 에만.
- 또는 D1 이 rev6 목표를 채워 기본 ON 이 되면 자연 해소 — 그러나 **그때까지 상단 미니판이 매 프레임 1ms 를 내는 건 허용 불가.** F1 을 먼저.

### F2. 하위 라벨 (사용자 요구 1)
`stage1.pillar.top_mini.*` 로 가른다: `prepare`(=`prepare_top_bar_currency`: hud_rects·gold/muhon·skill snapshot), `presentation`(update_presentation·stakes·state_key·can_reuse),
`hint`(지도 M·TAB 포인터 해석), `tooltip`(호버 판정·툴팁 즉시 드로우), `redraw`(호스트 재발행 = chrome·rail·currency·row·digits 를 각각 하위로: `redraw.chrome`·`redraw.currency`·`redraw.row`·`redraw.digits`).
합계가 `stage1.pillar.top_mini_scoreboard` 와 같아야 한다(sum= 라벨, D2 분석기 계약). perf_logger 는 context 로 이미 들어온다.

### F3. 준비 비용 캐시
`build_top_bar_hud_rects`(52~78µs) 는 입력이 `game_offset/size·캐릭터·스테이지·보스 구슬 rect·스킬 카드 레이아웃` 뿐이라 프레임마다 같다.
레이아웃 에포크 키(offset, size, character_type, stage, view_size)로 캐시하고 금화·무혼 값만 매 프레임 읽어라. `skill_config.get_snapshot()` 을 매 프레임 부르지 마라(필요 필드만 peek).
목표 = 준비 합 ≤ 60µs.

2026-09-13 D1 rev2.1 사용자 지시에 따른 **제품 48fps 씰 교정**: 준비 합의 고정
판정 캡은 **78.24µs**(제품 조건 최대 관측 65.2µs × 1.2), 95% 경고선은
**74.328µs**다. 합계 350µs·픽셀 차이 0 기준은 유지한다. 60µs는 최적화 목표로
남으며, 캡 교정을 런타임 비용 감소로 해석하지 않는다.
근거·3해상도 계수·역방향은 [씰 보고서 rev2.1](top_bar_frame_cost_seal_report_20260912.md#d1-rev21--제품-48fps-준비-캡-교정)에 기록한다.

### F4. `=1` 조건에서 정지 60프레임 redraws=60 인 원인
관제탑 프로브(첨부)에서 리테인드 ON 인데도 정지 상태에 매 프레임 재발행됐다. parts 모드 키(36필드)에 프레임마다 바뀌는 입력이 있거나 포인터 해석이 흔들린다.
`ROW_RETAINED static_frames=121 redraw_request_count=1` 씰이 통과하는데 프로브에서 60 이 나온 차이를 밝혀라(픽스처 차이면 어느 입력인지 명시).

### F5. 예산 씰 (사용자 요구 3)
- **환경변수 미설정 상태로**(제품 조건) 정지 60프레임 평균 `stage1.pillar.top_mini_scoreboard` ≤ **350µs**, 95% 경고선 332µs 초과 시 WARN 출력, 그리고 `=1` 조건도 같은 예산.
  정지 프레임 = 픽스처 값 고정·포인터 밖·툴팁 없음. 60프레임 중 처음 3프레임 워밍 제외.
- 픽셀 동일: F1 뒤 리테인드 경로 vs 즉시 경로 캡처 0px 차(3해상도).
- 역방향: F1 을 되돌려(즉시 경로 강제) 평균이 예산을 넘어 RED. 하위 라벨 합계 ≠ 총합이면 RED.
- CI/pre-push 락스텝.

## 첨부 — 관제탑 프로브 (재현용, 트리에 넣지 말 것)
`C:/Users/woduq/AppData/Local/Temp/claude/d--main-bosspong/24276bdd-69cb-4fb4-b633-63d0e50a6237/scratchpad/probe_top_bar_cost.gd`
(`tests/support/ember_scoreboard_currency_fixture` + `stage1_pillar_ui_renderer` + 리테인드 호스트를 트리에 붙이고 `prepare_top_bar_currency`→`drawer.draw` 60프레임 계측.
주의: 픽스처에서 `TopBarChrome.texture()` 가 null 이라 `prepare` 가 조기 반환한다 — 씰 픽스처는 c07 텍스처를 프리웜해서 준비 경로를 실제로 태워라.)

## 보고
하위 라벨 표(제품 조건·=1 조건 각 60프레임 평균), F1 전/후 총합, 픽셀 동일 캡처, 역방향 RED 라인, 브랜치 tip SHA.
