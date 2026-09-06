# FB23-D 승인 전 작업 지도

기준: `b13911a97fb20f962f0ef096c914c9474fbeb0ef`.
브랜치: `codex/fb23-d-bitmap-chrome-20260906`.
이 문서는 승인 이후 작업 위치를 정리한 것이며 런타임 구현 완료 증거가 아니다.

진행 갱신: 관제탑 `6f3bdc6ac` 승인에 따라 D2/D3 승격·배선·정/역 검증을 수행했다.
최종 증거는 [승격 보고](../../qa_evidence/feedback23_d/README.md)에 있다.
D1 [Vulkan 6장](../feedback23_d_gauge/README.md)은 완료했으며 v1/v2 판정 대기다.

준비 증거: 전체 체크아웃 완료. SHA-256 검증으로 LFS 원본 2,039개를 복원했으며
누락 원본 0개다. 형제 트리의 `.import` 바이트와 source MD5가 일치하는 임포트 파일
2,653개를 복사했고 불일치/누락 항목은 0개다. 생성 캐시는 커밋 대상에서 제외한다.

## D1

현행 캡처 도구는 `godot/tools/feedback23_d1_current_chrome_capture.gd`이다.
고정된 활성 context를 `ActiveItemEffectRenderer.draw_field_effects`에 전달하며
흡인진 필드, 금강결계 필드, 두 실제 아이콘, v1 크롬을 함께 그린다.
배경은 판독용 단색이다. 전체 전투 실행이나 전체 게임 QA로 해석하지 않는다.
760×750과 2020×1246 각각 v1/크롬 제거/정적 LOD를 실행하며 총 6장을 요구한다.
제거 비교는 채움·아이콘 영역을 제외한 크롬 픽셀 차이와 행 0/2 유지 여부를 기록한다.

승인 뒤 공용 드로어로 옮길 소유자는 아래와 같다. 경로는 `godot/scripts/` 기준이다.

| 소유자 | 현재 진입점 / 주의 사항 |
|---|---|
| `items/active_item_timer_gauge_renderer.gd` | magnet, holy barrier, vitamin, strange vial, doping, long boost, dash boost 7개 그리기 본문. v1 채널 150×12, margin 16/28, spacing 18, row span 2 |
| `characters/smasher_recovery_renderer.gd` | `_draw_speed_boost_timer`; 타이머 투영 테스트 유지 |
| `characters/smasher_warp_gate_presentation.gd` | `_draw_timer_bar`; 유일한 170×14 예외를 공용 기하로 조정 |
| `characters/smasher_cleanse_renderer.gd` | `_draw_immunity_timer` |
| `characters/smasher_wheel_state.gd` | `_draw_timer_bar`; 현재 천선무 텍스트와 폰트 prewarm 별도 |
| `characters/dalji_vision_chosik_renderer.gd` | `_draw_timer_bar`; `dalji_vision_chain_top` 스택 키 |
| `characters/runtime_perk_hyeonmun_charyeok_renderer.gd` | `draw`; `hyeonmun_charyeok` 키 |
| `characters/viper_skill_timer_gauge_renderer.gd` | ignition aura, dual glitch 두 경로; `_draw_timer_frame` / `_draw_timer_fill` 공용 본문 |
| `items/horn_strawberry_timer_gauge_renderer.gd` | 실제 파일 위치는 `hud/`가 아니라 `items/` |
| `items/mythic_item_armor_field_renderer.gd` | `_draw_adversity_armor_timer_gauge` |
| `items/mythic_item_field_effect_renderer.gd` | armor/horn 기하 전달 소유자. 단순 파일 개수와 실제 draw route 수를 구별하여 receipt 목록 확정 |

공용 행 배정기는 `hud/horizontal_timer_gauge_stack.gd`이며 이전/현재 키의 span 최댓값으로
다음 행 인덱스를 계산한다. 그리기 주체 변경이 활성 순서나 키 수명을 바꾸면 안 된다.
현행 프리웜은 `items/active_item_effect_renderer.gd`의 단계 7에서 v1 크롬을 터치한다.
공용 드로어 적용 뒤에는 새 텍스처의 캐시/프리웜 소유자를 하나로 정하고 draw 중 로드 0을 검증한다.

