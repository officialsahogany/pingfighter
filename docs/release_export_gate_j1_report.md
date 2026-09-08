# 배치 J1 — Release 파싱 게이트 후보

정본: [release_export_gate_j1_codex_handoff.md](release_export_gate_j1_codex_handoff.md).
기준 HEAD `62b38fdd6b28d000700ef21d731fe45c6a7c94c3`, 브랜치 `codex/release-j1-62b38fdd6`,
격리 트리 `D:/codex_tmp/bosspong_release_j1_62b38fdd6`. 본 트리 편집·통합·push 없음. 착지는 관제탑 소유다.
검토 단위는 실제 템플릿 보완까지 포함한 이 브랜치의 최종 HEAD 전체다.

## J1-1 소유 경로와 결과 계약

`run_nightly_smoke.ps1`의 snapshot/cache 준비 → **STAGE=export** → symbol-integrity → load → smoke → complete 순서다.
`release_export_gate.ps1`이 기존 Windows Desktop 프리셋으로 실제 `--export-release`를 호출하고,
생성한 **Release EXE + PCK**를 산출물 디렉터리에서 `--headless`로 부팅한다.
실제 4.6.2 Release 템플릿이 `--main-pack` 경로 override를 거부함을 확인하여, EXE와 같은 이름의 인접 PCK 자동 로드를 사용한다.
부팅에 `--main-pack`, 소스 `--path`, 에디터 바이너리를 사용하지 않는다. 고유 PID/시각/GUID 경로에 stdout/stderr/엔진 로그를 보존한다.

- PASS: export/산출물 부팅 모두 exit 0, 파싱·컴파일·심각한 엔진 오류 0, 정상 종료 표식 확인, ObjectDB leak 없음.
  저장소 공용 분류기가 이미 무해하다고 지정한 정확한 root-certificate 진단 한 줄만 제외한다.
  같은 문구를 포함한 SCRIPT ERROR/Parse Error는 계속 실패시킨다.
- FAIL: 비정상 종료뿐 아니라 **exit 0의 SCRIPT ERROR/Parse Error/Compile Error**, 산출물 누락, 종료 표식 누락, 시간 예산 초과.
- BLOCKED: Release 템플릿 부재, 에디터 import 소유자 존재, 타 세션 측정 레인 점유, 지원하지 않는 템플릿/엔진 조합.
  나이틀리는 exit 1, LAST_SUCCESS 미갱신. PCK fallback/SKIP 없음. `-Source live`도 snapshot 요구 때문에 BLOCKED다.
- export + 부팅은 별도 `export` 스테이지의 300초 공유 deadline이다. 초과 시 소유한 자식만 종료하고
  `REASON=export_budget_exceeded`로 실패한다. 예산을 넘겨 일반 smoke에 숨기지 않는다.
- 실제 생성 직전마다 레인 가드를 재검사한다. `-AllowDuringPlay` 선언, 부모/자식 BelowNormal 검증, `finally`에서 호출자 우선순위 복원이 있다.
  에디터가 열려 있을 때 import를 실체화하지 않는다. 타 세션 프로세스나 토큰은 건드리지 않는다.
- EXE/PCK를 명시적으로 시험하기 위해 **격리 스냅샷의** embed_pck만 일시 false로 설정하고 원래 바이트를 `finally`에서 복원한다.
  생산 설정 변경 없음. 산출물 해시·로그·JSON은 보존하며, 나이틀리의 대형 EXE/PCK는 검사 후 회수한다.
  별도 진단 래퍼의 `-KeepArtifacts`만 보유를 선택한다. 나이틀리 산출물은 snapshot 저장소 드라이브에 둔다.

대표 로그 형식:

```text
STAGE=export PHASE=export-release BUDGET=300s PROJECT=<snapshot>/godot PRESET=Windows Desktop
STAGE=export PHASE=artifact-headless-boot
STAGE=export RESULT=PASS REASON=export_and_artifact_boot_ok ELAPSED=<measured>s PARSER_ERRORS=0 DIAGNOSTICS= OUTPUT=<unique directory>
```

