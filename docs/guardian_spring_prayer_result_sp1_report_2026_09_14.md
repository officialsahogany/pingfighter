# SP-1 수호의 샘터 기도 결과 연출 인계

기도 2초 의식의 거래를 한 번 적용한 뒤 `prayer_result`에서 플레이어 초상을 올리고,
발광과 폭발 후 결과 대사를 유지한다. 대사를 해제해야 기존 자동 경로 대기가 시작된다.
판정은 **SP-1 기능 GREEN / 역방향 3종 의도한 RED / 기존 기준선 RED 3건 / review_pending**이다.
전체 프로젝트 GREEN 또는 착지 완료를 뜻하지 않는다.

- 작업 시작 시 최신 기준: `c5519e11de8e5859b30592790bda0e0aa897b625`.
  `a9474c7e6`가 조상임을 확인했다.
- 브랜치: `claude/spring-prayer-result-reveal-20260914`.
- 트리: `D:/codex_tmp/bosspong_autosave_s1_61682e166`.
  SP-1 지시의 착지된 트리 재사용 원칙에 따라 착지 증거가 있는 S1 트리를 사용했다.
  기존 S1 브랜치와 등록부를 보존하고 별도 SP-1 수명 등록부를 만들었다.
- 본 트리 편집, 통합, 푸시 없음. 작업 중 본 트리 HEAD는
  `7265c099ac554696e764042ccce0175eaa736751`로 이동했으며 이 후보에는 통합하지 않았다.
- 이 보고서가 포함된 후보 커밋 SHA는 최종 응답 및 외부 `delivery.json`에 기록한다.
  착지는 관제탑 소유다.

## 파일별 변경

경로의 `godot/` 접두사를 생략했다.

| 파일 | 변경 |
| --- | --- |
| `scripts/tower_ascent/tower_guardian_spring_presentation_state.gd` | 결과 국면, 무한 대기, 타이핑, 입력 소유, 프리웜 포트레이트, 1회 오디오, 해제/강제 정리 |
| `scripts/tower_ascent/tower_ascent_node_modal_state.gd` | 결과 진입·입력·포트레이트 프리웜의 얇은 위임 |
| `scripts/tower_ascent/tower_ascent_flow_node_progress.gd` | 실제 의식 완료의 accepted/applied prayer만 결과 진입. 의식 입력 폐기 앞에서 결과 입력 처리. 저장 복원은 메뉴 |
| `scripts/tower_ascent/tower_ascent_flow_state.gd` | 현재 캐릭터 정본 초상 1장 프리웜 |
| `scripts/tower_ascent/tower_ascent_flow_map_progress.gd` | prepare가 `_active_owner` 설정보다 빠르므로 실제 owner를 프리웜에 전달 |
| `scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd` | normal prepare를 건너뛰는 resume 준비 및 직접 snapshot 활성화도 프리웜 |
| `scripts/tower_ascent/tower_guardian_spring_prayer_result_renderer.gd` | 신규 static 결과 렌더러. 공용 RPG 크롬과 host sync 소유 |
| `scripts/tower_ascent/tower_ascent_flow_renderer.gd` | preload·국면 등록·결과 위임. diff +5/-1, 위임 제한 10줄 이내 |
| `scripts/tower_ascent/tower_guardian_spring_ritual_fx_host.gd` | 프리웜 Sprite2D/장막, 기존 lotus/ripple/particle/tween 재사용, 대화창 제외 클립, 수명 정리 |
| `shaders/tower_spring_prayer_blessing.gdshader` | 알파 내부 밝은 채움, 4방향 이웃 알파 림, flash, framebuffer 제외 클립 |
| `shaders/tower_spring_particle_clip.gdshader` | 기본값 0인 선택적 exclusion feather. 신규 결과 후광에서만 활성화 |
| `scripts/core/battle_pso_prewarmer.gd` | blessing 셰이더 step30 목록 및 실제 draw dispatch 등록 |
| `scripts/tower_ascent/tower_ascent_node_modal_localization.gd` | 7종 결과 대사 및 정수/소수 bonus 서식. 기존 receipt 보존 |
| `tests/tower_guardian_spring_prayer_result_smoke.gd` | 실제 Tower 입력/의식/거래/경로·복원·RNG·입력·정리·오디오·프리웜·로케일 씰 108개 |
| `tests/tower_guardian_spring_ritual_fx_smoke.gd` | 프리웜 재질 수 8 → 11 갱신 |
| `tools/tower_guardian_spring_ritual_fx_visual_qa.gd` | 같은 재질 수 기대값 갱신 |
| `tools/tower_guardian_spring_prayer_result_visual_qa.gd` | 실제 flow 모델/렌더러/호스트를 사용하는 Vulkan 12장 및 픽셀 비교 |
| `tools/run_tower_guardian_spring_prayer_result_visual_qa.ps1` | AllowDuringPlay, 검증된 BelowNormal, 고유 로그, finally priority 복원, 오류/종단 검사 |
| `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1` | 신규 씰을 두 목록 동일 위치에 등재 |
| `docs/godot_module_ownership_ledger.md`, `docs/godot_port_architecture.md` | SP-1 소유 경계 기록 |
| 신규 `.gd` 3개 / `.gdshader` 1개의 `.uid` | Godot가 발급한 고유 UID |

