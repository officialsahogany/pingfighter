# 허실쌍투 rev1 검증 보고 — rev2 오디오 수리 추가

브랜치: `codex/spectral-twin-rev1-verify-20260905`
워크트리: `D:/codex_tmp/bosspong_spectral_twin_rev1_verify_20260905`
기준: 핸드오프 발행 `f7da0d9b2`의 부모 `e992842dde1bb95a4c7cf54bc8d3b0d1674a71a7`.

## rev2 현재 판정

**오디오 수리와 A 전체 경로 GREEN, B 재확인 GREEN, C R7 착지 후 2종 GREEN.**
실제 Vulkan 전투 QA wrapper exit 0. codec baseline은 기록만 유지하며 R9 B 소유다.
사용자가 핸드오프 rev2로 수리를 승인하여 같은 브랜치에 추가했다.
생산 수정은 `game_audio.gd::play_throw`의 피치 난수를 기존
`_core_match_feedback_randf_range(0.98, 1.02)`로 연결한 **한 줄**뿐이다.
동일 함수에 다른 전역 난수 호출은 없다. 허상 오디오·피치 변화는 유지했고,
QA 계측기나 투척 생산 코드의 카운트를 차감·변경하지 않았다.

오디오 수정 및 씰 커밋: `e5d30370e6c46fc6646d0f74641597c9ba6f59a3`.

### 실제 오디오 정·역 씰

`game_audio_throw_rng_smoke`는 실제 `GameAudio`와 `AudioStreamPlayer`에 생산
`ItemRewardFeedbackAudio.THROW_SOUND_PATH`를 연결한 뒤 `play_throw()`를 32회 호출한다.
첫 호출의 lazy randomize와 이후 warm 호출을 모두 포함한다. 매 호출마다 동일 seed의
전역 `randf()` continuation 16표본을 정확히 비교하고 첫 표본의 소비 위치도 계측한다.
생산 호출과 관측 사이에 await는 없다. 전역 RNG의 직접 state getter라고 주장하지 않는다.

| 상태 | 실제 재생 | 전역 표본 소비 | 16표본 동일 | presentation RNG 전진 | wrapper |
|---|---:|---:|---|---|---|
| 수정 후 32회 | 32/32 | 매회 0 | 매회 true | 매회 true | exit 0 / PASS=1 FAIL=0 |
| 한 줄을 전역 `randf_range`로 역복귀 | 32/32 | 매회 3 | 매회 false | 매회 false | exit 1 / PASS=0 FAIL=1 |
| 수정 복구 후 집중 9종 | 32/32 | 매회 0 | 매회 true | 매회 true | exit 0 / PASS=9 FAIL=0 |

피치 범위 0.98~1.02 및 표본 간 피치 변화도 통과했다. 실제 오디오 재생 종료는 기존
`ApplicationQuitCoordinator`의 drain으로 마감하여 새 씰의 자원·ObjectDB 종료 오류가 없다.
근거: [오디오 GREEN](qa/spectral_twin_rev2/audio_green.txt),
[오디오 역방향 RED](qa/spectral_twin_rev2/audio_reverse.txt),
[복구 후 집중 9종](qa/spectral_twin_rev2/focused_green.txt).

### A 전체 전투 경로 재수락

rev1의 실제 전투 QA와 저장 격리 seam을 그대로 사용했다. Vulkan / Forward Mobile,
창 1060×860, 중앙 플레이필드 760×750, scale=1, offset=(150,55).
`main.tscn` → 실제 퍽 합성 commit → 액티브 grant/use → 실체 1 + 허상 1 →
실제 공 충돌 → 결과 HUD를 다시 통과했다. QA 스크립트와 wrapper diff는 0이다.

| 구간 | 허상 global 표본 소비 | 실체 global 표본 소비 | 허상 / 실체 호출 |
|---|---:|---:|---:|
| 스폰 | **0** | **22** | 1 / 1 |
| 비행 trail | **0** | **23** | 24 / 23 |
| 충격 파열 | **0** | **418** | 1 / 1 |

`spectral_twin_throw_battle_visual_qa: ok` 및
`Spectral Twin isolated battle Vulkan QA passed. Godot exit=0` 확인.
[최종 battle_wrapper.txt](qa/spectral_twin_rev2/battle_wrapper.txt),
[전투 프레임·저장 SHA 로그](qa/spectral_twin_rev2/battle_full_path.txt).