17개 receipt는 액티브 7개 + 초식/퍽 10개로 센다. 초식/퍽은 recovery, warp, cleanse,
wheel, dalji, hyeonmun 6개에 viper의 ignition aura/dual glitch 2개,
horn strawberry/adversity armor 2개다. `mythic_item_field_effect_renderer`는 뒤의 두 경로에
기하와 키를 넘기는 상위 소유자이므로 별도의 18번째 실제 게이지로 중복 계산하지 않는다.

v1/v2 판정과 실제 후보 승인 이후 공용 route receipt, 비율 0/0.5/1,
정적 LOD, 한 호출처 복원 RED, 3행 draw 호출 표와 7로케일 캡처가 남는다.

## D2

- 렌더: `hud/runtime_perk_overlay_renderer.gd::_draw_unlock_swap_dialog`.
- 기하 및 히트 정본: `characters/runtime_perk_unlock_swap_layout.gd`.
- 패널 원본의 inner content rect 측정 후 카드 3/5/6개 배치를 이 소유자에서 파생한다.
- 선택 이미지는 카드 내부 금박 발광과 하단 꽃이며 외곽선 펄스 경로를 제거한다.
- 패널·카드·선택 오버레이·옥테 소켓을 개별 후보로 생성한다. 제목/이름/안내는 라이브 텍스트다.
- `NanumBrushScript-Regular.ttf`는 기준 트리에 존재한다. 이전 조사에서 OFL 파일도 있다고
  적었으나 실제로 없음을 재확인하여 승격 커밋에 공식 배포본 OFL을 추가했다.
  ja/zh 실제 glyph fallback과 7로케일 너비는 배선 후 별도 검증한다.
- flow/input/showcase/gamepad/샘터 씰과 기존 호스트 prewarm 경로를 보존한다.

## D3

- 렌더: `tower_ascent/tower_ascent_flow_renderer.gd::_draw_floor_reveal_title`.
- 문자열 및 알파 정본: `tower_ascent/tower_ascent_floor_title_catalog.gd`.
- title alpha `0.16 / 0.78`과 floor reveal 상태는 배치 E 변경 전까지 유지한다.
- 비트맵은 명판·빈 인장·구름 3종만. 동심 원호, 광선, 애니메이션은 포함하지 않는다.
- 명판은 제목 실측 폭+여백으로 결정하며 9-patch 양 끝 장식을 고정한다.
- 인장에는 `FLOOR_LABELS`의 전체 번역 문자열을 넣는다. 숫자만 넣는 구현은 계약에 못 미친다.
- 비트맵 draw 최대 8. 지도 overlay prewarm 및 draw budget 씰을 함께 갱신한다.
- 2/9층 요구 캡처 외에 7로케일 전체 12층의 실제 제목 폭을 검사한다.
  카탈로그에는 11층처럼 9층보다 긴 번역도 있으므로 9층 하나를 최장값으로 가정하지 않는다.

## 승인 순서

1. D1 현행 Vulkan 캡처 → 관제탑 v1 유지 / v2 재생성 판정.
2. D2/D3(필요 시 D1 v2) 소스·알파·밝은/어두운 배경 프리뷰와 앵커 측정 → 관제탑 승인.
3. 승인된 아트만 런타임 승격, 배선, 정/역 씰, warning/load/diff/Vulkan 및 콜드 진입 검증.
4. 정확한 접촉 경로로 격리 브랜치 커밋. 착지는 관제탑.

2026-09-07 사용자 지시 `imagegen으로 변경`에 따라 내장 imagegen으로 전환했다.
D2 4개 + D3 5개 c01 후보, 알파 정리, 밝은/어두운 배경 및 실제 아이콘/문구 조합을
완료했다. `README.md`, `alpha_qa.json`, `candidate_anchors.json`에서 검토한다.
프롬프트 초안은 `candidate_prompts.json`, 보존된 실제 요청과 생성 원본 매핑은
`imagegen_provenance.json`에 있다. 제공자 변경 승인은 아트 승격 승인과 별개다.

후보 커밋 `704bc7458` 당시에는 D1이 레인 해제 대기였고 캡처 도구를 제외했다.
후속 승격 작업에서는 레인 해제 후 D1 캡처 도구까지 실행 검증했다.
D1의 17경로 공용화는 관제탑 v1/v2 판정이 남아 있으므로 FB23-D 전체 완료는 아니다.
