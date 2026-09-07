# FB23 성능 회귀 R1 — 1단계 계측·역픽스처 회신

기준: `91f719e5ec7442c00c9dfd886175e564451d5c02`.
격리 브랜치: `codex/fb23-perf-r1-91f719e5e-20260907`.
작업 트리: `D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e`.
증거 루트: `D:/tmp/fb23_r1/`. 본 트리 수정·착지·push 없음.

## 판정

**계측과 개별 OFF 실행은 확보했다. 네 커밋의 확정적인 ms 기여 및 ≤8ms 수리 완료 판정은 아직 아니다.**
독립 프로세스의 첫 프레임 편차가 크며, 직접 그리기 경로가 바뀌지 않은 보상에서도 OFF 간 큰 차이가 났다.
아래 차이를 그대로 커밋의 인과 기여로 합산하면 잘못된 결론이 된다.
각 오너의 같은 프레임 하위 라벨과 OFF 원시값을 함께 전달한다.

지도·보상·외부 모달·노드 모달의 계측 전후 4K Vulkan 캡처는 모두 **RGBA 차이 0**이다.
이번 1단계 런타임 변경은 라벨 추가뿐이며, 그림·해상도·히트 영역·E 모션을 바꾸지 않았다.

## 실판 로그의 의미

`live_play_20260907_1019/godot.log`에서 확인한 최대값은 지도 75.367ms, 보상 139.721ms,
외부 모달 46.528ms, 승리 `prepare_tower` 67.387ms, 패배 계속 32.441ms다.
이는 **2초 집계 창의 최대값**이다. 지속 13fps/7fps라고 환산할 근거는 없으며,
최초 진입과 이후 반복 프레임을 분리해야 한다. 실판 이후 창에도 스파이크가 있어
모든 실판 지연이 최초 1회뿐이라고 확정하지도 않는다.

실판의 화면 설정은 **3840×2160, fullscreen, 72fps cap, Viper, Vulkan**이다.
재현은 같은 픽셀 크기의 Vulkan 창에서 수행했다. 보상은 기존 production QA의 Smasher/3장 픽스처이며,
사용자의 실제 로드아웃 전체를 복제한 런은 아니다.

## 하위 라벨

기존 `BattlePerfLogger`를 그대로 사용한다. `BattleSceneDrawer`가 동기 draw 범위를 열고 닫으며,
`meta_screen_perf.gd`는 범위 안에서만 기존 logger에 세부 샘플을 보낸다.
여러 카드/버튼의 같은 라벨은 **한 루트 draw 안에서 합산**한다.
서로 다른 프레임의 leaf 최대값을 더하지 않는다.

| 루트 | 새 하위 라벨 |
|---|---|
| 보상 | snapshot/model, backdrop, title/text/particles, cards, descriptions, status panel, absorption/stats |
| 카드 | glow, base/border, medallion/icon, nameplate/text/finish |
| 능력치 | rows, build_rows, refresh_cache, ledger, text_rows, preview |
| 지도 | model, curves/dots/brush geometry, background, routes, floor guides, nodes/marker, map clouds |
| D 층 제목 | cloud/plaque/seal blit, text |
| E 층 제목 | backdrop/overlay, ink, gold arcs/rays, drift clouds, gold sweep |
| UI-007 | button chrome, button text |
| 외부 모달 | swap panel blit, selection/card blit, text |
| Tower 준비 | capture reentry, reset/run, graph, scroll assets, BGM, spring/campfire/dialogue/pickup assets, restore, resolution, currency FX |

E는 계측만 했다. 72fps cap의 기존 reduced LOD에서는 gold arcs/rays가 생략되므로,
해당 비용을 전체 LOD 비용으로 일반화할 수 없다.

### 같은 첫 프레임의 오너 분해

다음은 `instrumented_reward_4k`, `labels_map_title_4k`, `instrumented_external_4k`,
`labels_node_4k`의 서로 독립적인 실행이다. 서로 다른 행의 수치를 합산하지 않는다.