| 직접 열어 확인한 rev2 캡처 | PNG SHA256 |
|---|---|
| [비행 중 두 투사체](qa/spectral_twin_rev2/01_flight.png) | `001961f399977603f2a56c2ead2469df4799176ddd389f206c6c18247b78682d` |
| [충격 입자](qa/spectral_twin_rev2/02_impact.png) | `5c3fe116b1b617cc49adeb08fe6489ecbfabe0d103d9b22d66fc74380f08e874` |
| [결과 HUD](qa/spectral_twin_rev2/03_result_hud.png) | `56fa71d0f6c85c703b829031539cb2d5e515a6ea6da81165d791aa88f9643001` |

실제 canonical plaza SHA256은 전후 모두
`326d306988902c5cc68254f849432f9da80161ccb92167ca05d5e5230ea114f6`,
lingpet는 전후 모두 `MISSING`이었다. 사용자 세이브 복사·복원은 하지 않았다.
첫 Vulkan 시도는 부팅 중 owner가 해제되어 캡처 전 중단되었고 wrapper가 exit 1로 판정했다.
해제 원인을 추정으로 확정하지 않으며 [중단 로그](qa/spectral_twin_rev2/battle_interrupted.txt)를 보존한다.
이후 동일 코드 재실행이 위 GREEN이다. 최종 실행에도 기존 unknown preset/module 및
일반 ObjectDB 종료 경고가 남아 있다. 이 결과는 그 무관한 경고나 전체 게임 종료 누수 수락을 뜻하지 않는다.

### rev2 게이트와 변경 범위

- C 재실행: R7 착지 `70341ddfd284e663ea26d7fda5e748bedbc047e8`의 별도 클린 트리
  `D:/codex_tmp/bosspong_spectral_twin_rev2_r7_70341dd`에서 route_serve·roster
  **PASS=2 FAIL=0, wrapper exit 0**. 아래 C 표에 착지 전후를 병기했다.
  [R7 재실행 로그](qa/spectral_twin_rev2/r7_post_landing.txt).
  테스트 전후 HEAD 동일·작업 트리 clean. 수리 파일을 후보 브랜치에 복사하거나 새로 수정하지 않았다.
- R7 검증 트리도 완전 체크아웃했다. 원본 및 `.import` SHA가 일치하는 캐시 2,648개를 씨딩했으며,
  UID가 바뀐 `power_smash` 캐시 1개는 불일치로 복사하지 않았다. 두 씰 실행에서 이 누락으로 인한
  오류는 발생하지 않았다. headless import는 실행하지 않았다.
  [R7 캐시 요약](qa/spectral_twin_rev2/r7_cache_summary.json).
- 집중 9종: 새 오디오, 저장 seam, 실제 몰로토프 draw, 허실쌍투, 몰로토프,
  selection startup, plaza store, lingpet restore, 기존 core feedback RNG를 포함한 online match.
  wrapper exit 0 / PASS=9 FAIL=0.
- [touched `.gd` 경고 2개](qa/spectral_twin_rev2/warnings.txt): wrapper exit 0.
- [headless load](qa/spectral_twin_rev2/headless_load.txt): graceful terminal + wrapper exit 0.
- 새 오디오 씰 CI/pre-push 동시 등재: **390/390, 차집합 0**. 전체 CI/nightly 실행 주장은 아니다.
- `git diff --check` 및 커밋 전 staged diff 검사 GREEN.
- 각 검증은 기존 `-AllowDuringPlay` wrapper를 사용했다. 태스크 로컬 실행 감독기가 실제
  PowerShell/console/GUI 자식의 BelowNormal을 계측·유지하고 caller 우선순위를 finally에서 복구했다.
  고유 로그를 사용했으며 사용자 editor/game은 종료하지 않았다.
- 본 트리 수정·통합·push 없음. 컷인·타 세션 투척 WIP 접촉 없음.
- rev2 코드 접촉: `godot/scripts/audio/game_audio.gd`, `godot/tests/game_audio_throw_rng_smoke.gd`
  및 `.uid`, `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1`.
  증거는 `docs/qa/spectral_twin_rev2/`, 보고서는 이 파일이다.

## rev1 이력 — 아래 RED는 수리 전 기록

아래 캡처·표·로그는 rev1 커밋 `30852ad3a` 시점의 기록이다. 현재 오디오/A 판정은 위 rev2가 대체하며,
C 표에는 R7 착지 전후 결과를 함께 기록한다. 이전 역방향 및 baseline 증거는 그대로 보존했다.

