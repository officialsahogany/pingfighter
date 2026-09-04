# SE-C rev1 — C2 재화 연출 자원 해제 수리 보고

- 작업일: 2026-09-05, Asia/Seoul.
- 기준: `8217a8ea614396c3cb556c75ab3eae198a83ab26`.
- 기존 워크트리: `D:\codex_tmp\bosspong_sec_1c5b146`.
- 브랜치: `codex/sec-dialogue-channel-20260905`. 격리 후보 tip은 이 보고서를 포함하는 수리 커밋이며 최종 응답에 SHA를 기재한다.
- 본 트리 편집·통합·푸시·히스토리 재작성 없음. 기존 자산 변경 표시 156건은 작업 대상 및 스테이징에서 제외했다.
- 아래 판정은 이번 실행의 실제 래퍼 종료 결과다. 과거 “13/13” 보고는 사용하지 않았다.

## 1. 진단과 수정 범위

기존 코드의 단독·3종·verbose 초기 실행은 GREEN이었으나, 단독 반복 실행의 두 번째 시도에서 반송과 같은 `ok → ObjectDB/resources 누수 → wrapper FAIL`을 재현했다. 종료 타이밍에 따라 달라지는 결함이다.

반송 지시문의 원인 추정은 두 부분으로 나눠야 한다.