실제 러너를 실행한 역픽스처의 실패 기록(엔진 경계만 대체한 작은 Git snapshot):

```text
RESULT=FAIL STAGE=export EXIT=1 ... EXPORT_DETAIL=STAGE=export RESULT=FAIL REASON=export_failure DIAGNOSTICS=res://scripts/host.gd:282
NIGHTLY_EXPORT_CASE=templates_missing RESULT=BLOCKED EXIT=1 LAST_SUCCESS=False
NIGHTLY_EXPORT_CASE=later_load_failure RESULT=FAIL EXIT=1 LAST_SUCCESS=False
```

최종 실제 엔진 연결에서도 확인했다(작은 Git snapshot, 엔진/게이트 대체 없음):

```text
20260908_171602 | RESULT=FAIL STAGE=export EXIT=1 ELAPSED=8s | SOURCE=snapshot HEAD=f6c60e727f8dae32e80585823f1353765f7933a2 ...
EXPORT_DETAIL=STAGE=export RESULT=FAIL REASON=artifact_boot_failed_exit_1 ELAPSED=5.748s ...
DIAGNOSTICS=SCRIPT ERROR: Parse Error: Function "free()" not found in base self. ; at: GDScript::reload (res://host.gd:7)
verify_real_nightly_red: ok (actual snapshot/export/Release boot, FAIL/1, script/line retained, LAST_SUCCESS absent)
```

`LAST_RESULT.txt`에 오류 스크립트·행을 직접 남긴다. export PASS 뒤 load/smoke FAIL이 나도,
세부 기록의 `RESULT=PASS`가 `LAST_SUCCESS`를 잘못 갱신하지 않도록 최상위 결과만 판정한다.

## J1-2 정적 씰

`release_parser_compatibility_smoke.gd` → `tests/support/release_parser_seal.gd` → `tools/release_parser_patterns.json`.
실제 소스 디렉터리를 재귀 순회하며 tests/tools/builds/.godot/developtool은 개발 입력으로 제외한다.
배포 후보의 scenes/scripts/addons 및 그 밖의 생산 `.gd`는 포함한다. 읽기 실패·빈 스캔·빈/잘못된 패턴 목록도 실패다.

`GDR001_BARE_FREE` 한 가지 알려진 패턴만 등록했다. 주석·일반/여러 줄 문자열을 먼저 가리고,
bare `free()` 및 공백·행바꿈·인라인 형태를 탐지한다. `queue_free()`, `obj.free()`, `self.free()`,
`obj . free ()`, `call("free")`, `call_deferred("free")`는 허용한다. 특정 대체 호출을 강제하지 않는다.
소스 조각 한 건을 주입하는 내부 역픽스처는 `reverse.gd:3` 한 건을 요구하며,
`RELEASE_SEAL_INJECT_BARE_FREE=1`은 스모크 자체를 실제 RED로 만드는 외부 역검증용이다.

CI/pre-push focused 목록에 같은 위치로 등재했다. 이 후보의 두 목록은 **440개, 중복 없이 동일 순서**다.
CI/pre-push가 `verify_release_export_gate.ps1`도 공통 호출하며, 여기에는 실제 나이틀리 러너 snapshot 픽스처가 포함된다.
CI의 템플릿 부재는 이 정적 씰/러너 회귀 검사에 영향을 주지 않는다. CI가 실제 Release export를 수행했다는 뜻은 아니다.

**기준선 별건:** 기존 목록 중 battle_fx_scope_contract, battle_fx_map_boundary,
mika_hanmiryang_max_idle_runtime, mika_hanmiryang_fullmotion_runtime,
serin_max_idle_runtime, serin_click_runtime, serin_chest_click_runtime,
character_select_live2d_touch_cursor의 `*_smoke.gd` 8개는 기준 커밋에 없다.
동일 순서 440개 증명은 CI 전체 GREEN 증명이 아니다. 무관한 스모크 WIP를 J1에 흡수하지 않았다.