**A 저장 seam GREEN / 전체 경로 캡처 확보, 스폰 RNG 수락 RED. B GREEN. C 지정 R7 귀속 재현 완료.**
전체 전투 경로에서 실제 오디오의 전역 난수 소비를 추가로 발견했다.
핸드오프의 “검증 마감” 범위에 따라 오디오 수리까지 확대할지 사용자에게 별도 확인을 요청했으며,
이 보고 시점에는 오디오 생산 코드를 변경하지 않았다. 아래 RED를 포함하므로 전체 완결·GREEN은 아니다.

저장 seam·몰로토프 씰·CI 등록 커밋: `c70cbcb08ed0600569cd236fb1b38f5d53b095fa`.

## 작업 격리와 캐시

- 추적 파일 17,702개 전부 완전 체크아웃(`git ls-files -t`: H=17702, sparse 제외 없음).
  시작 시 추적 파일 diff 0.
- R7 형제 트리에서 `.import`와 원본 자산 SHA256이 일치하는 캐시를 씨딩:
  imports 2365 / compatible 2362 / copied artifacts 2601 / invalidated 0 / 275초.
- 남은 46개 아티팩트는 본 트리·R8 형제 트리의 원본 및 `.import` 일치 확인 후 추가 복사.
  선언된 import artifact 누락 0. 원본·런타임 WIP는 복사하지 않았다.
- 본 트리 편집, 본 트리 import, 사용자 Godot 종료, 통합, push 없음.
  컷인 및 타 세션 투척 WIP는 접촉·스테이징하지 않았다.

## A. QA 전용 저장 격리

기준 생산 코드에 `_default_plaza_save_path(owner)`와 `lingpet_save_store.set_save_path()`가
이미 존재한다. 생산 기본값을 다시 바꾸지 않고 `tests/support/battle_qa_save_isolation.gd`에
두 주입을 함께 수행하는 QA composition seam을 신설했다.

`main.tscn.instantiate()` → **tree 진입 전** `Isolation.install(owner, run_id)` →
`root.add_child(owner)` 순서다. production startup controller의 selection lifecycle만
QA subclass로 교체하며, 같은 실제 registry의 lingpet save store에도 경로를 주입한다.
`user://qa_isolated/<run_id>/plaza_save.cfg`, `.../lingpet_save.cfg`를 사용한다.
이미 tree에 들어간 owner 및 부적절한 run 디렉터리 이름은 거부한다.

`battle_qa_save_isolation_smoke`는 다음을 실행한다.

- 주입 전 Node 기본값 = `PlazaSaveStore.SAVE_PATH`, lingpet 기본값 = `LingpetSaveStore.SAVE_PATH`.
  기존 RefCounted 테스트 owner의 빈 경로도 그대로다.
- 격리 plaza 파일에 321골드를 기록한 뒤 실제 selection startup으로 0 초기화.
- 실제 lingpet ConfigFile 쓰기·읽기와 `BattleSceneUpdateCallbacks._save_lingpet_runtime` →
  실제 `LingpetSaveStore.save_runtime` → 휘발성 런 스냅샷 삭제 경로 실행.
- 전후 canonical 파일 SHA256/존재 여부 동일.
- 역방향: QA plaza 경로에 `.wrong`만 덧붙이면 실제 reset 대상이 어긋나
  `real selection startup must reset isolated plaza gold`로 RED. canonical 경로로 되돌리는
  위험한 mutation은 하지 않았다. 복구 후 GREEN.

| canonical 저장 파일 | 실행 전 | 실행 후 |
|---|---|---|
| `user://plaza_save.cfg` | `326d306988902c5cc68254f849432f9da80161ccb92167ca05d5e5230ea114f6` | 동일 |
| `user://lingpet_save.cfg` | 파일 없음 (`MISSING`) | 파일 없음 (`MISSING`) |

부재 파일에 임의 SHA를 붙이지 않았다. 세이브 복사·복원은 수행하지 않았다.
물리 디렉터리는 `C:/Users/woduq/AppData/Roaming/Godot/app_userdata/pingfighter/`이며,
보고서 작성 직전 PowerShell의 독립 SHA256/존재 확인도 위 값과 일치했다.

## A. 전체 전투 경로와 발견 사항

