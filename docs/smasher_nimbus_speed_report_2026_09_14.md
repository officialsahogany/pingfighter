# NR-2 근두운비행 이동속도 +80% 검증 보고 (2026-09-14)

`FLY_SPEED_MULT := 1.80`을 도입하고 기존 FLY/LAND 이동 설정에 적용했다. 한국어·EN 및
ZH/JA/ES/PT-BR/RU 설명을 모두 `80%`로 동기화했다. 역방향 가속·감속의 `/ 1.3`, 일반
가속 `0.5`, 무입력 감속 `0.3`은 유지했다. 툴팁 `CONTROL_ROWS.nimbus_ride`에는 속도 문구가
없어 수정하지 않았다. NR-1 지시문은 §0 이동 표 한 줄만 갱신했다.

지시는 `eb8def137`의 [NR-2](smasher_nimbus_ride_playtest1_directives_2026_09_14.md)를 읽었다.
작업 시작 시 본 트리 최신 HEAD는 `15fec2517c9bb71757dbea285c240c5cc5409a98`로 재스냅샷했다.
지정 트리 `C:/codex_gate_trees/mi_e_bf763d0_20260910`의 detached `b9956fa8d`에서 최신 기준으로
`codex/smasher-nimbus-speed-20260914` 브랜치를 만들었다. 새 워크트리나 전체 캐시 시딩은 없다.

지정 트리에는 이전 `NR-1 active; authorized clean gate reuse; control tower owns landing` 잠금
표식과 기존 수정 자산 916개·미추적 `.import` 33개가 남아 있었다. 사용자 지정 재사용 범위에서
잠금·기존 항목을 보존했다. NR-2의 정확한 9개 파일만 커밋 대상으로 삼았다. 본 트리를 편집하거나
통합·푸시하지 않았으며 착지는 관제탑 소관이다.

검증 후 본 트리를 다시 읽은 HEAD는 `aa6fd69c39eeac42084d67c2eb762d9e493b95da`였다.
기준 `15fec2517` 이후 차이는 세린 RS-2 지시문 한 파일뿐이며 이번 런타임 접촉 파일과 겹치지 않는다.

생산 경로는 `smasher_player_controller.update` → Nimbus `apply_movement_config` →
`player_movement_state.update_horizontal` → Nimbus `finalize_position`이다. 컨트롤러의 실제 반환
위치·속도를 다음 프레임에 전달해 가속과 양쪽 벽을 측정했다. 잔상 샘플링은 동일 이동·finalize
오너를 17ms 결정적 시계로 구동해 headless 실행 속도에 의존하지 않도록 했다.

| 씰 | 실제 관측값 / 단언 |
| --- | --- |
| NR-06 | 배율 1.8, 역방향 accel `0.38461538461538`, turn decel `0.76923076923077`; 정방향 accel 0.5·decel 0.3 |
| NR-06 설명 | ko/en/zh/ja/es/pt-BR/ru 모두 `speed80=true stale10=false` |
| NR-10 실제 컨트롤러 | 6 × 1.8 = 10.8px/frame; 최대 실측 `10.800018`, 오른쪽 605.0, 왼쪽 0.0, 200프레임 모두 범위 내, FLY 유지 |
| NR-10 샘플링 | 48프레임 × 10.8 = 518.4px, 실측 `518.399780`; 잔상 4개, 판정 폭 93.0px |
| NR-10 샘플 간격 | profile 120ms·최소거리 5px 유지. 17ms tick의 실제 생성 간격 `[136, 136, 136]`ms (8 tick); 4샘플 상한 유지 |
| 실창 | 마지막 프레임 이동 `10.799988`, 속도 10.8, 물리 위치 약 `(525.8998, 350)`, FLY, 잔상 4개 |

NR-10 로그 원문:

```text
NR-10 GREEN controller max_step=10.800018 right_wall=605.0 left_wall=0.0 bounded=true phase=2
NR-10 GREEN 10.8px/frame frames=48 x=518.399780 samples=4 width=93.0 sample_intervals_ms=[136, 136, 136] (17ms ticks; profile120ms/min5px)
```

의도적 RED는 원인을 분리해 두 번 실행했다. 각각 실제 래퍼 exit 1을 확인한 다음 focused patch로
복구했다. 테스트 기대값은 반증 중 바꾸지 않았다.