1. **트리 이탈 후 호스트 재사용:** 기존 `_exit_tree() → stop()`은 자식과 WAV/머티리얼 참조를 유지하고 `_prepared=true`로 남겼다. 호스트를 트리에서 분리해 보관하는 경우 해제가 없었다. 이번에 `release()`를 추가하여 이 수명주기를 닫았다.
2. **기존 스모크의 종료 누수:** 기존 런 종료는 이미 CanvasLayer에 `queue_free()`를 호출하여 자식도 재귀 해제했다. 따라서 “네 호스트가 해제되지 않았다”는 결론은 해당 코드와 로그만으로 성립하지 않는다. 기존 테스트는 한 호스트에서 실제 오디오 재생 네 번 후 몇 번의 headless 프레임만 기다리고 종료했다. WAV 참조 4개와 playback 4개는 그 네 번의 재생에 대응한다. `stop()`은 player의 playback 목록을 비우지만, AudioServer의 playback/bus 기록 해제는 믹싱 및 후속 main-thread 갱신에 걸쳐 완료된다. 프레임 수만으로 이 실시간 경계를 보장할 수 없었다. [Godot 4.6.2 player 내부 구현](https://github.com/godotengine/godot/blob/4.6.2-stable/scene/audio/audio_stream_player_internal.cpp#L253), [AudioServer 해제 구현](https://github.com/godotengine/godot/blob/4.6.2-stable/servers/audio/audio_server.cpp#L664).

중복 action은 기존에도 재생을 거부했고, 직접 `play_change()`를 연속 호출하면 기존 `stop()`이 이전 playback을 중단한다. `_process()`의 유한 수명 종료도 `stop()`으로 들어간다. 이 경로를 별도 누적 누수로 단정하거나 재생 기능을 삭제하지 않았다. 실제 playback의 weak reference를 추적하여 교체된 재생, 명시적 stop, 유한 수명 종료, 런 종료에서 모두 반환되는 것을 확인했다.

스모크 종료는 추적한 실제 playback이 해제될 때까지 process frame을 진행한다. 대기는 최대 1초이고 끝까지 참조가 남으면 실패한다. production 코드에 sleep, drain loop, AudioServer 전역 변경을 넣지 않았다. 기존 `character_select_audio_controller_smoke.gd`의 오디오 믹서 drain과 `application_quit_coordinator.gd`의 graceful shutdown이 같은 비동기 해제 경계를 다루고 있다.

최종 누수 판정은 **엔진 종료 로그와 래퍼 종료 코드**다. 기존 래퍼의 `expect-zero-object-leaks` opt-in을 해당 스모크에 적용하여 ObjectDB 경고만 있는 경우도 실패하게 했다. 래퍼나 오류 분류기는 수정하지 않았다. 기존 씰에는 누수 0을 자칭하는 카운터를 추가하지 않았다.

## 2. production owner와 해제 diff

진입/복원 prewarm → flow state의 호스트 생성 → committed action의 `play_change()` 호출은 유지했다. modal close·node leave의 `stop()`은 여전히 warmed resource를 재사용한다. 런 종료 및 reset의 flow release와 호스트 `_exit_tree()`는 새 `release()`를 호출한다.

`tower_scripted_event_currency_fx_host.gd`:

```diff
-func _exit_tree() -> void:
+func release() -> void:
     stop()
+    if is_instance_valid(_audio):
+        _audio.stream = null
+        remove_child(_audio)
+        _audio.queue_free()
+    _audio = null
+    if is_instance_valid(_shared):
+        remove_child(_shared)
+        _shared.queue_free()
+    _shared = null
+    _additive = null
+    _aura = null
+    _burst = null
+    _prepared = false
+
+func _exit_tree() -> void:
+    release()
```

`tower_ascent_flow_state.gd::_release_scripted_event_currency_fx()`:

```diff
-    _stop_scripted_event_currency_fx()
+    if is_instance_valid(_scripted_event_currency_host):
+        _scripted_event_currency_host.release()
```

나머지 연결 해제, CanvasLayer queue_free, flow 참조 null 처리는 유지했다. WAV는 공유 캐시의 loop 설정을 변경하지 않으며 해제 때 player의 stream 참조만 끊는다. 머티리얼 참조도 해제한다. 자식을 먼저 분리하므로 같은 프레임에 prepare를 다시 호출해도 이전 자식이 새 자식과 함께 붙어 있지 않다.

## 3. 기존 실패 재현 원문

`baseline_repeat_2.log` (2026-09-05 06:11:16 KST):
```text
Verified validation priority: BelowNormal
Godot: C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe
Project: D:\codex_tmp\bosspong_sec_1c5b146\godot
Smoke count: 1
Per-test timeout: 300s

==> res://tests/tower_scripted_event_currency_fx_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

tower_scripted_event_currency_fx_seal: schema_red=2 production_entry=1 production_caller=1 spend=1 gain=1 audio_one_shot=1 modal_cleanup=1 node_cleanup=1 run_release=1 prewarm_resource_identity=1 first_play_prepare_delta=0 duplicate_red=1 removed_channel_red=1 zero_delta_red=1 transient_snapshot=1
tower_scripted_event_currency_fx_smoke: ok
WARNING: ObjectDB instances leaked at exit (run with --verbose for details).
   at: cleanup (core/object/object.cpp:2641)
ERROR: 1 resources still in use at exit (run with --verbose for details).
   at: clear (core/io/resource.cpp:810)

FAILED: res://tests/tower_scripted_event_currency_fx_smoke.gd
  res://tests/tower_scripted_event_currency_fx_smoke.gd emitted a Godot error despite exit code 0

Smoke summary: PASS=0 FAIL=1 TOTAL=1
Failed smoke tests:
  - res://tests/tower_scripted_event_currency_fx_smoke.gd: res://tests/tower_scripted_event_currency_fx_smoke.gd emitted a Godot error despite exit code 0
Restored validation priority: Normal
powershell.exe : Godot smoke suite failed: 1 of 1 tests failed
At line:2 char:116
+ ... tempt.log"; & powershell -NoProfile -ExecutionPolicy Bypass -File '.g ...
+                 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    + CategoryInfo          : NotSpecified: (Godot smoke sui... 1 tests failed:String) [], RemoteException
    + FullyQualifiedErrorId : NativeCommandError

At D:\codex_tmp\bosspong_sec_1c5b146\godot\tools\run_smoke_tests.ps1:236 char:5
+     throw ("Godot smoke suite failed: {0} of {1} tests failed" -f `
+     ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    + CategoryInfo          : OperationStopped: (Godot smoke sui... 1 tests failed:String) [], RuntimeException
    + FullyQualifiedErrorId : Godot smoke suite failed: 1 of 1 tests failed

EXITCODE=1
```

## 4. 단독 GREEN 원문

`run_smoke_tests.ps1 -Tests @('res://tests/tower_scripted_event_currency_fx_smoke.gd')`.

해제 역방향 패치를 원복한 뒤 실행한 결과다:
```text
Verified validation priority: BelowNormal
Godot: C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe
Project: D:\codex_tmp\bosspong_sec_1c5b146\godot
Smoke count: 1
Per-test timeout: 300s

==> res://tests/tower_scripted_event_currency_fx_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

currency_fx_lifecycle: replacement, stop-replay, finite-expiry, release-prepare, exit-tree-prepare exercised
tower_scripted_event_currency_fx_seal: schema_red=2 production_entry=1 production_caller=1 spend=1 gain=1 audio_one_shot=1 modal_cleanup=1 node_cleanup=1 run_release=1 prewarm_resource_identity=1 first_play_prepare_delta=0 duplicate_red=1 removed_channel_red=1 zero_delta_red=1 transient_snapshot=1
tower_scripted_event_currency_fx_smoke: ok

Smoke summary: PASS=1 FAIL=0 TOTAL=1
All Godot smoke tests passed.
Restored validation priority: Normal
EXITCODE=0
```

## 5. 3종 GREEN 원문과 C1 회귀 확인

같은 래퍼 한 번에 다음 세 경로를 전달했다. 래퍼는 원래 구현대로 각 스모크를 차례로 실행한다. 단독/verbose/광장/로드 검증 작업은 별도 프로세스로 병행했다.

- `res://tests/tower_scripted_event_dialogue_line_smoke.gd`
- `res://tests/tower_scripted_event_currency_fx_smoke.gd`
- `res://tests/tower_ascent_scripted_event_smoke.gd`

```text
Verified validation priority: BelowNormal
Godot: C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe
Project: D:\codex_tmp\bosspong_sec_1c5b146\godot
Smoke count: 3
Per-test timeout: 300s

==> res://tests/tower_scripted_event_dialogue_line_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

tower_scripted_event_dialogue_line_seal: mixed=6 schema_red=5 speaker_switch=1 empty_nameplate=1 monologue=1 pose_carry=1 pose_switch=1 snapshot_equivalence=1 qna_descriptor=1 legacy_activation=1 cps=30 long_name_shrink=1 reentry_fields=31 scripted_pairs=2
tower_scripted_event_dialogue_line_smoke: ok

==> res://tests/tower_scripted_event_currency_fx_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

currency_fx_lifecycle: replacement, stop-replay, finite-expiry, release-prepare, exit-tree-prepare exercised
tower_scripted_event_currency_fx_seal: schema_red=2 production_entry=1 production_caller=1 spend=1 gain=1 audio_one_shot=1 modal_cleanup=1 node_cleanup=1 run_release=1 prewarm_resource_identity=1 first_play_prepare_delta=0 duplicate_red=1 removed_channel_red=1 zero_delta_red=1 transient_snapshot=1
tower_scripted_event_currency_fx_smoke: ok

==> res://tests/tower_ascent_scripted_event_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

tower_scripted_event_second_descriptor: descriptors=2 modal_allowlist_entries=1 renderer_dispatch_entries=1 reentry_state_fields=1 reentry_history_fields=1 dummy_source_mentions=0
tower_scripted_event_seal: legs=17 schema_red=3 action_prefix=1 payload_roundtrip=1 free_cost_empty=1 condition_open=1 condition_block=1 second_descriptor=1 intro_lines=6 typing_skip=1 typing_advance=1 q2_branches=2 context_variants=3 converged_combinations=8 mark_accept=1 mark_decline=1 margin_marked=0,2,4,12 margin_default=1,2,3,7 duplicate_red=1 completed_revisit=1 snapshot_roundtrip=1 gameplay_rng_unchanged=1 differential_context_seeds=1 locales=7
tower_ascent_scripted_event_smoke: ok

Smoke summary: PASS=3 FAIL=0 TOTAL=3
All Godot smoke tests passed.
Restored validation priority: Normal
EXITCODE=0
```

`modal_allowlist_entries=1`, `renderer_dispatch_entries=1`, `reentry_state_fields=1` 유지. C1 테스트 두 파일과 C3 저작 문서, 대사 데이터는 수정하지 않았다.

## 6. verbose 종료부 원문

동일 Godot 4.6.2에 `--headless --verbose --path <project> --log-file <PID/timestamp 고유 파일> -s res://tests/tower_scripted_event_currency_fx_smoke.gd`를 전달했다.
다음은 `green_verbose.log` 종료부이며 전체 로그를 대상으로 문자열을 집계했다.

```text
Loading resource: res://.godot/imported/npc_dialogue_panel_imagegen_v1.png-1ca15ae236f9b2ab9245ef723ebdcfe5.bptc.ctex
Loading resource: res://assets/ui/npc_dialogue_chrome/npc_dialogue_nameplate_imagegen_v1.png
Loading resource: res://.godot/imported/npc_dialogue_nameplate_imagegen_v1.png-6df3167e7f712ba7a9c7111c318941ce.bptc.ctex
Loading resource: res://assets/ui/npc_dialogue_chrome/npc_dialogue_advance_marker_imagegen_v1.png
Loading resource: res://.godot/imported/npc_dialogue_advance_marker_imagegen_v1.png-6dcf63fabbeda48dab6a7c9a598bce8f.bptc.ctex
Loading resource: res://assets/sounds/trade.wav
Loading resource: res://.godot/imported/trade.wav-09a51e3b15ad9161c27d37d6e12fb169.sample
currency_fx_lifecycle: replacement, stop-replay, finite-expiry, release-prepare, exit-tree-prepare exercised
tower_scripted_event_currency_fx_seal: schema_red=2 production_entry=1 production_caller=1 spend=1 gain=1 audio_one_shot=1 modal_cleanup=1 node_cleanup=1 run_release=1 prewarm_resource_identity=1 first_play_prepare_delta=0 duplicate_red=1 removed_channel_red=1 zero_delta_red=1 transient_snapshot=1
tower_scripted_event_currency_fx_smoke: ok
XR: Clearing primary interface
XR: Removed interface "Native mobile"
XR: Removed interface "OpenXR"
Restored validation priority: Normal
EXITCODE=0
```

| 엔진 로그 검색 문자열 | 실제 일치 수 |
|---|---:|
| `Orphan StringName: SFX` | 0 |
| `Leaked instance:` | 0 |
| `Resource still in use:` | 0 |
| `ObjectDB instances leaked` | 0 |
| `resources still in use` | 0 |

이 표는 엔진 출력 검색 결과이며 스모크가 출력한 누수 카운터가 아니다. 전체 원문 경로와 SHA-256은 아래에 있다.

## 7. 해제 누락 역방향 RED 원문

production `release()`에서 **`_audio.queue_free()`와 `_shared.queue_free()` 두 호출만** 임시 주석으로 바꿨다. `remove_child()`, stream=null, 참조 null, 모든 재생/검사와 drain은 유지했다. 스모크 파일과 래퍼는 바꾸지 않았다.

모든 스모크 단언 및 `ok`가 그대로 통과했지만, 실제 detached node/resource가 남아 **엔진 코드 0에도 래퍼는 실패**했다. 이는 drain이나 씰이 누수를 숨기지 않는 반증이다.

```text
Verified validation priority: BelowNormal
Godot: C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe
Project: D:\codex_tmp\bosspong_sec_1c5b146\godot
Smoke count: 1
Per-test timeout: 300s

==> res://tests/tower_scripted_event_currency_fx_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

currency_fx_lifecycle: replacement, stop-replay, finite-expiry, release-prepare, exit-tree-prepare exercised
tower_scripted_event_currency_fx_seal: schema_red=2 production_entry=1 production_caller=1 spend=1 gain=1 audio_one_shot=1 modal_cleanup=1 node_cleanup=1 run_release=1 prewarm_resource_identity=1 first_play_prepare_delta=0 duplicate_red=1 removed_channel_red=1 zero_delta_red=1 transient_snapshot=1
tower_scripted_event_currency_fx_smoke: ok
WARNING: 6 RIDs of type "CanvasItem" were leaked.
   at: _free_rids (servers/rendering/renderer_canvas_cull.cpp:2692)
ERROR: 1 RID allocations of type 'PN13RendererDummy14TextureStorage12DummyTextureE' were leaked at exit.
ERROR: 3 RID allocations of type 'N13RendererDummy9DummyMeshE' were leaked at exit.
ERROR: 8 RID allocations of type 'N13RendererDummy15MaterialStorage13DummyMaterialE' were leaked at exit.
ERROR: 3 RID allocations of type 'N13RendererDummy15MaterialStorage11DummyShaderE' were leaked at exit.
WARNING: ObjectDB instances leaked at exit (run with --verbose for details).
   at: cleanup (core/object/object.cpp:2641)
ERROR: 2 resources still in use at exit (run with --verbose for details).
   at: clear (core/io/resource.cpp:810)

FAILED: res://tests/tower_scripted_event_currency_fx_smoke.gd
  res://tests/tower_scripted_event_currency_fx_smoke.gd emitted a Godot error despite exit code 0

Smoke summary: PASS=0 FAIL=1 TOTAL=1
Failed smoke tests:
  - res://tests/tower_scripted_event_currency_fx_smoke.gd: res://tests/tower_scripted_event_currency_fx_smoke.gd emitted a Godot error despite exit code 0
Restored validation priority: Normal
powershell.exe : Godot smoke suite failed: 1 of 1 tests failed
At line:2 char:58
+ ... lease.log'; & powershell -NoProfile -ExecutionPolicy Bypass -File '.g ...
+                 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    + CategoryInfo          : NotSpecified: (Godot smoke sui... 1 tests failed:String) [], RemoteException
    + FullyQualifiedErrorId : NativeCommandError

At D:\codex_tmp\bosspong_sec_1c5b146\godot\tools\run_smoke_tests.ps1:236 char:5
+     throw ("Godot smoke suite failed: {0} of {1} tests failed" -f `
+     ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    + CategoryInfo          : OperationStopped: (Godot smoke sui... 1 tests failed:String) [], RuntimeException
    + FullyQualifiedErrorId : Godot smoke suite failed: 1 of 1 tests failed

EXITCODE=1
```

별도의 같은 역방향 `--verbose` 실행에서 확인한 실제 누수 객체 일부:
```text
Leaked instance: AudioStreamPlayer:132305127176 - Node path:
Leaked instance: AudioStreamPlayerInternal:132321904393
Leaked instance: AudioStreamPlayer:129637550021 - Node path:
Leaked instance: AudioStreamPlayerInternal:129654327238
Leaked instance: AudioStreamPlayer:131919251421 - Node path:
Leaked instance: AudioStreamPlayerInternal:131936028639
Resource still in use: res://scripts/plaza/plaza_coin_trade_fx_state.gd (GDScript)
Resource still in use: res://scripts/plaza/plaza_coin_trade_fx_runtime_host.gd (GDScript)
Orphan StringName: SFX (static: 0, total: 3)
EXITCODE=0
```

원래 `queue_free()` 두 호출은 apply_patch로 즉시 복원했다. 이후 단독·3종·verbose GREEN을 다시 확보했다. checkout/stash/reset은 사용하지 않았다.

## 8. prepare 왕복과 playback 검증

기존 production flow가 만든 실제 호스트로 다음을 수행했다.

- 모달 close 없이 연속 네 번 재생하고 prepare를 반복 호출: warmed 자식은 두 개 유지. 마지막 활성 playback을 제외한 이전 실제 playback weak reference의 소멸을 기다려 확인.
- 명시적 stop 후 재생: 리소스 재사용과 실제 playback 반환 확인.
- `_process(0.7)` 유한 수명 종료: 실제 playback 반환 확인.
- 재생 중 `release() → release() → prepare()`: stream=null, 자식 분리, 가드 초기화, 같은 프레임 새 자식 한 쌍 생성과 새 instance ID 확인.
- 재생 중 parent.remove_child(host)로 production `_exit_tree()` 호출 후 재부착 → prepare: 동일 왕복 확인.
- 재생 중 `_finish_vertical_slice()`: flow가 참조를 버리기 전에 실제 호스트의 자식 참조를 끊고, CanvasLayer와 호스트를 해제. 마지막 playback도 종료 전 반환 확인.

이 경로들은 새 smoke 파일 없이 기존 `tower_scripted_event_currency_fx_smoke.gd`에 들어 있다. 기존 schema/action/음수 레그와 prewarm identity 검사는 유지했다.

## 9. 광장 GREEN 원문

광장 production 파일과 기존 테스트는 diff 0이다.
```text
Verified validation priority: BelowNormal
Godot: C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe
Project: D:\codex_tmp\bosspong_sec_1c5b146\godot
Smoke count: 2
Per-test timeout: 300s

==> res://tests/plaza_coin_trade_fx_runtime_host_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

plaza_coin_trade_fx_runtime_host_smoke: ok

==> res://tests/plaza_coin_trade_fx_state_smoke.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

plaza_coin_trade_fx_state_smoke: ok

Smoke summary: PASS=2 FAIL=0 TOTAL=2
All Godot smoke tests passed.
Restored validation priority: Normal
EXITCODE=0
```

## 10. 표준 게이트와 락스텝

접촉한 세 GDScript 파일 대상 워닝 스캔:
```text
Verified validation priority: BelowNormal
Godot: C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe
Project: D:\codex_tmp\bosspong_sec_1c5b146\godot
Warning scan: res://tools/gd_warning_scan.gd
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

gd_warning_scan: scanning 3 scripts
gd_warning_scan: checked 0/3
gd_warning_scan: checked 3/3
gd_warning_scan: done

Godot warning scan passed with no GDScript warnings.
Restored validation priority: Normal
EXITCODE=0
```

헤드리스 로드:
```text
Verified validation priority: BelowNormal
Godot: C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe
Project: D:\codex_tmp\bosspong_sec_1c5b146\godot
Headless load check
Godot Engine v4.6.2.stable.official.71f334935 - https://godotengine.org

[ApplicationQuitCoordinator] graceful headless shutdown complete

Godot headless load check passed.
Restored validation priority: Normal
EXITCODE=0
```

`git diff --check` 종료 코드 0. C1/C3·광장·CI/pre-push·smoke wrapper·오류 분류기 경로의 기준 tip 대비 diff 종료 코드 0.

| 직접 측정 시점 | CI 항목/고유 항목 | pre-push 항목/고유 항목 | 목록 차이 |
|---|---:|---:|---:|
| 착수, 코드 수정 전 | 381 / 381 | 381 / 381 | 0 |
| 수리 및 검증 후, 커밋 준비 시점 | 381 / 381 | 381 / 381 | 0 |

새 smoke 파일 및 목록 변경 없음. 381개 전체 스모크를 실행했다는 뜻은 아니다. 이번에 검증한 고유 스모크는 위에 이름과 결과가 제시된 5종이다.

검증은 기존 wrappers의 `-AllowDuringPlay` 선언을 유지했다. 작업용 launcher가 BelowNormal을 설정·확인하고 finally에서 원래 priority로 복원했다. 각 엔진 로그는 PID/timestamp로 고유했다. 사용자 에디터 및 게임을 종료하지 않았고 headless import를 실행하지 않았다.

## 11. 상태 구분

- **수정 완료:** C2 명시적 자원 해제, 런 종료/reset 연결, detached host exit/reprepare 안전성, 엔진 출력 기반 누수 게이트, 실제 playback 반환 검증.
- **보류 유지:** 기존 초상 중복 건. 이번에 새로 확인한 범위 밖 결함은 없다.
- **차단:** 없음.
- **미검증:** nightly 전체 스모크 및 전체 게임 플레이. 이번 rev의 실창 재촬영은 지시문에서 면제되어 수행하지 않았다. 승인된 C1 캡처를 새 검증처럼 주장하지 않는다.
- **적용 상태:** 지정 격리 브랜치에만 수리 커밋. 본 트리 통합·push는 하지 않았다.

## 12. 전체 로컬 로그 위치 및 무결성

모든 로그는 기존 워크트리의 `godot/.godot/codex_logs/sec_rev1/` 아래에 있다. 위 보고서에 판정 원문을 포함했고, 전체 verbose 자원 로딩 로그는 아래 파일에 보존했다.

| 파일 | SHA-256 |
|---|---|
| `green_three.log` | `6E36443D174AB068CEF43318BEF0DF73A883FC93416FF082C779794BD842AFFC` |
| `green_single.log` | `D6A7877A9E6FA6B3C700229EDAF2FBD79C7DA84D1B44616B2868F2BAA47DF3A6` |
| `green_load.log` | `305490984866742051B7D6F871F0C4DB47F0811F571C34C2F43CF9F33C9F05E2` |
| `reverse_release_verbose.log` | `B66ED4270647CCC8E850F2C9C9533D13B45C20C91BB631472170B468718CAA6D` |
| `green_plaza.log` | `CD3FA80C7A85DBB4B932B8EA37088DC78A169AFCDA0ECFD98C543E5277DA035B` |
| `baseline_repeat_2.log` | `6E28E434E131B9E0B7F1C4EEC83834973334F8595CF4EF4DDAFC913AD17C39DB` |
| `reverse_release.log` | `1218A3C723A6F024EADAFB87A3DF5E62D3ED376824D29E8333ED3ED377C07628` |
| `warning.log` | `20172C050ECCEF51C317FC288E1CEFE4610BB179E84DBAFC2877E98C87FDE5EE` |
| `green_verbose.log` | `A13014C91C227A38B909866C729013C41321DC90399397AD32AAE266B588C02A` |
