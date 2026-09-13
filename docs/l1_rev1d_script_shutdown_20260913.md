# L1 rev1-d: script SceneTree 종료 회수

부모 `f256660ca33cee686969fb8ce42730694f8c3fb8` 위의 격리 후보다.
브랜치는 `codex/l1-rev1d-script-shutdown-20260913`, 트리는
`C:/codex_tmp/bosspong_l1_rev1_6da66f10`이다. 본 트리는 읽기만 했으며
merge/push하지 않았다. 기존 풀 에셋 fixture와 import cache를 재사용했다.
착지 상태는 `review_pending`이다.

## 변경과 소유자

`scripts/core/loading_script_scene_tree.gd`가 로딩을 사용하는 `--script`
SceneTree의 종료 경계를 맡는다. root Window의 `close_requested`,
`Window.NOTIFICATION_WM_CLOSE_REQUEST`, `_finalize()`에서 기존 커서의
`begin_shutdown()`과 로더의 `finish_loading_harvest()`를 호출한다.
반복 호출은 기존 소유자의 멱등 회수 경로를 사용한다. 이 base의
`_initialize`/`_finalize`를 재정의하는 소비자는 반드시 `super`를 호출해야 한다.
이번에 적용한 소비자는 monkey smoke와 전용 프로브이며 모든 SceneTree
스크립트에 자동 적용된다고 주장하지 않는다.

