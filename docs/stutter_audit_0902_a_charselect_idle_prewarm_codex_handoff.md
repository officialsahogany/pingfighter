# 지시문 끊김조사 0902 배치 A — 캐릭터 선택 화면 진입 직후 유휴 판터 + 콜드 캐시 동기 로드

발행: 2026-09-02 관제탑. 기준 HEAD `f1a28ebe5`. 사용자 질문 "캐릭터 선택 화면이 항상
부드러운가". 증거 정본: `D:\tmp\stutter_audit_0902\probe_results\` (윈도우 프로브
3회 출력 `bo3c03a90`=콜드, `bzxoj30gq`=콜드+bg프리웜 A/B, `b929yfuui`=프리웜 완료 후
A/B).

격리 워크트리 `D:\codex_tmp\bosspong_stutter_a_f1a28ebe5`, 브랜치
`codex/stutter-a-charselect-idle-20260902`. **본 트리 편집·통합·푸시 금지.** 본 트리에는
`character_select_screen.gd`(+931/-243)·`character_live_preview.gd`(+678/-171)·
`character_select_prewarm.gd`·`character_select_preview_vfx_host.gd`·`boot_flow_scene.gd`
미커밋 WIP가 있다. 격리 트리는 HEAD 기준이므로 실측이 본 트리와 다를 수 있다. 착지 시
관제탑이 3-way 로 맞춘다. 착수 전 `docs/agent_operating_posture.md`,
`.claude/rules/godot-runtime-traps.md`(GRT-003·005·042), 메모리 성격의
`docs/godot_perf_optimization_playbook.md` #3·#5 를 읽어라.

## 실측 (관제탑, 2026-09-02, 144Hz·vsync off·72캡, BelowNormal 우선순위·시스템 부하 65%)

정상 경로(부트 프리웜 `CharacterSelectPrewarm.begin/update` 완료 후 진입):

| 구간 | 프레임 시간 |
|---|---|
| 캐릭터 전환 5회, 클릭 5회, 가슴 클릭 5회, 호버 스윕 | 전부 avg 13.89ms, max ≤ 14.3ms |
| 진입 직후 유휴 300프레임, `entry_background_prewarm` ON | avg 21.5ms, p95 57ms, p99 116ms, max 242ms, >50ms 22프레임 |
| 같은 자리에서 `entry_background_prewarm = null` | avg 13.89ms, max 14.2ms |
| `_ready`(`_load_portraits` 캐시 히트) | 584ms, 첫 프레임 242ms |

콜드 캐시(프리웜 없이 진입, 전투 후 복귀에서 리테인 셋이 빠졌을 때와 동일 경로):

| 구간 | 값 |
|---|---|
| `_ready` 동기 로드 | 5.7~5.9초 (5120² 무손실 페이지 20장 등) |
| 캐릭터 전환 `_select_index` 호출 | 200~450ms |
| 클릭 `_play_preview_click_motion` 호출 | 250~1,400ms (`play_fullframe_one_shot` → `load_imported_texture` 동기) |
| 가슴 클릭 | 160~1,200ms |

판정: **유휴 판터의 단일 원인은 배틀 진입 백그라운드 프리웜이다(A/B 확정).** 그 외 정상
경로는 평탄하다. 콜드 경로는 정상 흐름에서 프리웜이 덮지만, 커버리지 밖 자산이나 프리웜
미완 진입에서는 그대로 노출된다.

## A-1 (필수) — 유휴 백그라운드 프리웜이 화면을 흔들지 않게

소유자: `godot/scripts/ui/battle_entry_background_prewarm.gd` (`update` :77-103, 상수 :34-38),
호출부 `godot/scripts/ui/character_select_screen.gd` `_update_entry_background_prewarm` :284-289,
로더 `godot/scripts/resources/project_resource_loader.gd` `prewarm_texture_threaded_step` :211-.

메커니즘(INFERRED, 실측은 A/B 뿐): 스레드 로드가 끝난 프레임에 `load_threaded_get`
마무리 + 대형 텍스처 GPU 업로드가 메인 프레임에 얹힌다. 잡 목록은 스매셔/1층 전환
텍스처·필러 백플레이트·결과 시트로, 4096² BPTC 컷인·2508² 무손실 랜딩 배경 급이
섞여 있다.

수용 기준(측정 정의를 바꾸지 말 것):
- 프리웜이 도는 동안 유휴 프레임 p95 ≤ 16ms, 최대 ≤ 33ms (진입 첫 1초 제외).
- 프리웜 커버리지는 불변(잡 목록 동일). 총 완료 시간은 유휴 20초 이내이거나, 남은
  잡을 확정 인트로·전투 로딩 화면으로 넘겨 거기서 마저 돈다.
