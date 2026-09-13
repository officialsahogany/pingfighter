# L1 rev1: 콜드 재현 미달 / 진단 체크포인트

**L1 수정 후보가 아니다.** 프로덕션 소스는
`6da66f10d3d9ca03b72e08a1324ba2c7fbe19769` 그대로이며, OFF 재현을 먼저
증명하라는 조건에 따라 BGM/메타데이터/텍스처/결과화면 최적화는 시작하지
않았다. ON ≤33ms, 로딩 +10% 이내, 역방향 RED는 모두 미실행이다.
부트 마커 `b32d48e28` 및 Alice mirror/Teddy/Poungui FX는 변경하지 않았다.

## 실행물과 격리

- 브랜치: `codex/l1-rev1-cold-20260913`.
- 트리: `C:\codex_tmp\bosspong_l1_rev1_6da66f10`.
- 실판 9/13 00:07의 Viper 로드아웃: 5 스킬, 자석/게이지 충전, 실제 퍼크,
  성장/인벤토리/융합 스냅샷 왕복 일치. 첫 스테이지 시드 133669520 / gaksi.
- 각 leg 신규 프로세스, 별도 APPDATA, 첫 S2/첫 S3, 프리웜 캐시 진입 전
  상태, 소스 해시, 전후 에셋 불변성, 모든 프레임 간격과 하위 라벨을 기록.
- 게임/편집기 동시 실행 0 및 Git/LFS I/O 게이트를 통과한 leg만 admitted.
  모든 실행은 BelowNormal이며 고유 로그 및 측정 레인 소유 토큰을 사용한다.
- 원본 에셋/임포트/캐시 16,853개 파일, 3,825개 임포트 연결 검사 0 오류.
  원본 사본 생성과 재배치 모두 SHA 검증 후 완료했다. main 캐시는 공유하지 않는다.
- v3 물리 소스: 에셋은 `D:\codex_tmp\l1_rev1_6da66f10_assets`, 스크립트와
  씬은 `D:\codex_tmp\l1_rev1_6da66f10_runtime`. C: 트리의 전용 junction으로
  접근한다. imported는 전용 D: 캐시이며, 16GiB는 전용 C: 캐시로 분산했다.
  해당 `.import` 경로만 재지정했고 원본 바이트와 SHA 변경 내역을 보존했다.
  Godot의 외부 절대 캐시 경로 로드도 실제 엔진에서 확인했다.
- 모든 재배치는 80GiB 예비량, 128KiB 할당 단위, 20% 여유 검사를 통과했다.
  에셋 오버레이, import 변경, 캐시는 커밋 대상이 아니다.

증거 루트: `D:\tmp\l1_rev1_20260913`.
현재 사본 명세: `fixture_v3/private_copy_receipt.json`.
전체 사본 원본 기록은 v1, 재배치 기록은 v2 및 `runtime_source_relocation.jsonl`에
남아 있다. 원래 실판 당시의 전체 실행물 명세와 일치한다고 주장하지 않는다.

## OFF 결과 (단위 ms)

| leg | S2 max / 로딩 합계 | S3 max / 로딩 합계 | 판정 |
| --- | ---: | ---: | --- |
| diag01 | 159.450 / 5927.679 | 331.909 / 5037.801 | 동시 실행 진단, 성능 증거 제외 |
| off01 | 154.765 / 5792.066 | 238.109 / 4770.361 | 외부 Git/LFS I/O, 성능 증거 제외 |
| off02 | 141.984 / 5517.063 | 207.091 / 4534.773 | admitted, 2020×1246, 재현 미달 |
| off03 | — | — | 동시 실행 경합으로 엔진 시작 전 차단 |
| off04 | 144.518 / 5528.925 | 259.975 / 4559.074 | admitted, D: 에셋, 2020×1246; S2 미달 |
| off05 | 146.930 / 5242.579 | 213.075 / 4235.325 | admitted, D: 소스, 실판과 같은 4K 전체화면; 재현 미달 |
| off06 | — | — | 진입 어댑터의 잘못된 타입 호출, exit 1; 수정 후 재실행 |
| off07 | 148.129 / 5218.338 | 214.749 / 4226.631 | admitted, 공통 프로덕션 진입 소유자 적용; 재현 미달 |
| off08 | 148.282 / 5192.106 | 217.217 / 4286.299 | 프로덕션 종료 순서에서 기준선 크래시; 성능 수락 제외 |

실판 로그는 3840×2160 전체화면 / Vulkan Forward+ / 72 FPS / vsync off다.
off05 이후 실제 framebuffer readback으로 이 조건을 검증했다. 이전 창 모드
결과를 동일한 실판 조건으로 합치지 않는다. off07의 S2/S3 실 렌더 PNG를 보존했다.
모든 outlier와 실패 leg를 남겼으며, OS/드라이버 전역 캐시를 지우거나 지연을
삽입해 OFF를 크게 만들지 않았다. 각 leg의 프로젝트 shader cache만 별도 보관했다.

분석기는 두 전환 각각의 첫 진입과 ≥250ms 재현을 검사한다. 전환 구간은
로딩 시작부터 첫 실제 전투 렌더 이후까지이며, 로딩 합계와 전투 진입 합계를
분리한다. readback은 측정 밖이다. `cold_collection_summary.json`과 각 leg의
`receipt.json`, `result.json`, `transition_frames.json`, 원본 `godot_*.log`가 근거다.

off07의 동일 프레임 내 소유자 최대:

| 소유자 | S2 | S3 |
| --- | ---: | ---: |
| step 9 BGM | 8.035 | 5.127 |
| step 4 텍스처 | 1.674 | 0.521 |
| step 6 결과화면 | 10.226 | 10.451 |
| step 5 하위 playfield | 145.812 | 212.323 |