`execute_node_action`와 `_execute_guardian_spring_action_scoped` 함수 본문은 기준선과 동일하다.
정본 `player_character_portrait_catalog.gd`, 저장 export 구조, 권위 RNG, 기존 receipt의 `3.0%p`를 보존했다.
Yeonhwa는 perk context의 Smasher 별칭 때문에 초상이 바뀌지 않도록 원래 owner id가
`yeonhwa`인 경우에만 정본 Yeonhwa를 선택한다. 카탈로그 변경은 없다.

## 타임라인과 입력

아래 t는 원래 2.0초 기도 의식 종료 후 결과 국면의 시계다.
실제 flow를 1/60초 이하 단위로 갱신하고 Vulkan frame 완료 후 캡처했다.

| t | 상태 | 동작 |
| --- | --- | --- |
| 0.00~0.45 | rise | 높이 440의 초상, alpha/scale/y ease-out, 장막 0 → 0.55 |
| 0.45~1.40 | charge | 알파 내부 금빛 채움, 후광 회전·숨, 상승 티끌 |
| 1.40 | burst | 초상 flash, 기존 폭발/파문/서지/flash tween, 오디오 1회, 대화창 등장 |
| 1.40~1.75 | burst | 0.35초 flash 감쇠, 30cps 타이핑 |
| 2.40 캡처 | dialogue | 한국어 한 줄 완료. 초상·후광 유지, 무한 입력 대기 |
| dismiss 후 | menu | 호스트 즉시 정리. 기존 0.10 + 0.36초 업데이트 후 ROUTE_AIM, wind roll +1 |

1.4초 이전 Enter·클릭·터치는 폐기한다. 폭발 전에 누른 포인터를 이후에 떼어도 활성화하지 않는다.
폭발 이후 Enter/KP Enter/Space 또는 같은 공용 RPG 영역에서 누르고 뗀 좌클릭/같은 손가락 터치만 활성화한다.
타이핑 중 활성화는 전체 표시, 완료 후 활성화는 해제다. 이미 타이핑이 끝났다면 한 번에 해제한다.
ESC, 키 반복, 서로 다른 영역의 드래그는 해제하지 않는다. TAB/M 사이드 오버레이도 차단한다.
오디오는 `play_tower_spring_chosik_learn` 1회 재사용이며 전용 신규 SFX는 사용자 제공 대기다.

## 6종 포트레이트 배치

원본 알파 bbox는 alpha > 0, 끝 좌표 exclusive이다. 기준 좌표는 760×750이며
텍스처 전체의 높이 440, 중심 x=380, 바닥 y=512를 유지했다. 모든 로컬 y 오프셋은 0이다.
6종 실창을 직접 확인했다. 대화창의 큰 투명 크롬 캔버스도 제외하는 계약을 지키면서
잘린 하단이 직선으로 보이지 않도록 초상/후광에 48 base px feather를 적용했다.
표의 배치 bbox는 이 제외 클립 전 원본 알파의 기하학적 투영이다.