Godot 4.6.2의 [SceneTree 구현](https://raw.githubusercontent.com/godotengine/godot/4.6.2-stable/scene/main/scene_tree.cpp)은
MainLoop 초기화를 root의 tree 진입 전에, MainLoop 최종화를 root 삭제 후에
호출한다. 따라서 `_finalize()`는 scene/root를 참조하지 않고 정적 작업 소유자만
회수한다. native 창 닫기는 root Window를 통해 전달되므로 그 signal도 연결한다.

`project_resource_loader._finish_active_threaded_resource_harvest()`는 path가
빈 문자열이어도 시작된 native Thread를 join한다. 실패가 request 메타데이터를
먼저 지워도 Thread를 놓치지 않는다. join 여부의 기준은 `is_started()`이며,
이미 실행을 마친 Thread도 join 전에는 started 상태라는
[Thread 계약](https://docs.godotengine.org/en/4.6/classes/class_thread.html)을 따른다.
빈 path로 반환된 리소스는 빈 키에 캐시하지 않는다. 정상 loading-frame의
비차단 폴링과 GRT-005의 terminal-get 소유권은 변경하지 않았다.

동기 monkey smoke는 첫 facade 접근 전에 `quit(1)`을 예약한다. `_init()`의
런타임 오류가 이후 quit 호출을 건너뛰어도 종료/최종화가 실행된다. 정상 검증을
끝내면 exit 0으로 바꾸고, `_expect` 실패가 있었으면 ok를 출력하지 않는다.
일반 비동기 SceneTree에 이 동기 smoke의 조기 quit 정책을 적용하지 않는다.

## 5초 씰과 역방향

원본 증거는 `D:/tmp/l1_rev1d_20260913/` 아래 각 행의 폴더에 있다.
`receipt.json`, stdout/stderr, PID/시각 고유 Godot log를 보존한다. 래퍼는
프로세스 **기동 직전부터 종료 관측까지**를 잰다. rev1-c의 quit 요청 이후
측정과 다르다. 5초 watchdog이 발동하면 이 래퍼가 만든 child와 그 자식만
종료하며 반드시 RED다. AllowDuringPlay/BelowNormal 및 별도 APPDATA를 쓴다.
사용자의 에디터와 F5 게임은 유지했다.

| 증거 폴더 / 경로 | 전체 ms | engine / wrapper exit | 판정 |
| --- | ---: | --- | --- |
| `seal_monkey`: 요청한 monkey smoke | 3493.727 | 0 / 0 | ok 및 finalizer, GREEN |
| `seal_monkey_error`: 같은 smoke의 facade 속성 오류 | 1897.238 | 1 / 0 | 예상 오류 후 finalizer, GREEN |
| `seal_monkey_error_reverse`: 조기 실패 quit와 새 훅 해제 | 5181.542 | 강제 종료 / 1 | 5초 watchdog, 의도한 RED |
| `seal_native`: autoload 없는 native 수거 후 quit | 2283.689 | 0 / 0 | native 회수, GREEN |
| `seal_native_reverse`: 새 SceneTree 훅만 해제 | 2263.145 | 0 / 1 | 미회수 Thread와 wait_to_finish 경고, 의도한 RED |
| `seal_orphan`: 시작된 native Thread의 path 메타데이터 삭제 | 2372.797 | 0 / 0 | native 회수, GREEN |
| `probe_error_on`: native 수거 시작 후 스크립트 속성 오류 | 3454.608 | 1 / 0 | 예상 오류 후 native 회수, GREEN |
| `probe_wm_on`: WM_CLOSE_REQUEST | 1984.253 | 0 / 0 | native 회수, GREEN |
| `probe_root_close_on`: root close signal | 1942.780 | 0 / 0 | native 회수, GREEN |

native 프로브는 root가 tree에 진입하기 전에 ApplicationQuitCoordinator를
제거한다. 그러므로 rev1-c autoload의 `_exit_tree()`가 대신 회수해서 생기는
가짜 GREEN이 아니다. 실제 ResourceLoader threaded request와 로더의 native
harvest Thread를 시작하고 `autoload_absent=true`를 확인한다. 최종화 뒤
`pool=0 worker_retained=false`를 요구한다. 역방향 native는 종료 시간이 짧아도
`worker_retained=true` 및 Thread 경고 때문에 RED다.

오류 주입은 존재하지 않는 `tree_source_image` 속성 접근 1건이다. 래퍼는
주입 마커와 해당 오류가 모두 있어야 예상 오류로 인정한다. 다른 serious/import
오류는 실패다. 정상 성공에는 smoke ok와 최종화 마커를 모두 요구하며,
stale prewarm, wait_to_finish, static-string/RID 누수 경고도 실패로 분류한다.

## 보존한 반례와 한계

- 변경 전 rev1-c의 동일 격리 monkey 명령은 이미 2743.546 ms / exit 0이었다
  (`monkey_before`). 본 트리와 후보 smoke의 facade API가 서로 다르다.
  본 트리는 `is_tree_source_image_loaded()` 등의 facade를 호출하고, 이 후보는
  기존 직접 속성을 검사한다. 본 트리 WIP를 복사하거나 facade 변경을 섞지 않았다.
  사용자가 보고한 **60초 및 static string → Thread → RID 출력 순서 자체의
  동일 재현/해결은 미확인**이다. 합성 오류와 native 회수 반증을 구분한다.
- 중간 ON 시행 `probe_native_on` 5018.574 ms, `probe_native_final` 5028.143 ms,
  `monkey_final` 5024.015 ms는 5초 watchdog RED였다. 두 native 로그에는
  native 시작 마커가 없고, 계측을 추가한 `probe_native_final`에는
  `_initialize` 진입 마커도 없다. monkey는 ok 이후 최종화 마커가 없다.
  정확한 지연 원인은 확정하지 못했으며 회수 작업의 성능으로 치환하지 않는다.
  `probe_native_reverse` 5025.387 ms도 초기화/작업 시작 증거가 없어 유효한
  native 회수 역방향으로 세지 않는다.
- 위 반례를 삭제하거나 성공 수치에 섞지 않았다. 본 세션에서 다른 Godot 검증도
  관측했으나 경쟁이 원인이라는 인과 증거는 없다. 다른 검증 프로세스가 끝난 뒤
  직렬 실행한 `seal_*` 결과는 표와 같다. **최종 요청 명령은 5초 이내이나,
  모든 환경/시행의 전체 기동 시간 max가 5초 이내라고 선언하지 않는다.**
- 이전 중간 정상 확인 `monkey_after01` 2558.762 ms / `native_after01`
  1858.935 ms도 원본 그대로 남겼다.
- ObjectDB 경고는 변경 전/후 monkey smoke 및 오류 주입에서 남는다. native
  최소 프로브에서는 이 경고가 없다. 이 차이만으로 monkey 객체 중 정확한 누수
  소유자를 확정하지 않는다. 기존 [ObjectDB/Guardian Spring 별건](l1_shutdown_incidents_20260913.md)의
  해결이나 rev1-b 실판 Watch 33ms 수락을 주장하지 않는다.

## 필수 검증

- 집중 smoke: `PASS=3 FAIL=0 TOTAL=3`, wrapper exit 0.
  monkey event, resource loader import preference, loading texture cursor.
  각 ok와 전체 terminal을 확인했다 (`focused_smokes.txt`).
- 변경 GDScript 4개 focused warning scan: 경고/오류 0, wrapper exit 0
  (`warning_final.txt`).
- headless load: graceful shutdown terminal 및 wrapper exit 0
  (`headless_final.txt`). 범위 내 `git diff --check` 통과.
- 정상 씰의 import 오류 및 stale/Thread/RID/static-string 경고 0.
- 이번 변경은 종료 경계와 검증 도구이며 픽셀/FX 호스트/부트 마커는 변경하지
  않았다. 이미지·렌더 변경이 없어 별도 Vulkan 픽셀 검증 대상은 아니다.

```powershell
cd godot
./tools/run_l1_script_shutdown_seal.ps1 -OutputRoot D:/tmp/l1_script_repeat
./tools/run_l1_script_shutdown_seal.ps1 -OutputRoot D:/tmp/l1_script_error -MonkeyFacadeError -ExpectedExitCode 1
./tools/run_l1_script_shutdown_seal.ps1 -OutputRoot D:/tmp/l1_script_native -Script res://tools/l1_script_shutdown_probe.gd
./tools/run_l1_script_shutdown_seal.ps1 -OutputRoot D:/tmp/l1_script_native_red -Script res://tools/l1_script_shutdown_probe.gd -Reverse
./tools/run_l1_script_shutdown_seal.ps1 -OutputRoot D:/tmp/l1_script_error_red -MonkeyFacadeError -ExpectedExitCode 1 -Reverse
```

앞의 세 명령은 wrapper exit 0 / `L1_SCRIPT_SHUTDOWN GREEN`, 뒤의 두 명령은
wrapper exit 1 / RED가 기대값이다. 기존 폴더는 덮어쓰지 않는다.
래퍼가 실행하는 요청 명령은 `--headless --path . --script
res://tests/stage2_monkey_banana_event_smoke.gd`이며 고유 `--log-file`만 추가한다.
진단/반증 환경변수는 child에만 설정한다. 정상 게임에는 반증 스위치를 설정하지 않는다.