**착지 선행조건:** 기준 HEAD에는 정본에서 지적한 bare 호출 **3곳이 그대로 존재**한다.
`common_starpoint_visual_host.gd:282`, `commando_firearm_hud_rainbow_fx_host.gd:146`, `dash_token_boost_fx_host.gd:103`.
본 트리의 `call("free")` 수리는 관제탑 미커밋 WIP로 확인했으며 J1 커밋에 포함하지 않는다.
따라서 기준 HEAD를 0건이라고 보고할 수 없다. 관제탑 3곳 수리 후의 0건 검증과 후보 자체의 기준 RED를 구별한다.

## J1-3 Release 차이 소급 감사

기준 HEAD의 **2,037개 생산 `.gd`**를 열거했다. 문자열/주석을 가린 정적 호출 인벤토리는
`D:/tmp/release_j1_62b38fdd6/audit.json`에 경로·행과 함께 보존한다. 아래 판정은 소스 감사이며,
전체 게임의 모든 지연 로드·상호작용을 실제 Release에서 실행했다는 뜻은 아니다.

| 감사 축 | 발견과 소유 경로 | 판정/조치 |
|---|---|---|
| bare Object 메서드 | free 3, notification 0. 그 외 실제 bare 호출 get 7, set 4, call 12, call_deferred 8, has_method 3, connect 2, disconnect 1, is_connected 3, get_script 1 | free만 씰 등록. 다른 41건을 근거 없이 일괄 금지하지 않음. `set(value):` 626건은 프로퍼티 setter 문법으로 별도 제외 |
| `@tool` 런타임 | character_select_screen, character_live_preview, character_select_preview_vfx_host, character_select_confirm_flash_overlay 4개 | `@tool`은 런타임 제외 지시가 아님. 화면의 전환/입력은 editor_hint 및 tree/viewport 검사, preview/FX 생명주기는 ready/process/exit와 cleanup 소유. detached viewport 질의는 flash_overlay:378에서 tree/null 검사. BGM get_tree 헬퍼는 ready/input 호출 경로를 확인 |
| `@tool` 에디터 플러그인 | addons/force_external_window/plugin.gd:1, EditorPlugin/EditorInterface; project.godot editor_plugins 등록 | 편집기용 플러그인. 게임 autoload/메인 씬의 호출 경로 없음. 전체 Release export 검증 전 배포 파서에서 이 파일의 처리까지 확정하지 않음 |
| assert 제거 | battle_perf_frame_ring.gd:184, configure_component_labels의 `size() < 160` | 인자 `size()`는 읽기이며 제거되는 상태 변경 0. 다만 Release에서는 160개 진단 상한도 없어짐. logger:1205의 환경변수 라벨 입력으로 대형 ring 할당 가능. **[Medium·후속 후보]** 진단 메모리 예산을 생산에서도 강제할지 별건; 파서 금지 패턴 아님 |
| debug 빌드 분기 | victory_highlight_pillar_trace:111, victory_highlight_recorder:594, victory_highlight_playback_state:142 | 앞의 둘은 trace/pose 로그 요청 차단, 나머지는 추가 print만 차단. authoritative 상태 업데이트를 debug 분기로 감추는 경로는 확인되지 않음 |
| debug 강제 전투 상태 | stage1_gaksital_fan_throw_skill_state:356 | 환경변수 강제 광폭화만 debug 전용. :68의 실제 `enraged_boss_active`는 분기 밖의 OR 입력으로 유지 |
| print_debug / breakpoint | 각각 0건 | 신규 씰 항목 추가 없음. 미래 사용 시 인자 부작용/디버그 출력 가정 재검토 |
| 조건부 컴파일 가정 | 전처리기 모양 ifdef/ifndef/endif 주석 0. OS.has_feature 29회: mobile/Android/iOS 27회 + tower_audition 2회 | mobile 경로는 플랫폼 선택. **[별도 배포 차이]** Windows 프리셋 custom_features=tower_audition과 tower_audition_build_config:16 때문에 Release는 7층 오디션 종료, 일반 에디터 기본은 9층. 명시된 기존 배포 구성으로 유지; debug 검사로 프리셋 동등성을 가정하지 않음 |