| 캐릭터 | 원본 크기 | 원본 알파 bbox | base 배치 알파 bbox | y 오프셋 |
| --- | --- | --- | --- | --- |
| yeonhwa | 1024×1024 | (230,128)~(744,903) | (258.83,127.00)~(479.69,460.01) | 0 |
| smasher | 1024×1024 | (155,38)~(856,989) | (226.60,88.33)~(527.81,496.96) | 0 |
| soldier | 1536×1536 | (153,34)~(1412,1524) | (203.83,81.74)~(564.48,508.56) | 0 |
| blacksmith | 1024×1024 | (209,122)~(807,957) | (249.80,124.42)~(506.76,483.21) | 0 |
| optimus | 1146×1372 | (178,11)~(1012,1372) | (253.32,75.53)~(520.79,512.00) | 0 |
| viper | 1536×1536 | (247,63)~(1260,1484) | (230.76,90.05)~(520.94,497.10) | 0 |

전체 source 경로/소스 hash/기준선 비교는 외부 `baseline_and_portraits.json`에 있다.

## Vulkan 픽셀 증거

증거 루트: `D:/tmp/spring_prayer_result_20260914/`.
캡처는 `captures/`에 보존했으며 추적 파일 또는 import 캐시에 포함하지 않는다.
Godot 4.6.2, mobile/Vulkan 실창, 2020×1246, content_scale DISABLED.

| 캡처 경로 (증거 루트 기준) | 상태 t | 강한 lit 픽셀 | 초상 rect 평균 휘도 |
| --- | --- | --- | --- |
| `captures/smasher_0.30.png` | rise 0.30 | 47,978 | 0.387275 |
| `captures/smasher_1.00.png` | charge 1.00 | 65,043 | 0.449313 |
| `captures/smasher_1.45.png` | burst 1.45 | 174,205 | 0.538075 |
| `captures/smasher_2.40.png` | dialogue 2.40 | 48,985 | 0.382601 |
| `captures/viper_0.30.png` | rise 0.30 | 25,752 | 0.313908 |
| `captures/viper_1.00.png` | charge 1.00 | 35,585 | 0.386206 |
| `captures/viper_1.45.png` | burst 1.45 | 156,257 | 0.522011 |
| `captures/viper_2.40.png` | dialogue 2.40 | 28,977 | 0.344616 |

추가 4장: `captures/yeonhwa_2.40.png`, `captures/soldier_2.40.png`,
`captures/blacksmith_2.40.png`, `captures/optimus_2.40.png`.
모든 경로와 수치는 `captures/manifest.json`에 있다.

강한 lit 기준은 휘도 > 0.65이면서 같은 프레임 host-off 대비 증가 > 0.16이다.
Smasher/Viper 모두 1.45초 휘도 > 1.0초 휘도다. 타이핑/호스트를 고정한 host-on/off 이미지 바이트를
대화창 chrome rect 안에서 비교해 동일함을 확인했다. 결과 렌더러가 그리는 크롬 안 장막 밑색도 두 이미지에 동일하다.
각 캡처에서 클리핑 부모를 24px 안쪽으로 줄이고 캔버스 좌표를 보존한 추가 비교로
4개 레터박스 스트립의 host-on/off 픽셀 차이 0도 확인했다. 프로브 후 원래 크기를 복원한다.
초상 선택, 2.4초 타이핑 완료, 매 캐릭터 dismiss 후 호스트/트윈/초상 참조 정리를 검사했다.

종단: `SP1 Vulkan captures=12 resolution=2020x1246 failures=0`,
`tower_guardian_spring_prayer_result_visual_qa: ok`,
`Spring prayer result Vulkan QA passed: 12 captures, 6 portraits, dialogue exclusion and retirement.`
래퍼 exit 0, 로그 `visual_clip_sealed.log`. 최종 래퍼의 독립 BelowNormal 보장도 `visual_wrapper_final.log`에서 verified priority, 12 captures, exit 0으로 재확인했다.

## 프리웜과 수명