실제 `main.tscn`의 부팅·전투 초기화 후, 그 registry의 `RuntimePerkState.commit_perk_fusion`으로
미보유→허실쌍투 보유를 만들었다. 실제 `ActiveItemRuntime.grant_item_to_slot`과 `use_slot`을 거쳐
windup → production release → 실체 1 + 허상 1을 확인한다. 발동 롤만 기존 QA 키로 고정한다.

부메랑을 선택한 이유는 비행 파티클 경로에도 실제 전역 난수 소비가 있어 실체 양성 대조를
둘 수 있기 때문이다. 실제 owner/controller/renderer를 유지하고 QA가 60Hz throw update와
공의 충돌 위치를 제어한다. 가짜 전투 장면이나 별도 아이콘 그리기 패널은 사용하지 않는다.

Vulkan / Forward Mobile / NVIDIA RTX 5070. 창 1060×860, 생산 레이아웃 계산 결과 중앙
760×750, scale=1, offset=(150,55). 세 캡처는 기둥 HUD를 함께 포함한다.
창 1060×750의 초기 진단은 생산 상하 여백 때문에 scale=0.872였으므로 수락 자료에서 제외한다.

최종 캡처는 직접 열어 실체/허상 2발, 충돌 입자, 좌측 허실쌍투 아이콘을 확인했다.
아래 파일과 [프레임·SHA 원본 로그](qa/spectral_twin_rev1/battle_full_path.txt)를 함께 보존했다.
커밋한 텍스트 로그는 UTF-8 및 줄 끝 공백만 정규화했다. 실행 원본은 해당 워크트리의
`godot/.tmp/spectral_twin_rev1/`에 유지했다.

| 캡처 | PNG SHA256 |
|---|---|
| [비행](qa/spectral_twin_rev1/01_flight.png) | `12dba21790dd38830100af3d0a818dbbd2b206d52796a69f9f433cde87451ed0` |
| [충돌 프레임](qa/spectral_twin_rev1/02_impact.png) | `1a8921ca4fac2f0ed83627d0856ebbcfa8043e3ebe4e4924ecf2599206f444cf` |
| [결과 HUD](qa/spectral_twin_rev1/03_result_hud.png) | `5f43b3be9e93702a9a74172a20df1da6567ba6cfa2b5ce9f2f8f888d49a5efeb` |

현재 실측:

| 구간 | 허상 global 표본 소비 | 실체 global 표본 소비 | 실제 도달 |
|---|---:|---:|---|
| 스폰 | **3 (새 RED)** | 25 | 각 1회 |
| 비행 trail | 0 | 23 | 허상 24회 / 실체 23회 |
| 공 충돌 파열 | 0 | 418 | 각 1회, 투사체 제거 + 파열 입자 생성 |

스폰 차이는 `game_audio.play_throw()`의 전역 `randf_range(0.98, 1.02)`다.
기존 fake-audio 스모크의 `real=22 / clone=0`에 실제 오디오가 3표본을 추가한다.
표본 수는 전역 `randf()` continuation 위치이며 API 호출 수와 같다는 뜻은 아니다.
이 결함을 가리기 위해 실제 audio를 제거하거나 카운트를 차감하지 않았다.
기존 `game_audio._core_match_feedback_randf_range()`로 피치 호출 한 줄을 연결하는 수리가 가능하지만
이번 후보에는 적용하지 않았다. 허상 오디오를 삭제하거나 다른 투척/컷인 WIP를 가져오지도 않았다.

전체 게임 장기 플레이·다른 투척 전종의 실제 오디오까지 수락한 결과는 아니다.

## B. 몰로토프 실제 draw 정·역 씰

`active_item_throw_molotov_draw_rng_smoke`는 SubViewport 아래 실제 Node2D의 `_draw()`에서
생산 `_draw_molotov_flame()`을 허상/실체 각각 128회 호출한다. glow helper는 계측 뒤
반드시 `super`로 실제 CanvasItem draw를 수행한다. 사전 `ImpactFlareTextureCache.prewarm()`으로
draw 중 텍스처 생성을 피한다.

| 항목 | 허상 | 실체 |
|---|---:|---:|
| 화염 함수 호출 | 128 | 128 |
| glow draw | 777 | 777 |
| 실제 스파크 draw | 9 | 9 |
| presentation RNG state 전진 / seed 유지 | true / true | true / true |
| global continuation 불변 | true | true |
| clone RNG seed/state 불변 | true | true |