**엔진 소스 교차 확인(4.6.2-stable):** `Object::_bind_methods`는 `free`를 일반 메서드 바인딩이 아닌
가상 메서드 정보로 등록한다. `ClassDB::add_virtual_method`의 정보 저장과 `get_method_info`의 가상 메서드 조회는
`DEBUG_ENABLED` 안에 있다. 반면 `notification`은 일반 `bind_method`이며, `Object::callp`에는 Release에도 남는
`free_` 전용 삭제 경로가 있다. 따라서 이 사고를 모든 bare Object 호출의 문제로 확대할 근거는 없다.
이는 정본의 재현 결과와 일치하는 **소스 기반 원인 설명**이며 이번 후보의 실제 엔진 실행 증거와 구분한다.
([Object 등록/동적 호출](https://github.com/godotengine/godot/blob/4.6.2-stable/core/object/object.cpp),
[ClassDB의 debug 조건](https://github.com/godotengine/godot/blob/4.6.2-stable/core/object/class_db.cpp))

추가로 analyzer는 `self.free()`도 `is_self` 경로로 판정하므로 같은 Release 실패가 예상된다.
생산 scenes/scripts/addons에서 이 형태는 0건이다. 이는 **소스 기반 추론·실제 Release 미검증** 항목으로 남긴다.
사용자가 정한 bare-only 씰 범위를 확대하지 않으며, 씰의 `self.free()` 허용은 Release 호환성을 보증하는 뜻이 아니다.
실제 export/부팅 게이트가 정적 씰의 범위 밖 오류를 맡는다.
([GDScript 호출 해석](https://github.com/godotengine/godot/blob/4.6.2-stable/modules/gdscript/gdscript_analyzer.cpp))

기술 판정 근거: Godot 4.6 [assert의 Release 인자 생략](https://docs.godotengine.org/en/4.6/classes/class_@gdscript.html#class-gdscript-method-assert),
[OS.is_debug_build의 에디터/debug-template 및 Release-template 구분](https://docs.godotengine.org/en/4.6/classes/class_os.html#class-os-method-is-debug-build),
[GDScript 조건문·breakpoint 문법](https://docs.godotengine.org/en/4.6/tutorials/scripting/gdscript/gdscript_basics.html).

## J1-4 기준선과 검증 상태

[배포 기준선 문서](loading_release_baseline_j1.md)에 Release OFF 10.3초를 플레이어 기준으로,
에디터 17.1초를 개발 환경 비용으로 기록했다. 토큰 ON −1.04%는 편차 이하·이득 없음으로 닫았다.
기존 I 결과 문서의 과거 실행 전 차단/재개 안내는 역사 기록으로 표시하고 새 판정으로 연결했다.

## 검증 기록

코드 커밋 `733d76ccf2bcb14b0aafa1f8ca3bd7d195242fe2`는 J1-1/J1-2의 12경로를 원자적으로 포함한다.
검증 로그와 해시는 `D:/tmp/release_j1_62b38fdd6/`에 보존한다.
후속 인증서 분류기 보완도 `export_gate_certificate_green.log`에서 전체 게이트/러너 회귀 검사 exit 0으로 확인했다.
공용 분류기의 정확한 무해 진단 허용과 SCRIPT ERROR 차단을 각각 단언한다.
마지막 타임아웃 보완은 이미 출력된 파싱 진단을 예산 초과 사유와 함께 보존한다.
`export_gate_timeout_diagnostics_green.log`의 9개 게이트 사례와 4개 실제 러너 사례는 exit 0이다.
별도 복사본에 보완 전 동작을 넣은 `export_gate_timeout_diagnostics_reverse.log`는
`LAST_RESULT must retain export error script and line`으로 exit 1이었다. 후보 파일을 역수정하지 않았다.
인접 PCK 부팅을 반영한 최종 공용 회귀 검사는 `export_gate_adjacent_pack_green.log`에서 exit 0이다.
실제 템플릿으로 처음 발견한 검증 프리셋의 빈 include/exclude 필터 누락과 `--main-pack` 거부를 수정한 뒤,
정·역 Release 실행과 실제 나이틀리 FAIL 승격까지 아래와 같이 재검증했다.

| 검사 | 판정과 실제 종료 증거 |
|---|---|
| export 정책/네이티브 실행기 | **확정 GREEN**. 최종 9개 export/boot/템플릿 사례 + 네이티브 stdout/timeout + 실행 직전 레인 가드. 래퍼 exit 0, `verify_release_export_gate: ok` |
| 실제 나이틀리 러너 | **확정 GREEN**. 작은 Git snapshot 4개: PASS, export FAIL, 템플릿 BLOCKED, export PASS 뒤 load FAIL. `verify_nightly_export_stage: ok`, 래퍼 exit 0. 엔진 경계만 대체했으며 전체 러너와 LAST_RESULT/LAST_SUCCESS I/O는 실제 실행 |
| 실제 나이틀리 + Release 오류 | **의도된 RED 승격 확인**. 엔진 대체 없이 작은 Git snapshot 생성/실제 export/Release EXE 부팅. 러너 exit 1, `RESULT=FAIL STAGE=export`, `res://host.gd:7` 보존, LAST_SUCCESS 없음. 확인 래퍼 exit 0, `verify_real_nightly_red: ok`. `real_nightly_red.log`, `real_nightly_red_receipt.json` |
| 나이틀리 실패 승격 역수정 | **의도된 RED**. export 실패 분기를 임시 제거하면 실제 러너는 잘못 PASS/0, 검증기는 `export_failure expected=FAIL/1 actual=0`으로 exit 1. 원복 후 GREEN 재확인 |
| exit-0 오류 분류 역수정 | **의도된 RED**. export diagnostics 검사를 임시 제거하면 `export_error_zero expected FAIL, got PASS`로 exit 1. 원복 후 커밋본 GREEN 재확인 |
| 기존 nightly status 회귀 | **확정 GREEN**, 래퍼 exit 0, `nightly smoke status policy: ok` |
| agent harness | **확정 GREEN**, 필요한 sparse 문서 입력 보충 후 래퍼 exit 0, `agent harness verification: ok`. 처음의 누락 문서 오류는 입력 미실물화였으며 코드 실패로 집계하지 않음 |
| CI/pre-push 목록 | **확정 동기화**, 440개/중복 0/동일 순서. 기존 누락 스모크 8건은 별도 기준선 문제. 원격 CI 실행 주장은 없음 |
| 정적 씰 실제 Godot 실행 | **기준 HEAD의 의도된 RED 확인**. 16:52:53 레인 반환 후 Godot 4.6.2 실행, `scanned=2037 patterns=1 violations=3`, 알려진 호스트 3곳의 정확한 행을 출력. 내부 역픽스처도 `reverse detected=1 location=reverse.gd:3`. 실제 래퍼 exit 1, `Smoke summary: PASS=0 FAIL=1 TOTAL=1`. 로그 `seal_committed_baseline.log` |
| 정적 씰 수리 투영본 GREEN / 한 건 주입 RED | **정·역 확인**. 별도 검사 복사본 2,037개에서 관제탑 소유 세 파일만 수리, 나머지는 후보와 해시 동일. 투영본 `violations=0` / `Smoke summary: PASS=1 FAIL=0 TOTAL=1` / exit 0. 같은 입력에 한 건 주입 시 `violations=1`, `reverse.gd:3`, `PASS=0 FAIL=1 TOTAL=1` / exit 1. `remaining_projected_green.log`, `remaining_injected_red.log`, `projection_ready.json`. 후보 생산 파일에는 수리를 넣지 않음 |
| `.gd` focused warning | **확정 GREEN**. 레인 반환 후 17:10 실행, `gd_warning_scan: checked 2/2`, `Godot warning scan passed with no GDScript warnings.`, 래퍼 exit 0. `remaining_warning.log` |
| 실제 Release 작은 픽스처 | **정·역 확인**. allowed는 실제 export + EXE/PCK 부팅 PASS, `PARSER_ERRORS=0`, 5.628초. bare-free 주입은 실제 산출물 부팅 FAIL, `Function "free()" not found in base self`, `res://host.gd:7`, 6.270초. 각각 검증 래퍼 exit 0 / `verify_release_export_runtime: ok`; 역픽스처 내부 gate는 FAIL이다. `remaining_allowed.log`, `remaining_bare_free.log` |
| 전체 게임 Release export + 부팅 | **공간/선행 수리 차단**, 전체 소스·캐시 복제 예산 거부와 관제탑 세 곳 수리 착지 대기. 전체 게임의 파싱 오류 0, 300초 실제 소요, 배포 수용은 미검증. 작은 픽스처의 PASS를 전체 게임 수용으로 대체하지 않음 |
| 기존 headless load | **입력 미보충으로 FAIL/수용 차단**. 레인 반환 후 표준 래퍼 재실행 exit 1, `Godot headless load check emitted an error despite exit code 0`. sparse 트리에 없는 `res://assets/fonts/NanumSquareB.ttf`, `res://shaders/mythic_writhe.gdshader`, `mythic_arc_flow.gdshader` 등의 preload 오류와 의존 컴파일 오류. `full_load_sparse_final.log`. 이를 J1의 두 `.gd` 경고 검사나 작은 Release 픽스처 성공과 혼동하지 않음 |
| diff / 생산 설정 | **확정 GREEN**. 코드 커밋 직전 exact-path index/diff 확인, diff check 0. `project.godot`/`export_presets.cfg`는 기준 blob과 동일 |

성능 측정 레그를 새로 열지 않았으며, 동시 실행 기능 검사로 성능 수용을 주장하지 않는다.
PowerShell 5.1에서 실행했으며 이 호스트에는 `pwsh`가 없어 PowerShell 7 실기 검증은 미실행이다.

## 환경과 재실행 조건

- 신규 전체 checkout + 15GiB 캐시 계획은 저장소 80GiB 잔여 예산 검사에서 거부됐다
  (필요 35,827,797,197B, 계획 후 잔여 59,385,000,755B). 제한을 낮추지 않았다.
  소스 중심 sparse 계획 1,421,082,624B는 별도 계산으로 예산을 통과했다. 본 `.godot` 복사/공유 없음.
- 타 세션 `D:/tmp/stutter_audit_0902/LANE_BUSY.flag`를 유지한 상태에서 경고·로드 래퍼가 exit 1로 차단됨을 확인했다.
  토큰을 차용하거나 타 게임/에디터를 종료하지 않았다. 레인 상태·저장 공간과 코드 실패를 구별한다.
- 실제 나이틀리 작은 픽스처도 기본 배치와 같이 논리 snapshot은 C: NTFS, backing은 D:에 두었다.
  D:는 exFAT이므로 여기에 논리 junction까지 만들었던 첫 검증 입력은 snapshot 단계에서 `Incorrect function`으로 실패했다.
  논리 경로를 C:로 고친 뒤 실제 export 단계의 파싱 오류 FAIL/경로·행 보존까지 확인했다. 생산 러너의 경로 기본값은 변경하지 않았다.
- `verify_release_export_runtime.ps1 -EvidenceRoot <외부경로> -Case allowed|bare_free`는
  실제 Release 템플릿의 작은 격리 프로젝트로 allowed 호출/notification/@tool/assert 생략과 bare-free RED를 검증한다.
  이것은 전체 게임 snapshot export/부팅의 대체 수용 근거가 아니다.
- 전체 게임은 호환 자산/캐시가 준비된 격리 snapshot에서 `run_release_export_check.ps1`로 검사하고,
  마지막으로 정상 나이틀리 `-Source snapshot`을 실행해야 전체 suite와 Release export를 함께 확정할 수 있다.