현재 캐릭터 1장의 `ProjectResourceLoader.load_texture`는 Tower 진입에 있다.
결과 시작은 이미 캐시된 Texture2D를 전달한다. 첫 visible sync/draw에서 소스 파일·ResourceLoader 호출,
이미지 생성 또는 Node/ShaderMaterial 생성이 없음을 비어 있지 않은 실제 함수 본문으로 검사했다.
호스트의 기존 프리웜/캐시 계수 씰도 통과했다. 이번 증거는 소스 경로와 기존 계수 검사이며
별도 엔진 전역 파일 I/O 추적기를 추가한 것은 아니다.

신규 초상 적재 호출의 전/후 `Time.get_ticks_usec()` 차이:

| 첫 해당 초상 적재 | Vulkan QA 델타 usec |
| --- | --- |
| smasher | 30,532 |
| viper | 34,800 |
| yeonhwa | 17,593 |
| soldier | 40,049 |
| blacksmith | 19,128 |
| optimus | 31,362 |

헤드리스 기능 검사의 첫 Smasher 적재는 14,724 usec였다.
이는 타워 진입에 추가된 초상 프리웜 구간의 실측 비용이다. 본 트리 게임/에디터가 열린 환경이므로
두 커밋의 전체 cold-entry 비용에 대한 무경합 성능 인과 판정은 실행하지 않았다.
Shader inventory와 step30 실제 draw dispatch에 blessing이 함께 등재됐다.
재질은 8 → 11, 입자 레이어는 기존 4개다. dismiss/close/스테이지 전환에서
활성 겹·입자·트윈을 지우고 active portrait 참조를 해제한다. 다음 진입용 자원 캐시는 유지한다.

## 게이트와 역방향

모든 실행은 격리 트리에서 저장된 개별 Godot 로그를 사용했다. 본 트리 에디터/게임 종료나
headless `--import`를 수행하지 않았다. 누락 캐시는 source 및 `.import` SHA256이 일치하는
donor의 해당 산출물만 seed하고 산출물 hash도 확인했다. 환경 실패가 사라진 4개 씰을 재실행했다.

| 게이트 | 판정 및 실제 종단 | 로그 |
| --- | --- | --- |
| SP-1 최종 기능 | `SP1 checks=108 failures=0`, `tower_guardian_spring_prayer_result_smoke: ok` | `functional_final.log` |
| 기존 ritual FX | `tower_guardian_spring_ritual_fx_smoke: ok (179 assertions)` | `functional_final.log` |
| 기능+FX+기준선 관찰 probe 래퍼 | exit 0, `Smoke summary: PASS=3 FAIL=0 TOTAL=3`, `All Godot smoke tests passed.` | `functional_final.log` |
| 역방향 i: begin 호출 제외 | exit 1, checks=107 failures=15, `SP1_BEGIN` 및 `SP1_HOLD` RED | `reverse_begin.log` |
| 역방향 ii: RITUAL_PHASES 등록 제외 | exit 1, checks=107 failures=19, `SP1_HOLD` RED | `reverse_phase.log` |
| 역방향 iii: BURST_AT 입력 비교 제외 | exit 1, checks=108 failures=7, Enter/클릭 `SP1_EARLY` RED | `reverse_input_sealed.log` |
| 세 역방향 각각 | `Smoke summary: PASS=0 FAIL=1 TOTAL=1`; 수정 복구 후 최종 기능 GREEN | 위 로그 |
| 접촉 경고 검사 | exit 0, `checked 15/15`, `Godot warning scan passed with no GDScript warnings.` | `warnings_final.log` |
| 헤드리스 로드 | exit 0, graceful shutdown complete, `Godot headless load check passed.` | `load_final.log` |
| diff 공백 | `git diff --check` exit 0 | 인계 시 재확인 |
| CI/pre-push | exit 0, `Focused smoke inventory: ok`. 후보 tests=536, missing=5 allowed=5 new=0 stale=0 errors=0. 기준선 tests=535 대비 SP-1 1개 증가, 기존 allowlist 무변 | `inventory_baseline.log`, `inventory_candidate.log` |
| 전체 nightly / 전체 warning scan | 미실행. focused 증거로 대신 완료 선언하지 않음 | 해당 없음 |