GDScript에는 전역 RNG 상태 getter가 없으므로 전역 상태를 직접 읽었다고 주장하지 않는다.
같은 seed에서 정확한 16개 `randi()` 후속 표본을 비교하며, production 호출과 관측 사이에
await나 다른 프레임 owner가 없다. clone RNG는 실제 seed/state 정수를 비교한다.

스파크 gate만 `_spark_rng.randf()` → `randf()`로 임시 복귀하면 실제 스파크는 계속 9회
그려지지만 양쪽 `global_continuation_unchanged=false`가 되고
`actual flame draw changed the global RNG continuation`으로 wrapper exit 1 / PASS=0 FAIL=1.
복구 후 A+B wrapper exit 0 / PASS=2 FAIL=0. 렌더러의 최종 diff는 0이다.

증거: [몰로토프 RED](qa/spectral_twin_rev1/molotov_reverse.txt),
[저장 경로 RED](qa/spectral_twin_rev1/save_path_reverse.txt),
[복구 GREEN](qa/spectral_twin_rev1/reverse_restored_green.txt),
[실제 저장 콜백 GREEN](qa/spectral_twin_rev1/save_callback_green.txt).

새 A/B 씰은 CI와 pre-push에 동시에 등록했다. 목록 389/389, 차집합 0.
전체 nightly를 실행했다는 뜻은 아니다.

## C. 지정 RED 귀속 및 인접 baseline

기준 생산 파일을 보존한 이 클린 체크아웃에서 지정 두 씰을 1회 실행했다.

| 씰 | wrapper 판정 | 실패 | 귀속 |
|---|---|---|---|
| `tower_ascent_route_serve_smoke` | RED | 자체 `ok`, CanvasItem 26 / texture 70 / mesh 8 / material 32 / shader 6 RID와 resources 152 종료 누수 | 지정 R7, 수리 안 함 |
| `lingpet_one_guardian_roster_smoke` | RED | guardian art tooltip 이름, overflow choice host prewarm, overflow active/passive skill icon prewarm 3단언 | 지정 R7, 수리 안 함 |
| `plaza_save_config_codec_smoke` | RED (rev1 기록 유지) | typed ConfigFile codec 보유, encode 위임, decode 위임 3단언 | rev2 지시로 **R9 B 이관**, 수리·추가 재실행 안 함 |
| `tower_ascent_route_serve_smoke` — R7 착지 후 | **GREEN** | 자체 `ok` + 정상 teardown, wrapper exit 0 | `70341ddfd` 클린 트리 재실행, R7 종결 확인 |
| `lingpet_one_guardian_roster_smoke` — R7 착지 후 | **GREEN** | `boot=true deferred=true production_host=1 icons=32/32`, `retired_fixture_requests=64`, 자체 `ok` | `70341ddfd` 클린 트리 재실행, R7 종결 확인 |

착지 후 두 행은 rev2에서 새로 실행한 결과다. 묶음 terminal은
`Smoke summary: PASS=2 FAIL=0 TOTAL=2` + `All Godot smoke tests passed.`이며 wrapper exit 0.
근거: [R7 착지 후 실제 실행](qa/spectral_twin_rev2/r7_post_landing.txt).

인접 8종 초기 wrapper는 PASS=7 FAIL=1(exit 1)이며 마지막 행의 plaza codec만 실패했다.
`battle_scene_selection_startup_lifecycle`, `plaza_save_store`, `lingpet_save_restore_applier`,
`active_item_throw_molotov`, `perk_fusion_spectral_twin_throw` 및 새 A/B 씰은 통과했다.
plaza store/codec/test는 `e992842dd`와 동일하므로 후보가 만든 회귀로 해석하지 않는다.
근거: [지정 R7 로그](qa/spectral_twin_rev1/r7_attribution.txt),
[인접 8종과 codec 실패](qa/spectral_twin_rev1/baseline_siblings.txt).

## 게이트

- [최종 집중 7종](qa/spectral_twin_rev1/focused_green.txt): wrapper exit 0,
  `Smoke summary: PASS=7 FAIL=0 TOTAL=7`, `All Godot smoke tests passed.`
  위 codec baseline RED를 수리하거나 실패 집계에서 지운 것은 아니다. 별도 8종 로그도 함께 보존한다.
- [touched GDScript 경고 스캔](qa/spectral_twin_rev1/warnings.txt): exit 0, 최종 4개 GREEN.
- [headless load](qa/spectral_twin_rev1/headless_load.txt): exit 0,
  graceful shutdown marker + `Godot headless load check passed.`
