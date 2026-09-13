# FB25 E3 보스 영혼 승천 구현 보고

E3만 구현한 격리 후보다. E1/E2, 본 트리 편집, 통합, 푸시는 수행하지 않았다.
착지는 관제탑 소유이며 상태는 `review_pending`이다.

- 기준: `962f658b7d0b732df5a1c28e884bcec1f499297a` — 착수 당시 최신 HEAD,
  `6da66f10d`의 후손임을 확인했다.
- 브랜치: `claude/fb25-e-fx-20260913`
- 워크트리: `C:/codex_gate_trees/fb25_e3_fx_20260913` (보존용 lock)
- 커밋 SHA는 최종 응답과 커밋 후 `.godot/fb25_e3_evidence/commit_receipt.json`에
  기록한다. 이 보고서를 포함한 커밋은 위 브랜치의 tip이다.
- 완전 체크아웃, `PlannedCacheGiB=12`, 저장 공간 reserve 80GiB 유지.
  형제 트리와 source/`.import` 해시가 일치하는 필요한 캐시만 물리 복사했다.
  헤드리스 import, 공유 캐시 쓰기, 타 세션 프로세스 종료는 없었다.

## 구현과 소유자

탑의 margin/불씨 보상 완료와 비탑 승리 경로 모두 하이라이트 직전에
`boss_soul_ascension_state.start()`를 호출한다. 2.4초 뒤 기존 하이라이트·전리품
흐름으로 한 번 이어지며, 확인 입력은 0.5초부터 끝 상태로 스냅한다.
온라인·패배·보스 텍스처 없음은 기존 흐름으로 우회한다.

물리 차단으로 안쪽 frame-flow가 호출되지 않으므로 **바깥
`battle_physics_gate_coordinator`가 E3 시계만 한 번 갱신하고 반환**한다.
안쪽 frame-flow는 중복 갱신을 막는다. 진입 시 게임 루프 오디오 정지와 자체
쿨다운 pause lease를 취득하고, 종료·취소 시 lease와 보스 숨김 플래그를 해제한다.
score/serve/reset/cancel/scene-exit은 기존 detached FX scope의 teardown을 사용한다.

부트 단계가 512×512 투명 SubViewport, 몸/영혼 Sprite2D, GPU 먼지/위스프,
헤일로와 셰이더 재질을 만든다. 실제 재질을 유지한 offscreen draw와 GPU emit을
거친 후 재사용한다. PSO 목록도 등록했다. 비트 시작에서는 기존 노드와 텍스처를
소비하며, 프레임 루프에 노드/이미지/재질 생성이나 리소스 로드를 추가하지 않았다.

몸은 탈색·어두워짐·6px 가라앉음 후 아래에서 위로 디졸브한다. 별도 ADD 영혼은
140px 상승하며 증발한다. 같은 ADD 패스에 몸 위치의 청백 디졸브 림을 재투영한다.
밝기 하한과 straight RGB 출력을 사용한다. GPU 위스프/버스트는 독립 고정 시드다.
30/144 FPS LOD에서 두 파티클 풀은 절반, 헤일로는 생략하며 종료 시간은 동일하다.

임시 오디오는 기존 비루프 `game_audio.play_tower_floor_reveal()`이다.
새 음원을 합성하지 않았으며 전용 영혼 SFX는 사용자 제공 대기다.

## 실제 스냅샷 경로

방식 **A**: 생산 actor context와 같은 stage/variant body renderer를 가져와
SubViewport 안에서 한 번 그린다. 포즈·프레임·아틀라스·좌우 반전은 renderer가
기존 규칙으로 선택한다. snapshot 플래그로 그림자·체력바·상태/부가 FX를 억제한다.
하이라이트 리졸버나 걷기 시트 폴백은 사용하지 않는다.