| 반증 로그 (`D:/tmp/nr2_20260914/`) | 임시 변경 | 관측 |
| --- | --- | --- |
| `red_speed_110.log` | 상수 1.80 → 1.10만 변경 | `NR-06 RED reverse=`의 `paddle_max_speed_multiplier: 1.1`; 설명 7개는 GREEN; `smasher_nimbus_ride_smoke: FAIL failures=1`; `Smoke summary: PASS=0 FAIL=1 TOTAL=1` |
| `red_copy_10.log` | 런타임 1.8 유지, 설명 7개만 80% → 10% | 아래 7개 설명 RED; `smasher_nimbus_ride_smoke: FAIL failures=7`; `Smoke summary: PASS=0 FAIL=1 TOTAL=1` |

```text
NR-06 RED locale=ko speed80=false stale10=true
NR-06 RED locale=en speed80=false stale10=true
NR-06 RED locale=zh speed80=false stale10=true
NR-06 RED locale=ja speed80=false stale10=true
NR-06 RED locale=es speed80=false stale10=true
NR-06 RED locale=pt-BR speed80=false stale10=true
NR-06 RED locale=ru speed80=false stale10=true
```

복구 후 검증 결과는 다음과 같다. 모든 Godot 래퍼는 `-AllowDuringPlay`를 선언한 기존 가드를
통과하고 BelowNormal 우선순위 및 고유 로그를 사용했다. 호출자 우선순위는 `finally`에서 복원했다.

| 게이트 | 결과 / 로그 (`D:/tmp/nr2_20260914/`) |
| --- | --- |
| `run_smoke_tests.ps1` | exit 0, `smasher_nimbus_ride_smoke: ok failures=0`, `smasher_wheel_port_smoke: ok`, `Smoke summary: PASS=2 FAIL=0 TOTAL=2` / `smoke_final.log` |
| `run_warning_scan.ps1 -Paths` | 접촉 GDScript 5개, exit 0, `Godot warning scan passed with no GDScript warnings.` / `warning_final2.log` |
| `run_headless_load_check.ps1` | exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` / `headless_final.log` |
| `run_nimbus_ride_windowed_qa.ps1 -Speed` | exit 0, `ok captures=1 speed root=760x750 content_scale=DISABLED` / `windowed_final2.log`, `windowed_engine_20260914_nr2_final.log` |
| CI/pre-push 목록 | 기존 목록 무변. `verify_focused_smoke_inventory.ps1 -Treeish HEAD`: 530개 일치, missing=5 allowed=5 new=0 stale=0 errors=0. 기존 allowlist 5건 포함이며 전체 CI/nightly 실행 증거는 아님 |
| diff | 접촉 diff check 및 정확한 9개 파일의 `git diff --cached --check` exit 0 |

스모크 재현은 `godot/`에서 `./tools/run_smoke_tests.ps1 -Tests
@('res://tests/smasher_nimbus_ride_smoke.gd','res://tests/smasher_wheel_port_smoke.gd')`.
실창 재현은 `./tools/run_nimbus_ride_windowed_qa.ps1 -Speed`다. 새 실창 경로는 실제 main scene을
부트하고 생산 컨트롤러와 결과 적용·그리기 오너를 통해 이동한다. 이동 루프는 80프레임으로 제한해
이동 실패 시 무한 대기하지 않는다.

![760×750 FLY 횡이동, 잔상 4개](qa/smasher_nimbus_ride_20260914/09_fly_speed_80_trail4.png)

원본 760×750 캡처에서 오른쪽으로 비행하는 본체와 뒤쪽 잔상 4개를 확인했다. NR-FX-1은 별도
Claude 레인이므로 이 후보에는 기존 캐릭터 잔상 표현이 보인다. 샘플링·반사·물리 y 소유권과
구름 렌더러는 이번 속도 변경으로 수정하지 않았다.

실창 로그에는 RGB 텍스처의 RGBA 자동 변환 경고와 종료 시 RefCounted/ObjectDB 경고가 있다.
종료 경고는 [기존 rev1 보고](smasher_nimbus_ride_rev1_report_2026_09_14.md)에도 기록되어 있다.
실창 래퍼는 이를 오류로 분류하지 않으므로, 실창 exit 0을 전역 경고 0 또는 종료 수명 문제 해결로
확대 해석하지 않는다. 접촉 GDScript 경고 0 및 headless graceful shutdown GREEN은 별도로 확인했다.