- A 실제 저장 콜백 확장 후: wrapper exit 0.
- `git diff --check`: GREEN.
- 실제 Vulkan 전투 QA의 오디오 RED는 terminal `ok`로 위장하지 않았다.
- 종료 누수의 verbose 결과는 미장착 상태로 프리웜된 `mythic_item_venom_mist_fx_host.gd`의
  unparented 호스트와 연관 텍스처를 지목했다. QA 종료에서 기존
  `mythic_item_runtime.tear_down_venom_mist_fx(true)`를 호출해 보유 자원을 해제한다.
  무관한 생산 VFX/teardown 파일은 수정하지 않았다.
  [정리 전 verbose RED](qa/spectral_twin_rev1/teardown_removed_diagnostic.txt)를 보존한다.
  마지막 실행은 `host_prewarmed=true, host_attached=false` → `host_prewarmed=false`이며
  CanvasItem/RID/리소스 종료 오류는 사라졌다. **일반 ObjectDB 종료 경고는 여전히 남았다.**
  따라서 프로덕션의 모든 종료 누수를 해결했다는 주장은 하지 않는다.
- [최종 Vulkan wrapper](qa/spectral_twin_rev1/battle_wrapper.txt): **exit 1**, 스폰 clone=3 RED.
  caller 및 실제 GUI child를 각각 BelowNormal로 검증·유지하고 caller 우선순위를 finally에서 복구한다.
  매 실행마다 PID/timestamp 고유 로그를 사용한다. 네이티브 종료코드 보존은 별도 exit 7 probe로도 확인했다.
- `_draw_molotov_flame` 본문의 `new/randomize/load` 호출 0.

## 재실행과 접촉 경로

`godot/`에서 repository wrapper를 사용한다. 실행 파일을 명시하면 검색 지연을 피할 수 있다.

```powershell
./tools/run_smoke_tests.ps1 -GodotExe <Godot_console.exe> -Tests @(
    'res://tests/battle_qa_save_isolation_smoke.gd',
    'res://tests/active_item_throw_molotov_draw_rng_smoke.gd'
)
./tools/run_spectral_twin_throw_battle_visual_qa.ps1 -GodotExe <Godot_console.exe>
```

두 번째 명령은 현재 미수리 오디오 RNG 회귀를 의도적으로 실패 판정한다.
검증 종료 후 별도 수리를 승인받으면 `play_throw` 독립 피치 RNG 배선, 해당 호출 정·역 씰,
이 실제 전투 QA 재실행으로 A의 수락을 닫아야 한다. codec baseline과 일반 ObjectDB 경고는 별도다.

후보의 코드/설정/보고 변경 경로:

```text
.github/workflows/godot-ci.yml
godot/tools/run_pre_push_checks.ps1
godot/tests/support/battle_qa_save_isolation.gd
godot/tests/support/battle_qa_save_isolation.gd.uid
godot/tests/battle_qa_save_isolation_smoke.gd
godot/tests/battle_qa_save_isolation_smoke.gd.uid
godot/tests/active_item_throw_molotov_draw_rng_smoke.gd
godot/tests/active_item_throw_molotov_draw_rng_smoke.gd.uid
godot/tests/spectral_twin_throw_battle_visual_qa.gd
godot/tests/spectral_twin_throw_battle_visual_qa.gd.uid
godot/tools/run_spectral_twin_throw_battle_visual_qa.ps1
docs/spectral_twin_rev1_verify_and_qa_seam_report.md
```

보존 증거 경로(`docs/qa/spectral_twin_rev1/`):

```text
01_flight.png
02_impact.png
03_result_hud.png
battle_full_path.txt
battle_wrapper.txt
focused_green.txt
baseline_siblings.txt
r7_attribution.txt
molotov_reverse.txt
save_path_reverse.txt
reverse_restored_green.txt
save_callback_green.txt
headless_load.txt
warnings.txt
teardown_removed_diagnostic.txt
cache_fill.json
```

별도 임시 mutation 접촉: `godot/scripts/items/active_item_throw_molotov_renderer.gd`.
역방향 증명 후 정확히 복구했으며 최종 생산 scripts/scenes diff는 0이다.
최종 브랜치 tip은 커밋 후 회신의 SHA로 식별한다. 통합·push는 하지 않는다.