| 화면/오너 | 첫 프레임 ms | 해당 프레임의 주요 하위 비용 ms |
|---|---:|---|
| 보상 3장 | 108.568 | 능력치 rows 70.705; title/text/particles 10.367; cards 7.774; descriptions 6.127; status panel 5.700 |
| 카드 3장 내부 | 7.774 | base/border 1.725; glow 0.019; medallion/icon 0.185; nameplate/text/finish 3.908 |
| 지도+층 제목 | 121.523 | model 66.587; nodes/marker 24.440; D chrome 13.664; routes 1.855; floor guides 1.467 |
| D 층 제목 내부 | 13.664 | text 13.601; cloud/plaque/seal 합 0.027 |
| E 층 제목 | 0.094 | backdrop 0.037 + overlay 0.057; reduced LOD |
| 외부 모달 | 14.323 | swap text 8.305; panel/card-selection blit 합 0.025 |
| UI-007 shop exit 포함 | 21.098 | button chrome 0.035; button text 3.240 |

추가 라벨을 단 보상 실행에서는 `stats.build_rows` 182.109ms, `stats.refresh_cache` 0.084ms였다.
이 실행은 동시 source-history I/O가 있어 시간 비교에서 제외한다. 다만 큰 구간이
`CharacterInfoOverlayStatsPresenter.build_player_stat_rows` 안이라는 위치 증거이며,
능력치 원장 배경 blit 전체를 70~180ms라고 부르면 안 된다.

### 고정 시드의 새 런·첫 승리 준비

`labels_prepare_4k_final/prepare.json`: seed **59001**을 실제 selection에서 확인했다.
실제 boot controller → `prepare_new_run_map` → render prewarm을 호출한 뒤,
기존 deterministic selector-flight 픽스처로 첫 combat에 도달하고 실제 match-flow의
`_prepare_tower_ascent_vertical_slice`를 호출했다. boot/승리 준비의 owner는 in-tree Node다.
선택 공 물리만 RefCounted fixture이고, 전체 승리 연출의 모든 형제 오너를 재현한 것은 아니다.

| 구간 | ms |
|---|---:|
| C new_run_map 준비 1회 | 199.035 |
| 그중 graph | 47.000 |
| 그중 scroll assets | 64.838 |
| 그중 dialogue/pickup assets | 7.100 |
| 첫 combat 뒤 prepare_tower subtree | 86.254 |
| 그중 currency FX | 58.823 |
| 그중 graph | 14.731 |
| 그중 dialogue/pickup assets | 7.128 |
| 그중 spring assets | 3.689 |
| 그중 reset/run + capture + restore + resolution | 1.412 |

별도 static-asset priming 909.117ms는 위 시간에서 제외하고 JSON에 기록했다.
`_reset_runtime_state()`가 준비된 카탈로그를 비우므로 priming 뒤에도 일부 비용이 반복된다.
GameAudio는 fixture에 없으며 BGM은 `missing_game_audio`; 오디오까지 포함한 실제 부트 예산 인증은 아니다.
첫 전투 transition 1회, 승리 전 그래프 존재, 준비 승인, seed 일치가 모두 확인됐다.
24ms/8ms 기준은 이 런에서 충족하지 못했다.

## 네 착지분 각각 OFF

생성기 `build_feedback23_r1_reverse_fixtures.py`는 고정 HEAD 위에 각 커밋의 역방향 헌크를 적용한다.
반복 문맥은 함수 본문이 해당 착지 이후 바뀌지 않았음을 검사한 뒤 정확한 부모 본문으로 돌린다.
생성 최종 라인: `FB23_R1_REVERSE_FIXTURES_OK commits=4 conflicts=0`.
`fixtures/audit.json`에 적용 헌크/함수를 기록했다.

추가 모듈은 이후 의존성의 파싱을 위해 남겨둔다. D OFF는 E 앵커를 유지하기 위해 D 레이아웃의
const/instance/prewarm을 보존하고 D draw dispatch와 교체 UI를 되돌린다.
따라서 표는 **측정한 draw/entry 경로 OFF**이며, 모듈 초기화까지 완전히 제거한 역사적 전체 빌드는 아니다.
각 OFF는 하위 observer를 제거한 같은 base/root-label 버전과 비교했다.