- 마우스 입력이 있는 프레임엔 마무리를 미룬다(선택 사항, 채택 시 근거 회신).

방향 후보(택일 또는 조합, 근거를 회신): (a) 무거운 자산의 마무리를 입력 없는 프레임에만
1건씩, 크기 기준으로 스케줄, (b) 대형 무손실 자산의 import 를 VRAM 압축/size_limit 으로
줄여 업로드 비용 자체를 낮춤(아트 계약 문서 확인 필수: 캐릭터 선택 Live2D 는
`compress/mode=0` 유지 계약이 있다, 배틀 전환 텍스처는 계약 없음), (c) 프리웜을 확정
인트로 구간으로 이동. 프레임당 폴링 시 `.import` ConfigFile 재파싱이 있다면 캐시하라.

씰: 헤드리스로는 GPU 업로드가 재현되지 않는다. **비헤드리스 프레임타임 프로브**로 봉인하라.
프로브 뼈대(관제탑이 쓴 것과 동일): `extends SceneTree`, `_init` 에서 `call_deferred("_run")`,
`Engine.max_fps = 72`, vsync 끄기, `CharacterSelectPrewarm.new()` 로 `begin("res://scenes/
character_select.tscn")` 후 `update()` 가 true 될 때까지 `await process_frame`, 그 다음
`load("res://scenes/character_select.tscn").instantiate()` 를 `get_root()` 에 추가, 300프레임
동안 `Time.get_ticks_usec()` 차이를 기록해 p50/p95/max 와 >20ms/>50ms 개수를 print, 이어
`screen.set("entry_background_prewarm", null)` 로 같은 측정 반복(대조군). 산출물을 로그로
남기고 수치를 회신하라. 실행은 `tools/assert_no_interactive_godot_game.ps1` 을 dot-source 해
`Assert-NoInteractiveGodotGame -AllowDuringPlay` 로 감싸고 `--log-file` 고유 경로를 써라.

## A-2 (필수, 검증 후 수정) — 콜드 캐시 동기 로드 경로의 안전망

정상 흐름은 프리웜이 덮는다. 다음 네 곳은 커버리지 밖이거나 캐시가 식으면 초 단위로
멈춘다. 각 항목을 **먼저 재현(콜드 프로브)** 하고, 재현되는 것만 고쳐라.

1. `character_live_preview.gd` `play_fullframe_one_shot` :344-370 의 동기
   `load_imported_texture`(:362). 캐시 미스면 40~116MB 시트를 메인 스레드에서 디코드한다.
   방향: 미스 시 스레드 로드로 넘기고 그동안 정적 아트를 유지(기존 idle 시트 스트리밍과 동일
   패턴), 동기 로드는 헤드리스 인자에서만.
2. `character_select_screen.gd` `_load_portraits` :597-660 이 `ProjectResourceLoader.load_texture`
   (raw PNG 우선, `project_resource_loader.gd` :99-109)로 스킬 아이콘·크롬·페이지를 동기
   로드한다. 캐시 히트가 아닌 항목만 `load_imported_texture` 로 바꾸고, 크롬 PNG 가 리테인
   셋(`character_select_prewarm.gd` `collect_retained_cache_paths` :114)에 빠져 있으면 추가하라.
   관제탑 마이크로벤치: 5120² 무손실 페이지 raw 디코드 370ms vs .ctex 277ms, 4096×512 시트
   34ms vs 44ms. raw 우회 자체는 원인이 아니니 정책을 뒤집지 말 것.
3. `character_live_preview.gd` `_drain_fullframe_sheet_load(block_until_complete=true)`
   :1101-1118 이 종료·전환 시 진행 중 시트에 블로킹한다. 필요한 경우(결과를 저장해야만 하는
   경우)만 남기고 나머지는 비블로킹 폐기로.
4. 세린(viper) `live2d_trim_rect` 부재 시 첫 draw 에서 `Texture2D.get_image()` 리드백이
   난다는 탐색 보고(미검증). 재현되면 데이터에 명시 trim rect 를 넣고 런타임 스캔을 제거.

씰: 콜드 프로브(프리웜 없이 진입)로 `_ready` ≤ 1초, 클릭 호출 ≤ 50ms(스트리밍 중엔 정적
아트 표시) 를 잠그고, 반증 레그는 동기 로드 원복 시 RED.

## 보고 형식·완료 기준

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load, CI/pre-push
락스텝 무손실, `git diff --check`) + A-1 비헤드리스 프로브 수치(ON/OFF 대조) + A-2 콜드
프로브 수치. 격리 후보 커밋 tip 을 회신하라. 착지는 관제탑이 한다. 아트 계약을 바꾸는
import 변경은 회신에 별도 표기하라.
