# FB23-D1 rev1 — 지속형 게이지 공용 드로어

기준: 발행 커밋 `8c572e21e`의 부모 `2757034e80cc5c9296e5ce6077e86a85d33093e3`.
격리 브랜치: `codex/fb23-d1-rev1-gauge-unified-drawer-20260907`.
기반 모듈 커밋 `d23da53c5` 뒤 소비자/검증 커밋을 쌓았다. 착지 대상은
`2757034e8..codex/fb23-d1-rev1-gauge-unified-drawer-20260907`의 두 커밋 전체다.
v1 유지 판정에 따라 기존 PNG와 import는 그대로 사용했다. 신규 아트 생성 없음.
본 트리 편집·통합·푸시 없이 자기 브랜치 후보로 제출한다.

## 구현과 소유권

17개 타이머 본문은 `hud/sustained_timer_gauge_drawer.gd`에 그리기를 위임한다.
기존 액티브 렌더러의 상수/레이아웃 API는 호환용 위임만 남았다.
공통 150×12 채널·(16,28) 여백·18px 행 피치·2행 span은 행 배정기가 소유한다.
건곤환문도 같은 기하를 사용하고, 기존 WARP 라벨을 채널 안 왼쪽에 그린다.
행 활성 순서와 프레임 말미 제거/압축 알고리즘은 그대로다. 초식끼리 이웃할 때도
새 크롬 높이만큼 2행을 예약하므로 접촉/겹침을 방지한다.

팔레트는 채움에만 적용하고 크롬은 동일한 v1 bar/collar 2회 제출이다.
아이콘이 있던 경로는 기존 텍스처/기호를 공용 aperture에 넣는다.
아이콘이 없던 warp/wheel/Dalji/armor 경로에는 새 기호를 발명하지 않았다.
7로케일 라벨은 10→7px 범위로 맞추고 그래도 넘치면 말줄임한다.
기존 카탈로그의 한국어/영어 fallback은 유지하며, 미번역 이름을 번역 완료로 주장하지 않는다.
정적 LOD(48 FPS)에서도 크롬·채움·아이콘·라벨을 유지하고 아이콘 글로우만 뺀다.

공용 프리웜은 기존 `active_item_effect_renderer.gd` 부트 단계 7에서 한 번 실행한다.
기존 timer-stack PSO 프리웜의 동일 v1 슬라이스를 재사용한다.
각 활성 경로는 캐시된 아이콘만 전달하고 draw에서 텍스처 getter/load를 호출하지 않는다.
receipt 딕셔너리는 테스트에서 `receipts_enabled`를 켰을 때만 생성한다.

## 호출처 17 → 공용 드로어

