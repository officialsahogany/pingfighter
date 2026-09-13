# L1 rev1-c 로딩 작업 종료 회수

부모 `00fc81882d70759a5c7054b0fe4f7c4213c34ca8` 위의 격리 후보다.
브랜치는 `codex/l1-rev1c-cursor-shutdown-20260913`, 트리는
`C:/codex_tmp/bosspong_l1_rev1_6da66f10`이다. 본 트리 파일을 편집하지 않았다.

## 확인한 결함과 수정

변경 전 monkey smoke는 wrapper exit 0 / ok였지만 정상 로딩에서
`project_resource_loader.gd:1426` stale 경고를 출력했다. 동기 facade의 빠른
폴링이 1,200회에 도달한 것을 시간 초과로 취급했기 때문이다. stale 판단은
실제 경과 15초로 유지하며 폴링 횟수만으로 경고하지 않는다. 별도의 bounded
fallback 및 GRT-005 foreign-owner 규칙은 그대로다. smoke에서 짧은 시간의
9,000회 폴링은 정상, 실제 15초 초과는 stale로 검증했다.

변경 전 native 수거 중 raw quit 최소 재현은 다음 경고로 RED였다.
`A Thread object is being destroyed without its completion having been realized.`
및 `Please call wait_to_finish()`. 실제 발생 소유자는 ResourceLoader의
수거용 Thread다. 이 Thread는 WorkerThreadPool 작업과 별개다.