| 경로 | 본체 renderer | 원본/검증 범위 |
| --- | --- | --- |
| 1 | `stage1_boss_actor_renderer` | 현재 defeat 프레임. 실창 캡처·숨김/복원 검사 |
| 2 기본 | `stage2_boss_actor_renderer` | 기존 defeat 선택. 숨김/복원 검사 |
| 2 molewang/arachne | `stage2_variant_boss_renderer` | 기존 변종 본체만 캡처. 두 변종 숨김/복원 검사 |
| 3 기본 | `stage3_menhera_boss_actor_renderer` | 기존 defeat 선택. 숨김/복원 검사 |
| 3 teddy_bear/alice | `stage3_variant_boss_renderer` | 기존 변종 본체만 캡처. 두 변종 숨김/복원 검사 |
| 4 | `stage4_ponk_boss_actor_renderer` | 별도 defeat 선택이 없는 현재 본체 포즈. 실창 캡처·숨김/복원 검사 |
| 5 | `stage5_hongryun_boss_actor_renderer` | 기존 현재 pose 선택 유지; 새 defeat 분기 없음. 숨김/복원 검사 |
| 6 | `stage6_tetriser_boss_actor_renderer` | 기존 defeat 선택. 숨김/복원 검사 |
| 7 | `stage7_akamu_boss_actor_renderer` | 기존 defeat 선택. 숨김/복원 검사 |
| 8 파일 | `stage8_minotaur_boss_actor_renderer` | 파일의 숨김/복원만 직접 검사. 기준선 router/catalog 미등록이므로 실제 진입은 미검증 |

기준선의 `StageRuntimeRouter.STAGE_MODULES`는 1~7이다. 지시문의 9개 진입점과
차이가 있으며, 이번 작업에서 새 스테이지 진입 경로를 만들지는 않았다.
실제 렌더러 8개와 2·3의 변종 분기를 감사했다. 1·4 외 픽셀 수용 검사는 미실행이다.

## 검증 결과

로그 기준 디렉터리: `godot/.godot/fb25_e3_evidence/`.
모든 Godot 실행은 저장 공간/측정 레인 가드와 `-AllowDuringPlay`, BelowNormal,
고유 로그를 사용하는 저장소 wrapper를 거쳤다. 실제 wrapper exit와 terminal을 확인했다.

| 검사 | exit / terminal | 증거 |
| --- | --- | --- |
| 최종 E3 정방향 | 0; `PASS=112 FAIL=0`, `All Godot smoke tests passed.` | `acceptance_smoke.txt` |
| 기존 FB24 불씨 | 0; `PASS=45 FAIL=0`, suite `PASS=2 FAIL=0` | `final_gate_smoke.txt` |
| 삽입 호출 제거 사본 | 의도한 1; `PASS=88 FAIL=22` | `acceptance_reverse.txt` |
| Stage 1 숨김 게이트 제거 사본 | 의도한 1; `PASS=108 FAIL=2` | `acceptance_reverse.txt` |
| 바깥 물리 게이트 시계 제거 사본 | 의도한 1; `PASS=100 FAIL=10` | `reverse_gate_clock.txt` |
| 접촉 `.gd` 경고 | 0; 41개, no GDScript warnings | `final_gate_warning.txt` |
| 마지막 QA/테스트 변경 경고 | 각각 0; no GDScript warnings | `acceptance_qa_warning.txt`, `acceptance_test_warning.txt` |
| headless load | 0; `Godot headless load check passed.` | `final_load.txt` |
| 실창 Vulkan | 0; `FB25 E3 Boss soul Vulkan QA passed.` | `acceptance_vulkan.txt` |
| 하네스/스킬 미러 | 0; `agent harness verification: ok` | `final_harness.txt` |
| CI/pre-push | E3 동일 테스트 경로를 양쪽 불씨 검사 바로 뒤에 등록 | 두 목록 diff |
| diff whitespace | 0 | 커밋 전 `git diff --check` |

반증은 110개 단언 시점의 task-local 사본이다. 이후 dormant Stage 8의 숨김/복원
2개를 정방향에 추가하여 최종 112개다. 사본의 의도한 결함은 생산 파일에 남지 않았다.
정방향은 탑/비탑 순서, 실제 scene→actor 숨김 플래그, 실제 바깥 physics frame 진입,
온라인/패배/무텍스처 거부, 스킵, 독립 RNG, LOD 30/90/144, 수명과 재사용을 검사한다.

