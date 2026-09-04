# 수리 R7 — 선재 RED 및 UID 위생

결과: 요청 네 씰 및 오디오/동반 씰 **9/9 GREEN**, UID 중복 **C=0**.
추가 오너 선재 RED 두 종류는 아래에 별도 명시했으며 전체 nightly GREEN을 뜻하지 않는다.

## 범위와 기준

- 기준 HEAD: `96073a125f4fff640b041368be7aad3163d10f5a`.
- 브랜치: `codex/repair-r7-baseline-red-uid-20260905`.
- 격리 트리: `D:/codex_tmp/bosspong_repair_r7_baseline_red_uid_96073a125`.
- sparse 해제, 추적 파일 17,667개 전부 존재, 작업 시작 status 0.
- 본 트리 `D:/main/bosspong`는 읽기 전용 조사만 수행. 통합·푸시·스크래치 삭제 없음.
- Godot 4.6.2 stable. 실제 게임/에디터는 종료하지 않았다.

## A. 원인과 수리

### A1. 지도 모델 — 낡은 생성 집합 전제

누락 라벨은 `모닥불`, 코드포인트는 `U+BAA8 U+B2E5 U+BD88`.
`tower_ascent_map_generator.gd`의 `tower_map_v19_question_event_pool`은
`rest`와 `taiji_elder`를 직접 생성하지 않고 `question`으로 감춘다.
`tower_ascent_map_overlay_localization.gd`의 `rest -> 모닥불` 표기는 정상이다.
따라서 생성 직후 고정 시드 83521 그래프에 모닥불을 요구하던 씰이 낡았다.

기존 여섯 공개 종류와 모닥불 라벨 검증을 보존하고 다음으로 분리했다.

- 생성 직후 종류 집합이 지도 열기/skip 후에도 모두 보존되는지 확인.
- 공개 그래프 종류 7종(기존 여섯 + 의문의 장소)을 독립적으로 요구.
- 전체 라벨 사전 9종(모닥불·태극노인 포함)을 확인.
- 도착 전 그래프에는 모닥불·태극노인이 노출되지 않는지 확인.
- 노드 수, current/completed/skipped 및 locked hint 단언 유지.

생성기·렌더러의 실제 동작은 변경하지 않았다. 실제 도착 후 rest/taiji 처리의
동반 게이트는 `tower_ascent_question_node_pool_smoke`이다.

### A2/A3. 경로 서브·수직 슬라이스 — 픽스처 레지스트리 순환

`FakeRegistry.instances -> flow/runtime -> registry`의 강한 참조 순환이다.
생산 flow가 `tower_ascent_flow_runtime.gd` 등에서 `_active_registry`를 보유하는데
씬 밖 테스트 픽스처가 등록 테이블을 해제하지 않고 종료했다.
`ok`가 출력되어도 RID/리소스가 남아 wrapper가 RED가 되는 것이 옳았다.

각 픽스처 레지스트리를 테스트가 보관한 뒤 종료 직전 `instances.clear()`로
모든 테스트 소유 순환을 끊고 마지막 배열 참조를 비운다. 이후 WeakRef로
route 10개, vertical 5개 레지스트리가 실제 소멸했는지도 단언한다.
생산 수명주기나 누수 감지 분류기를 완화하지 않았다.

기준 route: texture 70, mesh 8, material 32, shader 6 및 resources 152.
기준 vertical: texture 64, mesh 4, material 16, shader 6 및 resources 139.
인계 수치 153/140과 1개 차이는 해당 기준의 관측값으로 따로 기록한다.

### A4. 수호령 — 부트 분할과 별점 제목 계약

부트의 overflow 디스패치는 헬퍼로 이동했고 단계형 `prewarm_assets_step()`을
우선한다. 기본 설정에서는 공개 stage-runtime 사다리 뒤 deferred 사다리에서
완료한다. 이전 source substring 두 개는 이 호출 경로를 증명하지 못했다.

`GameplayModuleRegistry` 실제 catalog/cache가 부트 호출 중 지연 생성하는
호스트를 확인하도록 바꿨다. 시작 시 cached host 없음, 두 공개 사다리 완주,
cached host 존재, 호스트/컨트롤러 완료 상태, 활성/공용 패시브 아이콘 32개가
실제 `Texture2D`인지를 검사한다. 타깃 호스트를 픽스처가 직접 생성하거나
프리웜하지 않는다. 무관한 mythic/tower 부트 의존성만 좁은 double을 사용한다.