따라서 반송 후보가 보고한 BGM 143~145ms / 텍스처 92~125ms도 이 실행물에서는
재현하지 못했다. 메타데이터 379ms의 하위 호출별 재계측/수정도 미실행이다.
이 결과로 해당 소유자 문제가 해결됐다고 판정할 수 없다.

## ObjectDB / 종료 원인 분류

1. **엔진 LoadToken 경쟁을 별도 재현.** Godot 4.6.2 공식 빌드에서 빈 Resource
   1,000개를 스레드 요청하고 전부 terminal get으로 회수해도, 첫 완료 관측 즉시
   회수하면 `RefCounted / Reference count: 0` 997개가 남았다. 같은 재현의
   1프레임 후 회수는 140개, 실험용 2ms 후 회수는 0개였다. 모든 wrapper와
   엔진 exit는 0이고 `L1_TOKEN_PROBE_END`를 확인했다. 이 busy poll/지연은
   엔진 진단에만 있으며 게임, 콜드 측정 또는 해결책에 삽입하지 않았다.
   패키지화한 도구의 반복 실행에서는 즉시 회수 998개, 2ms 후 회수 4개였다.
   따라서 고정 지연은 누수 제거 보장이 아니며 해결책으로 제시하지 않는다.
   단순 sync/정상 프레임 poll/sub-thread poll은 각각 0개였다.
   [4.6.2 소스](https://github.com/godotengine/godot/blob/4.6.2-stable/core/io/resource_loader.cpp#L448)는
   worker의 마지막 unreference 결과로 객체를 삭제하지 않는 반면,
   user get은 [마지막 참조를 삭제](https://github.com/godotengine/godot/blob/4.6.2-stable/core/io/resource_loader.cpp#L728)한다.
   이 순서 경쟁이 최소 재현의 원인이라는 판단이며, 각 전체 게임 누수 객체를
   개별 LoadToken과 매핑한 것은 아니다. `LoadToken`은
   [RefCounted를 상속](https://github.com/godotengine/godot/blob/4.6.2-stable/core/io/resource_loader.h#L119)한다.
2. **미회수 요청도 별도로 존재.** 4개 요청을 의도적으로 회수하지 않은
   counterproof는 누수 4개다. 전체 off07 종료 직전에는 완료된
   `stage_clear_result_stage_snapshot_builder.gd`와 `voice/dalzidefeat.mp3`
   요청이 남았다. 프로덕션 clear_caches 뒤에는 음성은 사라지고 스크립트
   요청 1개가 남았다. 스크립트 요청 소유권 종료 문제는 미수정이다.
3. **Guardian Spring 기준선 종료 크래시.** 기존 M7처럼 먼저 queue_free 하지
   않고 실제 ApplicationQuitCoordinator가 씬을 해제하도록 한 off08은
   `tower_guardian_spring_presentation_state.gd:90-91` →
   `tower_guardian_spring_ritual_fx_host.gd:363`의 중첩 remove/free에서 부모
   busy 오류, CanvasItem 상태 오류 후 exit `-1073740940`으로 종료됐다.
   `script_instance_cache.clear_all` / `battle_scene_teardown_lifecycle.exit_tree`
   호출 경로가 원본 backtrace에 있다. 프로덕션 변경 전 발생한 별도 기준선
   결함이며, 이 실패를 ObjectDB 0건 GREEN으로 처리하지 않는다.

## 검사와 재개

- 최신 GD warning wrapper: 4개 하네스/엔진 재현 파일 GREEN, exit 0, terminal 확인.
- headless load wrapper는 격리 메뉴 로드/종료 GREEN이었다. 전체 전투 종료는
  위 off08 RED와 구분한다.
- 프로덕션 source diff는 기준선 대비 0. main 편집/통합/푸시는 하지 않았다.
- 보존된 off07의 복사본에 엔진 exit/소스 변경/사본 변경/외부 실행/프레임 누락을
  각각 주입한 분석기 검출 5건 GREEN. 원본 OFF 재현 판정은 여전히 UNACCEPTED다.
- 기존 OutputRoot 재사용은 실행 전 RED로 차단되며, 기존 receipt SHA와 호출자
  priority를 보존하는 역검사를 통과했다.
- `run_l1_cold_transition_probe.ps1 -Baseline`은 프로덕션 변경, 임포트 오류,
  외부 실행/I/O, 사본 변화를 차단한다. 기본 종료는 실제 coordinator이며
  Spring 결함이 남으면 실패하는 것이 의도된 검출이다.
- `analyze_l1_cold_transition.py <OFF> --output <json>`은 재현 미달에 exit 1.
  향후 `--normal <ON> --reverse <OFF>`는 동일 후보/에셋/로드아웃 및 전체
  프레임 ≤33ms, 로딩 ≤110%, 역방향 재현, 종료 분류를 함께 검사한다.
  엔진 바이너리와 전환별 실제 선택 BGM의 일치도 검사한다.
- 엔진 누수 재현: `run_l1_threaded_token_probe.ps1 -OutputRoot <새 증거 폴더>
  -Modes @('race','race_settle','abandon')`. 이 실험은 성능 증거가 아니다.

재개에는 실판 당시 커밋 및 에셋/임포트 명세와 현재 사본의 차이 확인이 우선이다.
OFF 재현 전 최적화를 시작하지 않는다. Spring 기준선 종료 결함도 별도 처리
후 정상 프로덕션 종료로 재검증해야 한다. 이 체크포인트는 L1 수락/완료를 뜻하지 않는다.