역방향 검증 중 예전 "마지막 visible count == 0"만으로는 조기 입력이 스킵 후 해제까지 일으켜
0으로 리셋되는 경우를 놓치는 점을 발견했다. 각 Enter/클릭 직후 phase 유지와 count를 함께 잠가
공허 GREEN을 막았다. 세 다리 완료 계수도 별도로 검사한다.

## 기존 샘터 12종 및 추가 회귀

| 기존 샘터 씰 | 최종 판정 |
| --- | --- |
| `feedback20_df_guardian_vitality_spring_options_smoke` | 기준선 RED: ru passive vocabulary |
| `tower_guardian_spring_chosik_bridge_smoke` | GREEN |
| `tower_guardian_spring_feedback13_smoke` | GREEN |
| `tower_guardian_spring_rest_card_adapter_smoke` | GREEN |
| `tower_guardian_spring_slot_and_prayer_smoke` | GREEN, 캐시 보충 후 오류 없는 래퍼 재확인 |
| `tower_guardian_spring_stage2_smoke` | 기준선 RED: 훈련 amount 3.0 기대, 실제 4.5 |
| `feedback24_e_spring_origin_smoke` | GREEN |
| `tower_ascent_guardian_spring_node_smoke` | GREEN, direct path 및 `rng_parity=true` |
| `tower_guardian_spring_presentation_smoke` | GREEN, 캐시 보충 후 재확인 |
| `tower_guardian_spring_ritual_fx_smoke` | GREEN, 179 assertions |
| `tower_guardian_spring_runtime_path_smoke` | GREEN, 캐시 보충 후 재확인 |
| `tower_guardian_spring_stage3_smoke` | GREEN |

추가 `guardian_spring_portrait_render_context_smoke`는 캐시 보충 후 GREEN,
`tower_node_modal_side_overlay_shortcut_smoke`는 GREEN (88 checks).
처음 16개 래퍼는 PASS=9 FAIL=7, 캐시 보충 후 실패 관련 5개 재실행은 PASS=4 FAIL=1이었다.
같은 최종 소스의 최근 유효 결과를 합치면 총 16종 중 GREEN=13, 기준선 RED=3이다.
이는 단일 래퍼의 PASS=13 출력으로 주장하는 합계가 아니다.

기준선 RED의 근거:

1. ru: `LanguageSettings.translate_text`는 data map보다 `lingpet_localization.gd`를 우선한다.
   실제 반환은 `Жизненная сила призванного духа-хранителя расходуется медленнее.`이어서
   기존 씰의 `живуч` 요구가 실패한다. 씰 및 관련 번역 owner 4개는 기준선과 동일하다.
2. stage2: `physique_training_catalog.gd`의 실제 `physique_move_speed.amount`가 4.5다.
   기존 씰은 3.0을 요구한다. 씰/카탈로그는 기준선과 동일하며 별도 runtime probe도 4.5를 출력했다.
3. 전체 `battle_shader_pso_coverage_seal_smoke`: `res://shaders/main_menu_title_reveal.gdshader`
   미등록으로 실패한다. 기준선과 후보의 unowned 집합이 정확히 이 한 경로이고 신규 unowned는 0이다.
   SP-1 blessing의 목록 및 실제 dispatch는 신규 씰에서 GREEN이다.

근거 파일 `baseline_and_portraits.json`은 `git show c5519e11...:<path>`와 현재 소스를
정규화 후 비교한 동일성 및 SHA256을 담는다. 기준선 전체 트리에서 별도 전체 suite를 실행한 증거는 아니다.
이 세 항목은 SP-1 범위 밖이므로 수정하지 않았으며, 기존 샘터 12종 전부 GREEN이라는 착지 조건은 미충족이다.

## D1~D4

제안값과 다르게 적용한 항목은 없다. 결과는 한국어 존댓말 한 줄 `모든 능력치가 3% 증가하였습니다.`,
기존 receipt는 `3.0%p`, 명패 없음, 폭발 전 입력 폐기, 공용 RPG 타이핑 스킵/해제,
기존 learn SFX 재사용이다. D1 문구 통일과 D4 전용 SFX는 별건이다.