툴팁 생산 owner는 `LingpetGuardianStarPresentation.format_name()`으로
이름 뒤에 현재 별점을 붙인다. 기존 `라호세트` 단독 기대가 낡았으므로
catalog 이름 + snapshot 별점의 정확한 제목을 기대한다. 이름·별점 검증을
제거하거나 느슨한 contains 검사로 바꾸지 않았다. 나머지 상호작용 단언 유지.

실제 부트를 새로 실행하면서 드러난 추가 종료 문제도 분리 진단했다.
기준 원본 씰은 `exit=1 serious=3 leaks=0`이지만, uncapped headless 부트의
반복 실행은 `RefCounted / Reference count: 0`만 간헐적으로 남겼다.
대기 프레임·350ms 종료 대기·캐시 비우기·60fps 제한만으로는 해결되지 않았다.
생산 요청의 단순 미회수 여부도 추적했으나 완료 시 남은 사용자 요청은 0이었다.

따라서 이 씰은 생산 코드가 **이미 발행한** 텍스처 요청만 추가 사용자 참조로
보관한다. 생산 소비자가 아이콘을 채우고 부트가 끝난 뒤 그 참조를 모두 회수한다.
발행 전 요청 시작을 금지하는 단언이 있으며 호스트 직접 프리웜/캐시 주입은 없다.
64개 참조를 회수한 세 번의 독립 `--verbose` 실행에서 모두 누수 0을 확인했다.
ObjectDB 경고를 wrapper 실패로 만드는 `expect-zero-object-leaks`도 추가했다.
종료는 실제 `ApplicationQuitCoordinator`에 맡긴다.