### 기준선 RED와 미실행

`battle_boot_resource_prewarm_smoke`의 E3 추가 항목은
`[E3BootPrewarm] host=1 snapshot512=1 sprites=2 particles=2 active=0`으로 통과했다.
전체 wrapper는 **exit 1**이다. 퍽 오버레이 current-owned stamp, six-state button,
child yield/advance, completion boundary, final completion, reset cursor 유지,
later parent yield 관련 **8개 단언 실패**가 기준 HEAD의 원본 컨트롤러·테스트를
복제한 비교에서도 동일했다 (`baseline_boot.txt`, `final_smoke_boot.txt`).
기준선 실행의 ObjectDB leak 경고도 보존했다. E3 성공을 전체 부트 GREEN으로 부르지 않는다.

지시문에 명시한 `battle_fx_scope_contract_smoke.gd`는 기준 HEAD에 없다.
본 트리의 미추적 WIP를 가져오지 않았으므로 그 파일 인벤토리 직접 등재는 보류다.
대신 기존 `battle_field_fx_host` 상속/registry 등록과 score/serve/reset/cancel/scene-exit
활성 0을 E3 검사에 넣었다. 누락된 공통 씰이 착지하면 관제탑에서 인벤토리를 합쳐야 한다.
nightly 전체, 전체 경고 스캔, 통제된 실제 플레이 성능 측정은 실행하지 않았다.

## Vulkan 픽셀 증거

2020×1246 실창, Vulkan Mobile, RTX 5070. 실제 stage 1/4 배경과 보스 renderer,
실제 E3 상태·바깥 physics gate·FX host를 사용했다. 선택/승리 조건은 제어된 fixture이며
전체 게임 실플레이 캡처는 아니다. 프리웜 뒤 매 비트 snapshot draw는 정확히 1회다.

6장 타임라인 관찰은 `boss_pos=(330,170)`, 플레이필드 760×750을 1.4배,
화면 오프셋 `(478,98)`로 배치했다. 90 FPS 설정으로 전체 레이어를 켰다.
강한 lit은 bbox 안 `B>0.60`, `G>0.48`, FX 없는 배경보다 `B`가 0.20 이상 높은 픽셀이다.
t=0.4는 영혼 출현 전 몸/먼지 관찰값이며, t=1.2/2.0에 lit>0을 단언한다.

| 스테이지 | t=0.4 lit | t=1.2 lit | t=2.0 lit | 상단 밖 차이 |
| --- | ---: | ---: | ---: | ---: |
| 1 | 311 | 9167 | 947 | 모두 0 |
| 4 | 782 | 6318 | 530 | 모두 0 |

별도로 실제 상단에 걸리는 `boss_pos=(330,25)`, t=1.2에서 클립 제거/복원을 했다.
Stage 1은 `0 → 4114 → 0`, Stage 4는 `0 → 2547 → 0`으로 클립 반증을 확인했다.

캡처 폴더: `godot/.godot/codex_captures/fb25_e3/`.

- [Stage 1 0.4s](../godot/.godot/codex_captures/fb25_e3/stage1_t0.4.png),
  [1.2s](../godot/.godot/codex_captures/fb25_e3/stage1_t1.2.png),
  [2.0s](../godot/.godot/codex_captures/fb25_e3/stage1_t2.0.png)
- [Stage 4 0.4s](../godot/.godot/codex_captures/fb25_e3/stage4_t0.4.png),
  [1.2s](../godot/.godot/codex_captures/fb25_e3/stage4_t1.2.png),
  [2.0s](../godot/.godot/codex_captures/fb25_e3/stage4_t2.0.png)
- 각 `stage{1,4}_snapshot.png`, `stage{1,4}_top_clipped.png`,
  `stage{1,4}_top_unclipped_counterproof.png`도 같은 폴더에 보존했다.

캡처와 원본 로그는 커밋하지 않은 증거 파일이며 이 격리 트리에 보존한다.