| 레그 | 보상 first / warm p95 | 지도 first / warm p95 | 외부 first / warm p95 | 노드 first / warm p95 |
|---|---:|---:|---:|---:|
| plain A | 106.269 / 5.037* | 99.616 / 4.010 | 13.572 / 0.659 | 18.037 / 0.894 |
| plain B 재측정 | 157.030 / 5.035 | 170.678 / 4.089 | 11.117 / 0.472 | 17.231 / 0.737 |
| E OFF d00438a62 | 154.738 / 5.448 | 114.231 / 4.640 | 12.820 / 0.524 | 21.531 / 0.852 |
| D OFF d7f427670 | 235.251 / 5.769 | 168.998 / 4.209 | 7.644 / 0.618 | 22.787 / 1.628 |
| C OFF b1f90ecce | 255.929 / 8.834 | 319.047 / 6.148 | 16.563 / 0.744 | 25.166 / 1.084 |
| UI-007 OFF f782c17ff | 159.394 / 4.963 | 171.393 / 4.981 | 11.901 / 0.589 | 16.800 / 0.724 |

단위 ms, 각 20 cold/warmup + 120 warm draw, 첫 프레임을 숨기지 않았다.
*plain reward A는 시작 시 nightly 프로세스가 기록되어 성능 비교에서 제외한다.
E 배치 일부에는 source diff I/O, 최종 보상/지도 계측 배치에는 source-history I/O도 있었다.
모든 런은 editor companion이 있어 `diagnostic_only`다. 환경 오염을 보정한 수치라고 주장하지 않는다.
plain B 배치 동안 자체 대량 diff/blame/asset 작업을 멈췄다. 같은 기준 코드의 map first가
A 99.616 → B 170.678ms인 반면 warm p95는 4.010 → 4.089ms였다.
이 분산은 단일 cold OFF 차이를 확정 기여로 사용할 수 없다는 추가 반증이다.

고정 seed 59001의 `off_C_prepare_4k_final`은 native_exit=0/serious=0,
`c_present=false`, `boot_steps=[]`, `graph_present_before_victory=false`, victory prepare 149.345ms다.
C ON은 새 런 지도를 거쳐 기존 그래프가 있는 첫 승리이고 OFF는 지도 없이 첫 승리이므로,
149.345−86.254ms를 순수 함수 비용 차이로 해석하지 않는다. C의 새 부트 진입 작업이 제거된 것은 확인했다.

| 착지 | 관측된 국소 차이 / 기여 판정 |
|---|---|
| E | 72fps 직접 하위 비용 0.094ms. map warm A−OFF = −0.630ms로 부호도 일치하지 않아 75ms 원인으로 확정 불가. 전체 LOD 및 실판 재계측은 Claude 회신 대상. |
| D | 외부 모달 cold A−OFF = +5.928ms, warm = +0.041ms. 현재 D text의 첫 비용은 확인됐으나 반복·환경 통제가 없어 확정 인과 ms 아님. 이미지 blit은 작은 비용. |
| C | 이전에 없던 new_run_map.prepare가 실제 199.035ms 한 호출로 실행됨. 이것은 해당 entry 작업 비용이며 전체 부트 증가량과 같다고 단정하지 않음. 지도 draw/보상에 대한 독립 ms 기여는 미분리. |
| UI-007 | 노드 cold A−OFF = +1.237ms, warm = +0.170ms. 버튼 하위 비용과 범위는 확인됐으나 주변 편차보다 작아 확정 인과 ms 아님. |

참고로 B−OFF의 외부 D 차이는 cold +3.473ms / warm −0.146ms,
노드 UI 차이는 cold +0.431ms / warm +0.013ms다. 확정 기여와 원시 차이를 구분해야 한다.

보상 draw의 직접 카드/능력치 본문은 네 착지의 직접 변경 구간이 아니다.
공유 폰트·리소스 캐시와 초기화 순서의 간접 영향은 아직 분리하지 않았다.

## 픽셀 및 실행 게이트