| route receipt | 생산 호출 위치 |
|---|---|
| `dalji_vision_chain_top` | [godot/scripts/characters/dalji_vision_chosik_renderer.gd:92](../../../godot/scripts/characters/dalji_vision_chosik_renderer.gd#L92) |
| `hyeonmun_charyeok` | [godot/scripts/characters/runtime_perk_hyeonmun_charyeok_renderer.gd:22](../../../godot/scripts/characters/runtime_perk_hyeonmun_charyeok_renderer.gd#L22) |
| `cleanse_immunity` | [godot/scripts/characters/smasher_cleanse_renderer.gd:235](../../../godot/scripts/characters/smasher_cleanse_renderer.gd#L235) |
| `recovery_boost` | [godot/scripts/characters/smasher_recovery_renderer.gd:517](../../../godot/scripts/characters/smasher_recovery_renderer.gd#L517) |
| `warp_gate` | [godot/scripts/characters/smasher_warp_gate_presentation.gd:668](../../../godot/scripts/characters/smasher_warp_gate_presentation.gd#L668) |
| `smasher_wheel` | [godot/scripts/characters/smasher_wheel_state.gd:1050](../../../godot/scripts/characters/smasher_wheel_state.gd#L1050) |
| `ignition_aura` | [godot/scripts/characters/viper_skill_timer_gauge_renderer.gd:49](../../../godot/scripts/characters/viper_skill_timer_gauge_renderer.gd#L49) |
| `dual_glitch` | [godot/scripts/characters/viper_skill_timer_gauge_renderer.gd:96](../../../godot/scripts/characters/viper_skill_timer_gauge_renderer.gd#L96) |
| `magnet_field` | [godot/scripts/items/active_item_timer_gauge_renderer.gd:64](../../../godot/scripts/items/active_item_timer_gauge_renderer.gd#L64) |
| `doping_potion` | [godot/scripts/items/active_item_timer_gauge_renderer.gd:74](../../../godot/scripts/items/active_item_timer_gauge_renderer.gd#L74) |
| `holy_barrier` | [godot/scripts/items/active_item_timer_gauge_renderer.gd:84](../../../godot/scripts/items/active_item_timer_gauge_renderer.gd#L84) |
| `dash_boost` | [godot/scripts/items/active_item_timer_gauge_renderer.gd:94](../../../godot/scripts/items/active_item_timer_gauge_renderer.gd#L94) |
| `vitamin_pill` | [godot/scripts/items/active_item_timer_gauge_renderer.gd:104](../../../godot/scripts/items/active_item_timer_gauge_renderer.gd#L104) |
| `strange_vial` | [godot/scripts/items/active_item_timer_gauge_renderer.gd:114](../../../godot/scripts/items/active_item_timer_gauge_renderer.gd#L114) |
| `long_boost` | [godot/scripts/items/active_item_timer_gauge_renderer.gd:124](../../../godot/scripts/items/active_item_timer_gauge_renderer.gd#L124) |
| `horn_strawberry_mask` | [godot/scripts/items/horn_strawberry_timer_gauge_renderer.gd:30](../../../godot/scripts/items/horn_strawberry_timer_gauge_renderer.gd#L30) |
| `adversity_armor` | [godot/scripts/items/mythic_item_armor_field_renderer.gd:87](../../../godot/scripts/items/mythic_item_armor_field_renderer.gd#L87) |

## 비용 — 동일한 3개 활성 게이지

CPU에서 CanvasItem으로 제출한 그리기 명령 수다. GPU batching/draw-call 수나 전체
게임 프레임 시간으로 해석하지 않는다. 채움 비율 0.5, 정상 아이콘/크롬 프리웜 조건.

| 경로 | 기준 v1/절차식 | 신규 정상 | 신규 정적 LOD |
|---|---:|---:|---:|
| 경신보 | 21 | 8 | 7 |
| 금강결계 | 16 | 7 | 6 |
| 흡인진 | 16 | 7 | 6 |
| 합계 | **53** | **22** | **19** |

기준은 고정 HEAD의 원본 렌더러를 ignored 캐시에 생성해 각 실제 draw 앞에 카운터만
넣은 probe로 실행했다. `prepare_sustained_timer_gauge_baseline.py`가 원본/계측본
SHA-256을 기록한다. 정상 기준 비용 terminal:

```
SUSTAINED_BASELINE_RESULT base=2757034e8 recovery=21 holy_barrier=16 magnet_field=16 total=53
sustained_timer_gauge_baseline_probe: ok
```

## 실행 씰과 캡처

- 17개 생산 타이머 진입점 × 7로케일 × 정상/LOD = **238건 GREEN**.
- 비율 0/0.5/1의 실제 fill receipt와 draw 수, 0비율 채움 미제출 검사.
- 3개 동시 활성의 0/2/4행, 재등장 순서, 프레임 경계 압축, v1 collar 비겹침 검사.
- [238건 receipt](accepted/receipts.json), [760×750](accepted/mixed_760x750.png),
  [2020×1246](accepted/mixed_2020x1246.png), [정적 LOD](accepted/mixed_static_lod.png),
  [러시아어 라벨](accepted/labels_ru.png).

캡처는 실제 타이머 생산 메서드를 Node2D 실창에서 호출한 Vulkan/mobile 화면이다.
배경은 판독용 단색 fixture, 2020×1246에서도 플레이필드 760×750을 중앙 배치했다.
전체 배틀 육안 QA나 독점 성능 측정 인증은 아니다.

```
SUSTAINED_GAUGE_RESULT routes=17 cases=238 failures=0 mixed_draw_ops=22 prewarm_usec=18690
sustained_timer_gauge_unified_smoke: ok
FB23_D1_REV1_QA_WRAPPER_OK exit=0 serious=0 captures=4 cases=238 priority=BelowNormal
```

위 cold 값은 이 fixture에서 아이콘+크롬 프리웜에 걸린 시간이며 전체 첫 프레임 비용이 아니다.
측정 플래그 점유는 WAIT로 취급했고 해제 후 재시도했다. 새 QA 래퍼는
AllowDuringPlay·BelowNormal 검증·고유 로그·finally 우선순위 복원을 적용한다.

역방향은 **경신보의 생산 타이머 함수만 실제 옛 절차식 본문으로 임시 치환**했다.
receipt가 14건(7로케일×2LOD) 사라지고 LOD 비용 차이 씰도 실패하여 총 15 RED.
[역방향 화면](reverse/mixed_760x750.png)과 [실행 결과](reverse/receipts.json)를 보존했다.
정상/역방향 760×750 이미지의 채널 차이 >8 픽셀은 4,703개다
([원본 해시와 픽셀 결과](pixel_counterproof.json)).
원래 신규 함수로 복원 후 위의 238건/4장 GREEN을 다시 확인했다.

```
SUSTAINED_GAUGE_RESULT routes=17 cases=224 failures=15 mixed_draw_ops=14
sustained_timer_gauge_unified_smoke: FAILED
FB23 D1 rev1 QA RED exit=1 serious=15
```

역방향의 14회는 receipt가 남은 두 경로만의 수치이며 3행 비용으로 비교하지 않는다.

## 기준에서도 재현되는 회귀 실패

이번에 바꾼 기존 런타임 13개 파일을 모두 기준 HEAD와 동일한 내용으로 임시 복원했고,
`git diff --name-only -- godot/scripts`가 비어 있는 상태에서 아래 네 씰을 다시 실행했다.
모두 동일하게 실패했다(PASS=0 FAIL=4 TOTAL=4, [원시 실행 기록](baseline_regressions.txt)). 이후 13개 파일을 수정본과 바이트 내용
동등하게 복원하고 정상 경로를 재검증했다. 관련 게임플레이/툴팁 변경은 이 작업에 넣지 않았다.

- `viper_ignition_aura_port_smoke`: `Ignition tooltip should expose its live +level and gold bonuses`.
  자체 ok/exit 0 뒤 ERROR가 있어 래퍼가 실패로 판정했다.
- `horn_strawberry_mask_port_smoke`: `building strawberry field destruction should not count as a reflect`, exit 1.
- `common_mugong_dash_rebrand_smoke`: dash_amplification의 6개 비한국어 로케일 Lv.1~3
  능력치 번역 18건과 dash_acceleration의 최대 레벨/첫 값/끝 값 3건, exit 1.
- `battle_boot_resource_prewarm_smoke`: 기존 perk overlay 프리웜 단계/완료 경계의
  8개 기대값 실패, exit 1. 종료 시 ObjectDB 누수 경고도 재현됐다.

따라서 **기존 씰 전부 GREEN 조건은 미충족**이며 이 네 기준 실패를 관제탑에 분리 보고한다.
초기 배치에서 존재하지 않는 `recovery_port_smoke.gd`를 지정한 실행 오류도 있었으며,
실제 경신보 production 입력을 호출하는 `feedback17_t3_activation_expansion_smoke.gd`로 정정했다.
전체 nightly는 이번 검증으로 대체하지 않는다.

## 표준 게이트

- [복원 후 검사](restored_green.txt): 변경된 18개 GDScript 경고 스캔 clean,
  신규 통합 씰과 FB16 T5 씰 재실행 GREEN.
- [실제 프로젝트 로드](load_gate.txt): graceful headless shutdown complete,
  래퍼 종료 성공. `[ApplicationQuitCoordinator]`의 정상 종료까지 확인했다.
- 기타 GREEN: horizontal stack, cleanse, warp, wheel, Dalji vision, adversity armor,
  Hyeonmun, active-item cache/facade/direct, feedback17 T3 경신보 입력,
  흡인진 rebrand, 금강결계 renderer, timer PSO.
  추가 배치 원시 기록은 [final_gates.txt](final_gates.txt)에 있으며,
  그 파일의 카탈로그/부트 실패는 위 기준 재현 결과와 함께 읽어야 한다.
- agent harness verifier와 새 QA 래퍼 PowerShell AST 검사 통과.
- CI/pre-push 목록 425/425 동일. 새 씰 등록 포함.
- `git diff --check` 통과. v1 PNG SHA-256은 FB16 승인 해시와 동일하다.

## 재현

```
godot/tools/run_sustained_timer_gauge_baseline.ps1 -GodotExe <console.exe>
godot/tools/run_sustained_timer_gauge_qa.ps1 -GodotExe <console.exe> -OutputDir <output>
```

기준 비교 래퍼는 고정 커밋의 두 렌더러와 `.gd.in` 프로브 템플릿을 고유한
`.godot/fb23_d1_baseline/run_*` 경로에 함께 생성하고 SHA-256을 확인한 뒤 실행한다.
준비되지 않은 개발자 캐시를 참조하는 실행 스크립트는 커밋하지 않는다.

새 워크트리는 전체 체크아웃 후 SHA가 일치하는 LFS 원본 2,048개와 source/import가
일치하는 임포트 캐시 2,653개를 씨딩했다. D2/D3의 추가 9개도 이전 최소 임포트 프로젝트와
source MD5·sidecar가 동일함을 확인하고 씨딩했다. 생성 캐시는 커밋하지 않는다.