커서에는 worker -> collector_owner -> cursor -> job의 강한 참조 고리가 있었다.
이를 제거하고 메인 스레드의 task-ID 레지스트리가 job과 읽기용 store를 보존한다.
정상 프레임에서는 완료된 작업만 join한다. 커서/monkey 이벤트 PREDELETE,
컨트롤러 tear_down/PREDELETE, battle_scene_teardown_lifecycle에서는 취소 플래그를
먼저 세우고 남은 작업을 wait_for_task_completion으로 한 번씩 회수한다.
deferred callback이 실행되지 않아도 이 경로는 남는다. Godot의
[WorkerThreadPool 계약](https://docs.godotengine.org/en/4.6/classes/class_workerthreadpool.html)에 따라
완료된 작업도 반드시 join한다.

ApplicationQuitCoordinator는 quit 때 새 커서 작업의 진입을 막는다. autoload의
exit_tree 훅은 request_quit을 거치지 않은 SceneTree.quit와 스크립트 오류 뒤
종료에도 적용된다. 이때 커서 작업과 별도로 native 수거 Thread를 wait_to_finish로
회수한다. 늦은 scene-release callback의 새 작업 생성도 회귀 검사에 포함했다.
이미 실행 중인 파일 읽기를 강제 중단하는 API는 추가하지 않았으며, 그 읽기가
끝날 때까지 join한다. 아래 2초 씰은 측정한 로컬 에셋/읽기 경로의 결과다.

## 종료 씰

원본 증거: `D:/tmp/l1_rev1c_20260913/`. 각 새 프로세스는 별도 APPDATA와
PID/시간 고유 log를 사용하며 AllowDuringPlay 및 BelowNormal을 검증한다.
기존 사용자 에디터/게임은 유지했다. 완료 시간은 quit 요청 직전 wall 마커부터
프로세스 종료를 관측한 시점까지다. PREDELETE/teardown 모드는 해당 해제 직전에
마커를 찍어 회수 시간을 포함한다. 프로세스 기동/셋업 시간은 포함하지 않는다.

| 경로 | 정방향 종료 ms | 역방향 종료 ms | 역방향 검출 |
| --- | ---: | ---: | --- |
| metadata 로딩 중 raw quit | 162.074 | 127.614 | pool 미회수 |
| native 수거 중 raw quit | 96.524 | 126.868 | pool/native 미회수, Thread 경고 |
| facade 오류 후 raw quit | 152.604 | 140.913 | pool/native 미회수, Thread 경고 |
| managed request_quit | 443.342 | 1096.605 | 늦은 작업 생성, pool 미회수 |
| 커서 PREDELETE | 146.213 | 134.675 | PREDELETE 이후 작업 잔존 |
| monkey 이벤트 PREDELETE | 80.088 | 136.464 | PREDELETE 이후 작업 잔존 |
| 컨트롤러 PREDELETE | 124.686 | 151.231 | PREDELETE 이후 작업 잔존 |
| battle scene teardown | 1661.593 | 2005.087 | teardown 이후 작업 잔존, 2초 초과 |

각 행의 경로는 `final_<case>_on` / `final_<case>_reverse`다. case 이름은
metadata/native/facade_error/managed/cursor_drop/event_drop/controller_drop/
scene_teardown이다. 정방향 8/8: engine 및 wrapper exit 0, 종료 ≤2초,
pool/native 잔존 0, Thread/stale 경고 0. 역방향 8/8: wrapper exit 1 / RED다.
`L1_DISABLE_LOADING_TASK_CLEANUP=1`은 회수/새 작업 차단만 끄며 커서 분할은 켠다.
facade_error는 존재하지 않는 facade 메서드 호출 1건을 의도적으로 주입하며,
그 오류만 허용한다. 다른 serious/import 오류는 허용하지 않는다.

Vulkan Forward+ RTX 5070에서도 native/facade_error/managed 정방향은 각각
280.656/255.382/631.314 ms로 종료했고 pool/native 0 및 Thread 경고 0이었다.
경로: `vulkan_native_on`, `vulkan_facade_error_on`, `vulkan_managed_on`.
`vulkan_native_reverse`는 252.966 ms에 종료했지만 작업 미회수와 Thread 경고로
wrapper exit 1 / RED였다.

추가로 `_init()`에서 작업 시작 직후 첫 프레임 전에 quit한 `final_init_quit_on`은
1135.565 ms, 역방향 대조군 `final_init_quit_reverse`는 1136.746 ms로 모두 GREEN이다.
이 대조군에서는 초기화 중 deferred 수거가 실제 실행되어 새 훅 없이도 회수됐다.
따라서 이 경로를 민감한 역방향 RED 증거로 세지 않는다. 종료 회수 반증은 위의
8개 경로 및 Vulkan native 경로를 사용한다.

변경 전 `before_native03`에서도 종료 자체는 128.078 ms였다. 따라서 관제탑이
보고한 300초 멈춤을 동일하게 재현했다고 주장하지 않는다. 이번 반증의 주된
검출 조건은 작업 미회수/Thread 경고이며, 역방향 scene teardown의 2초 초과를
정밀한 성능 인과 증거로 해석하지 않는다. 워크트리 facade 오류의 원본 스택은
이 증거 세트에 없으며, 프로브는 의도적인 facade 오류로 종료 회수 경로를 검증한다.

## 검증과 범위

- 집중 smoke: PASS=5 FAIL=0 TOTAL=5, 외부 PowerShell exit 0.
  loading_texture_cursor, stage2_monkey_banana_event, stage2_cursor_parity,
  stage2_dispatch, project_resource_loader_import_preference.
  증거 `focused_final.txt`. monkey smoke는 변경 전후 모두 실행했으며 변경 후
  stale 경고는 없다. ObjectDB 종료 경고는 여전히 별건이다.
- touched 경고 스캔 8개: 경고 0, exit 0 (`warning_final.txt`).
- 최종 headless load: graceful shutdown terminal / wrapper exit 0
  (`headless_final.txt`). 범위 내 `git diff --check` exit 0.
- `_init()` 프로브 추가 후 해당 스크립트 경고 스캔도 exit 0
  (`probe_warning_final.txt`).
- 이번 수정은 이미지/베이크 수식, FX 호스트 구조, BGM, 부트 wall 마커를 바꾸지
  않는다. rev1-b의 실판 Watch 전환 33ms 수락은 이 종료 검사로 대체하지 않는다.
- [기존 ObjectDB/Guardian Spring 별건](l1_shutdown_incidents_20260913.md)은 해결을
  주장하지 않는다. 이번의 native harvest Thread 경고와 그 문서의 native
  ResourceLoader token/ObjectDB 누수 최소 재현은 서로 다른 문제다.

```powershell
./godot/tools/run_l1_loading_quit_probe.ps1 -OutputRoot D:/tmp/l1_quit_repeat_on -Case native
./godot/tools/run_l1_loading_quit_probe.ps1 -OutputRoot D:/tmp/l1_quit_repeat_reverse -Case native -Reverse
./godot/tools/run_l1_loading_quit_probe.ps1 -OutputRoot D:/tmp/l1_quit_repeat_vulkan -Case facade_error -Vulkan
```

첫/세 번째 명령은 exit 0 / `L1_LOADING_QUIT GREEN`, 두 번째는 exit 1 / RED가
기대값이다. 기존 증거 폴더가 있으면 덮어쓰지 않고 실패한다. 4초 종료 watchdog은
프로브가 생성한 child만 종료하며, 2초 씰의 실패를 성공으로 바꾸지 않는다.