| 검사 | 결과/증거 |
|---|---|
| 계측 전후 Vulkan 3840×2160 | 보상·지도·외부·노드 4쌍 모두 changed_pixels=0, changed_channels=0, max_channel_diff=0; `pixels_labels_*.json` |
| E OFF 실제 반영 | 지도 changed_pixels=511819; `pixels_off_E.json` |
| D OFF 실제 반영 | 외부 모달 changed_pixels=1692460; `pixels_off_D.json` |
| UI OFF 실제 반영 | 노드 changed_pixels=59644; `pixels_off_UI.json` |
| 하위 라벨 요구 GREEN | `labels_{reward,map_title,external,node}_4k_final`: native_exit=0, serious=0, 120 draw, 필수 leaf 존재 |
| observer 제거 RED | `removed_labels_reward_4k`: native_exit=1, serious=2; `FB23_R1_MISSING_LEAF draw.reward_pick.model_snapshot` |
| observer 원복 GREEN | `restored_labels_reward_4k`: native_exit=0, serious=0, 필수 leaf 재확인 |
| focused warning | 12 scripts, exit=0; `Godot warning scan passed with no GDScript warnings.` |
| production smokes | D chrome, UI-007, map overlay, reward pick, vertical slice: exit=0; `Smoke summary: PASS=5 FAIL=0 TOTAL=5` |
| headless load | exit=0; `[ApplicationQuitCoordinator] graceful headless shutdown complete`; `Godot headless load check passed.` |
| Python / PowerShell 도구 구문 | `FB23_R1_PYTHON_PARSE_OK files=4`; `FB23_R1_POWERSHELL_PARSE_OK` |

스모크 목록을 추가하지 않았다. 기존 지도·보상·UI-007 focused CI/pre-push 등록은 양쪽에 존재한다.
nightly 전체 스위트 완료를 주장하지 않는다. 2단계 예산 씰은 수리와 함께 갱신해야 한다.

## 소유권 및 다음 단계

- **C:** 새 런 부트 준비를 협력식으로 나누고, 같은 런에서 재구축/재준비하는 정적 데이터를 보존할 후보.
- **D/UI-007:** 글자 크기 맞춤·2줄 분할 계산의 결과 캐시. 이미지 크기·히트 영역·문구·E 모션 유지 및 RGBA 0 재검증.
- **추가 승리 비용:** `tower_ascent_flow_state.prewarm_scripted_event_currency_fx` →
  `TowerScriptedEventCurrencyFxHost.prepare` → `PlazaCoinTradeFxRuntimeHost.ensure_ready`.
  이 오너는 `3c8e21682e` (`feat(tower): scripted event dialogue and currency FX channels (SE-C)`)에서 추가됐다.
  네 대상 착지 외 구간이므로 별도 오너 회신/준비·캐시 수명 관리 범위 결정을 요청했다. FX 작화 변경은 하지 않는다.
- **기존 패배 32ms:** `battle_terminal_overlay_idle_coordinator.process_idle` →
  `defeat_chance_gems_continue_screen.update` → cinematic events / revival transition / transition FX 동기화.
  오너 지목만 했으며 수리하지 않았다.

## 재현

`godot/tools/run_feedback23_r1_meta_perf_probe.ps1 -Case reward -Resolution 3840x2160 -RequireLeaves -OutputDir <unique-dir>`.
Case는 reward, map, map_title, external, node, prepare다.
원시 `measurements.json`/`prepare.json`, Vulkan PNG, `wrapper.json`, 이후 레그의 `source.json`을 보관한다.

wrapper는 외부 lane flag가 있으면 WAIT, nightly 프로세스가 있으면 WAIT한다.
자기 token의 flag만 생성·회수하며, caller/child BelowNormal 확인과 child PID admission 후 측정한다.
고유 native 로그 및 APPDATA를 쓰고 finally에서 복원한다. 사용자 editor/game을 종료하지 않는다.
역픽스처는 `manage_feedback23_r1_fixture.py`가 출력하는 focused apply_patch로 전환하고,
이전 Godot 종료 후 적용하며 최종 candidate 검증 전 snapshot으로 복원한다.

초기 격리 import의 원시 후보 LFS 이미지 오류, 첫 reward의 미완료 import, fade로 검게 가려진 초기 map,
D OFF의 최초 파싱 실패, 잘못된 seed/불완전 selector fixture의 prepare 실행은 유효 결과에서 제외했다.
이 예비 RED 및 취소한 read-only blame을 숨기지 않으며, 사용자 프로세스는 건드리지 않았다.