네이티브 원인은 조기 소비와 worker 마지막 참조 해제의 경쟁으로 추론한다.
[Godot 4.6.2 ResourceLoader 원문](https://github.com/godotengine/godot/blob/4.6.2-stable/core/io/resource_loader.cpp#L448)은
worker의 raw token `unreference`와 사용자 `load_threaded_get`의 삭제 책임을 분리한다.
이 추론과 참조 보관 실험을 구분하며, 엔진이나 생산 `ProjectResourceLoader`는 수정하지 않았다.

## B. UID

### 본 트리 스크래치: 관제탑 삭제 목록만 제출

정확한 경로는 [repair_r7_uid_scratch_directories.tsv](repair_r7_uid_scratch_directories.tsv).
모든 경로는 `D:/main/bosspong/` 기준이며 실제 존재를 확인했다.
R5 판정표의 중복 메타데이터 49개가 11개 디렉터리에 분포한다.
`godot/.tmp` 10개와 같은 유형의 `.codex_tmp` 1개를 함께 명시했다.
특히 feather contract는 상위 계약 폴더 전체가 아니라 중복 사본을 담은
`runtime/`까지만 대상으로 잡았다.

각 디렉터리 `git ls-files -- <directory>` = 0.
외부 런타임 참조는 정확한 `res://.tmp/.../` 또는 `res://.codex_tmp/.../`
접두사를 `godot/scripts`, `godot/scenes`, `godot/tests`, `godot/project.godot`에서
`rg -l -F`로 검색해 0. 디렉터리 내부 자체 import/source_file 참조와 R5 보고서의
감사 기록은 런타임 소비자로 세지 않는다. **어떤 디렉터리도 삭제하지 않았다.**
추가로 scratch/cache 자체를 제외한 전체 `godot/`의 `.gd/.tscn/.tres/.gdshader/.godot/.cfg`
상대 경로 접두사 검색도 11개 디렉터리 모두 0이었다.

### 실제 오디오 한 쌍

변경 전 감사 우선순위: `skill_cutin1.wav` refs=2 (KEEP),
`power_smash.wav` refs=0 (REGENERATE). 공통 UID는 `uid://dgd5tlnebl7av`였다.

`D:/codex_tmp/r7_uid_import_project_96073a125`의 같은 `res://assets/sounds/`
경로에 기준 WAV와 import 설정을 복제하고 power_smash 쪽 UID만 지워
`run_uid_hygiene_import_seed.ps1 -ProjectPath ...`의 창 모드 에디터로 재생성했다.
`UID_IMPORT_SEED_OK exit=0 serious_errors=0 priority=BelowNormal` 확인.
결과를 받아 제품 파일은 다음 한 줄만 수정했다.

```diff
-uid="uid://dgd5tlnebl7av"
+uid="uid://cevws2y1h0bd"
```

기존 UID 문자열의 씬·스크립트 소비자는 0이므로 갱신할 소비자가 없다.
WAV 바이트·import 옵션·경로는 그대로다. 새 `audio_import_uid_pair_smoke`는
유효하고 서로 다른 UID, loader UID 해석, 양쪽 실파일 로드, 서로 다른 스트림,
0초보다 긴 오디오 샘플을 단언한다. 새 테스트의 `.gd.uid`도 같은 에디터가 생성했다.

### 임포트 환경

첫 전체 창 모드 seed는 진행되지 않아 작업 소유 프로세스만 중단했고 11개 파일
캐시는 `D:/codex_tmp/_task_quarantine/bosspong_repair_r7_seed_stalled_20260905_0447`에
보존했다. 이후 동일 Godot tree hash `fc2cfa422d9afa2d8a7cd13b83aa45642922b9d3`인
R3 형제 트리에서 캐시 2,597개를 씨딩했다.

새 행동 씰이 요구한 nekuring 아이콘/skillcard 4개는 형제 캐시에 없었고
본 트리 source hash도 달랐다. 본 트리 캐시를 혼합하지 않고 R7 소스를 위
최소 프로젝트의 창 모드 에디터로 임포트했다. source/import 설정 일치 후
산출 캐시만 옮겼다. 오디오 2개 캐시 및 에디터 생성 UID 인덱스도 동일 경로로 씨딩.
`.godot` 산출물은 커밋하지 않는다. 열린 본 트리에서 headless import는 실행하지 않았다.

## 게이트 결과

### 역방향 RED

모든 변이는 격리 트리의 임시 focused patch이며 생산 파일은 끝에 HEAD와
`git diff --exit-code`로 동일함을 확인한다. 단언/분류기를 끈 실행은 없다.

| 대상 | 역변이 | 관측 |
| --- | --- | --- |
| A1 지도 | 생산 `get_graph_nodes()`가 MAP_OVERLAY에서 question 노드를 버림 | exit 1, 노드 수 및 generated/v19 종류 보존 3단언 RED, `PASS=0 FAIL=1 TOTAL=1` |
| A2 route | registry clear를 없는 key erase로 치환하여 순환 보존 | engine exit 1, WeakRef 2단언 RED, verbose leak lines 597 |
| A3 vertical | 같은 순환 보존 변이 | engine exit 1, WeakRef 1단언 RED, verbose leak lines 378 |
| A4 icons/title | 실제 staged prewarm 호출을 has_method 조회로 치환; 제목 별점 제거 | 호스트와 부트 완료만으로 통과하지 않음. 제목/프리웜 상태/아이콘 32개 RED |
| A4 host | 부트 헬퍼의 overflow 모듈 디스패치 키 제거 | exit 1, `battle boot prewarm must instantiate the production overflow choice host`, wrapper FAIL 1/1 |
| B audio | power_smash를 기존 중복 UID로 되돌림 | exit 1, `audio import UIDs must be distinct` 및 loader/sidecar 불일치 RED |

A1 첫 임시 변이는 기반 클래스에서 derived 메서드를 정적으로 호출해 parse RED가
났으므로 반증으로 인정하지 않았다. dynamic 호출로 정정한 뒤 **정상 파싱 상태의
실제 보존 단언 RED**만 위 표에 채택했다.

### GREEN 및 baseline 분리

검증은 표준 wrapper의 `-AllowDuringPlay` 선언/고유 로그를 사용했다. 최종 실행 및
verbose는 호출자를 BelowNormal로 명시 설정하고 `finally`에서 Normal 복원했다.

- route/vertical: 각각 `ok`, verbose `exit=0 serious=0 leaks=0`.
- 지도: `nodes=63 edges=80`, path draw calls 1506, total 1531; `ok`.
- 수호령: 두 부트 사다리 완료, 실제 registry host, 32/32 아이콘, 보관 요청 64개 회수.
- 오디오 쌍: `distinct_uids=2 loaded_streams=2`, `ok`, wrapper PASS 1/1.
- map generator 및 question pool: `ok`. 후자는 production arrival, 128 seeds,
  32 repeat-policy seeds, required rest/taiji events 및 negative legs 9개를 포함한다.
- overflow snapshot builder 및 R4 chosik bridge: `ok`.
- main egg overflow: wrapper PASS이나 기존 ObjectDB 경고 있음. 엄격한 누수 GREEN으로 세지 않는다.
- headless: `[ApplicationQuitCoordinator] graceful headless shutdown complete`,
  `Godot headless load check passed.`, wrapper exit 0.
- CI/pre-push: 각각 381개, 집합 차이 0. R7 5개 씰 각각 정확히 1회 등록.
- harness: `interactive-play validation guard verification: ok`, `agent harness verification: ok`.

추가 오너 게이트에서 발견한 아래 **별도 baseline RED 두 종류는 수정하지 않았다**.
관련 생산 파일/씰은 모두 HEAD와 동일하며 R7 네 수리의 GREEN에 합산하지 않는다.

1. `game_audio_smasher_skill_audio_owner_smoke`: `stage-clear gong should follow the ordinary round-set cue`.
   `shared_stage_feedback_audio.PRIMARY_CUE_IDS`가 현재 round_set, round_defeat,
   stage_clear_gong 순서인데 씰은 gong이 set 바로 다음이어야 한다고 기대한다.
   R7 UID 적용/되돌림 양쪽에서 같은 단언과 exit 1.
2. `battle_boot_resource_prewarm_smoke`: loading-screen staged path 및 18-ray 검색 금지
   source 단언 2개 RED. loading renderer는 현재 `LoadingCameoHost`를 사용해 옛
   `LoadingInkHazeHost.prewarm_assets_threaded_step` 텍스트가 없고,
   `impact_flare_texture_cache.gd`에는 여전히 `for ray_idx in range(BURST_RAY_COUNT)`가 있다.
   R7 변경과 무관한 별도 owner/성능 수리 대상으로 남긴다.

Nightly 전체 `*_smoke.gd` 완주나 실게임 전수 QA를 주장하지 않는다.
제품 가시 동작은 바꾸지 않았으므로 새 Vulkan 시각 수용 검사는 해당 없음.

### 최종 재실행 (2026-09-05)

요청 네 씰 + 새 오디오 씰 + map generator/question pool/overflow snapshot owner/
chosik bridge의 표준 wrapper 재실행:

```text
Smoke summary: PASS=9 FAIL=0 TOTAL=9
All Godot smoke tests passed.
R7_FINAL_PRIORITY_RESTORED=Normal
```

수정 GDScript 5개와 역변이 후 원복한 생산 파일 4개의 focused warning:

```text
gd_warning_scan: checked 9/9
gd_warning_scan: done
Godot warning scan passed with no GDScript warnings.
```

이후 headless wrapper도 위 graceful marker와 함께 exit 0. `git diff --check` 0,
`git diff --exit-code -- godot/scripts` 0으로 모든 생산 소스 원복 확인.
따라서 최종 제품 변경은 오디오 `.import` UID 한 줄뿐이며 나머지는 씰/등록/보고서다.

최종 verbose 실행은 세 대상 모두 `exit=0 serious=0 leaks=0`, wrapper exit 0.
로그는 격리 트리 `godot/.godot/codex_logs/`에 보존한다.

- `r7_green_tower_ascent_route_serve_smoke_21096_20260904205742118_440fc65df34d4456b657cc0ac5bd105f.log`
- `r7_green_tower_ascent_vertical_slice_smoke_21096_20260904205826060_a242011ad71241358fc5949d303b8484.log`
- `r7_green_lingpet_one_guardian_roster_smoke_21096_20260904205838087_9c73acd529514feeb4fdaf71f2ed1e72.log`

반증에서는 A4 아이콘이 `0/32`, 복구 후 `32/32`이며, 추가 요청 보관이
누락된 디스패치/프리웜을 대신 수행해 허위 GREEN을 만들지 못함을 확인했다.

### UID 전후 재감사

각 행은 같은 `godot/tools/audit_script_uids.ps1 -RepoRoot <R7 tree>`의
읽기 전용 실행이다. 기준/최종 모두 `READ_ONLY_OK no_files_written=true`, exit 0.
스크래치를 삭제해 얻은 수치가 아니라 ignored scratch를 제외한 제품 범위 결과다.

| 시점 | A | B | C groups | C files | C pairs | D | HEAD UID index deleted |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 수정 전 clean baseline | 0 | 0 | 1 | 2 | 1 | 0 | 0 |
| UID 수정 후, 새 씰 미스테이징 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| 최종 정확한 경로 스테이징 후 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

중간 B=1은 새 `audio_import_uid_pair_smoke.gd`와 에디터 생성 `.gd.uid` 한 쌍이며,
두 파일을 함께 포함한 최종 index에서 0이다. 최종 스테이징은 보고서/TSV를 포함한
정확한 11개 경로만 사용했고 cache, WAV, 본 트리 WIP는 포함하지 않았다.
