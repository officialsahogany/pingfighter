# L1 rev1-b: Stage 2 프리웜 커서 후보

네 소유자의 회귀 검사는 GREEN이다. 실판 `-Watch` 수락은 관제탑의 별도
검사이며 **UNRUN_EXTERNAL**이다. 최종 하네스의 전체 전환 최대는 S2
60.239 ms, S3 217.319 ms다. 전체 전환 33 ms 수락 또는 실판 정지 제거 완료를
이 문서로 주장하지 않는다.

## 범위와 기준점

- 격리 브랜치: `codex/l1-rev1b-prewarm-20260913`.
- 격리 트리: `C:/codex_tmp/bosspong_l1_rev1_6da66f10`.
- 부모 진단 커밋: `3de27211cc07f0bfb284c8e17e2099761a038152`.
- 런타임 기준: `6da66f10d3d9ca03b72e08a1324ba2c7fbe19769`.
- 사용자가 지정한 실판 기준 `7f5a098104cb7edbe3c34bf4819fcd6aae624fae`와
  다른 기준점이다. 이 후보의 소유자 패치만 검토·착지할 수 있도록 범위를 보존했다.
- `stage_transition_loading.step.5`의 Stage 2 step 14~17만 대상으로 한다.
  BGM, 부트 wall 마커, Alice mirror/Teddy/Poungui FX 호스트 리팩터는 포함하지
  않았다. Stage 3 프리웜도 이번 수정 대상이 아니다.

## 구현

`battle_boot_resource_prewarm_controller`는 네 모듈의 스크립트를 threaded
요청/폴링한 뒤 메인 스레드에서 인스턴스를 만든다. 첫 시도에서는 텍스처만
분할해도 콜드 스크립트 resolve가 339/409 ms여서 이 비용의 소유권도 분리했다.
기존 네 부모 라벨과 resolve/script/각 자식 커서 라벨을 모두 기록한다.
값이 즉시 준비된 커서는 2 ms 배치로 진행하고, 자식 위치가 정지하면 반환한다.
진행 라벨이 없는 기존 소유자는 한 번만 호출한다.

`loading_prewarm_cursor`는 읽기 전용 파일/임포트 메타데이터를 worker에서
확인한다. 실제 native threaded 요청과 terminal 수거는 기존
`project_resource_loader`가 소유한다. 이미 캐시된 텍스처는 재조회하지 않으며,
검증된 요청의 반복 availability 검사도 생략한다. 1,800 ms 안에 준비되지 않는
선택 텍스처는 기존 null fallback을 보존하고 draw에서 동기 재시도하지 않는다.
GRT-005의 foreign owner 비차단/terminal 수거와 GRT-042의 유한 폴백을 유지한다.

- step 14 pillar: 공통 HUD에 필요 없는 Dalji 카드 로드를 건너뛴다. 광장 골드는
  별도 PlazaSaveStore에서 비동기로 새로 읽고 완료 후 같은 summary를 게시한다.
  이전 스테이지의 보상 전 골드를 재사용하지 않는다.
- step 15 playfield: 배경·보스·variant 텍스처를 순차 커서로 준비한다. Arachne
  호스트 변경은 준비된 텍스처를 받는 인자뿐이며 pool/geometry/shader/lifecycle
  구조는 그대로다.
- step 16 skill HUD: 카드별 threaded 준비 결과를 기존 필드에 보존한다.
- step 17 monkey: 스프라이트, flare, 나무 텍스처, readback, decompress,
  좌/우 경로 median 스캔을 분리한다. 스캔은 좁은 strip 단위로 진행한다.
  flare와 orb는 같은 수식으로 행을 나누어 굽는다. flare upload는 별도 호출이며,
  orb는 raster 예산이 끝났으면 upload를 다음 호출로 미룬다.

2 ms 커서는 협력적 예산이며 native 원자나 OS 지연을 선점하지 못한다.
따라서 아래 최대값과 실판 Watch를 계속 검사해야 한다. 픽셀 생성식과 게임 RNG는
바꾸지 않았다. GPU 접근을 별도 scene worker로 옮기지 않고, 엔진의 기존 loader를
이용했다. 관련 원칙은 [Godot thread-safe APIs](https://docs.godotengine.org/en/4.6/tutorials/performance/thread_safe_apis.html)에 따른다.

## 최종 ON/OFF와 역방향

원본: `D:/tmp/l1_rev1b_20260913/`. ON은 `d1_rev6_on05`, OFF 및 역방향은
동일 소스에서 `L1_DISABLE_PREWARM_SLICING=1`로 기동한 `d1_rev6_off04`다.
두 경로를 세 개의 독립 프로세스로 표현하지 않는다. 각각 PID 11892/36660,
engine exit 0, `M7_LIVE_PROBE_END reason=complete`, serious/import 오류 0이다.
검증 결과는 `final_regression.json`에 보존한다.

| Stage 2 부모 라벨 | OFF 최대 ms | ON 최대 ms | ON/OFF |
| --- | ---: | ---: | ---: |
| step.14.stage2_pillar_scene | 20.087 | 1.095 | 5.45% |
| step.15.stage2_playfield | 150.658 | 1.279 | 0.85% |
| step.16.stage2_skill_hud | 55.094 | 0.349 | 0.63% |
| step.17.stage2_monkey | 19.234 | 2.617 | 13.61% |

네 스텝 모두 ON ≤ OFF 30%, ON ≤ 8 ms다. 분할을 끈 결과를 ON 자리에 넣은
`final_reverse_red.json`은 네 스텝 모두 기준을 초과해 회귀 검사 exit 1 / RED였다.
실판 250 ms 재현 요구는 rev1-b에서
완화되었으므로 이 수치를 추가 문턱으로 적용하지 않았다.

| 전환 | OFF 로딩 ms | ON 로딩 ms | 변화 | OFF 전체 max ms | ON 전체 max ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| S1 → S2 | 5331.841 | 5438.856 | +2.01% | 153.397 | 60.239 |
| S2 → S3 | 4404.841 | 4309.966 | −2.15% | 217.190 | 217.319 |

로딩 총시간은 start부터 loading-end까지다. 첫 전투 이후 관측 구간을 포함한
entry 총시간은 S2 OFF 9460.536/ON 10474.268 ms, S3 OFF 9063.497/ON 9056.207 ms다.
프레임 최대값에는 loading finish와 첫 전투 프레임을 포함한다.

S2의 60.239 ms는 frame 3636, step 6에서 관측했다. 같은 프레임의 계측된
step 6 CPU 합은 0.225 ms, threaded 자식은 0.127 ms다. 남은 wall gap의 원인은
귀속하지 못했다. GPU/디버거/경합으로 단정하지 않는다. 이 outlier를 제거하지 않았다.

## 콜드 하네스의 범위

매 leg는 새 프로세스, 별도 APPDATA, 빈 프로젝트 shader cache로 시작한다.
driver-global cache는 초기화하지 않았다. 3840×2160 fullscreen, Forward+
Vulkan, RTX 5070이며 실제 스킬 5종과 저장 스냅샷을 적용한다. 신화/수호령은 없다.
S1 gaksi 전투 구간 뒤 S1 podo로 전환하고, 첫 S2 cheongringwi 및 첫 S3 yeonmyo를
측정한다. 두 번째 S1은 전환/활성 프레임/settle을 통과하며, 두 판의 수동 승리를
재현한 실판은 아니다. 입장 소유자는 실제 battle_scene_entry_transition이다.

풀 에셋 fixture는 16,853 파일 / 3,825 import를 시작·종료 시 검증했고 issue 0,
동일 해시다. 원본 receipt:
`D:/tmp/l1_rev1_20260913/fixture_v3/private_copy_receipt.json`.
격리 트리의 에셋 및 import 대상 경로만 task-local 캐시로 구성했다. 이 overlay는
커밋하지 않는다. 본 트리 파일을 편집하거나 다른 실행 트리를 측정 대상으로
사용하지 않았다.

기존 본 트리 에디터/게임 PID 44292/43476은 계속 실행 중이었다. 프로브는
AllowDuringPlay와 BelowNormal을 검증했고 모든 receipt의
`performance_admitted=false`다. 사용자 지시에 따른 회귀 검사용 동시 실행
진단이며, 배타적 성능 인과 증거나 관제탑 실판 수락이 아니다.

## remote-debug 1회 진단

`d1_rev6_debug_off01`은 실제 `--remote-debug tcp://127.0.0.1:6007`로 기동했다.
`remote_connection.json`에 PID 49844의 editor 연결 Established를 보존했다.
같은 소스의 `d1_rev6_off03`과 비교한 전체 프레임 최대 배율은 다음과 같다.

| 전환 | plain OFF ms | remote OFF ms | 배율 |
| --- | ---: | ---: | ---: |
| S1 → S2 | 184.516 | 154.839 | 0.839× |
| S2 → S3 | 221.112 | 230.627 | 1.043× |

프로브 engine exit 0과 측정 완료는 확인했지만 wrapper는 exit 1이다. 커스텀
SceneTree 생성 전 `scene/debugger/scene_debugger.cpp:521 parse_message`에서
`SceneTree::get_singleton()` null 오류 10건이 발생했다. import 오류는 아니다.
따라서 이것은 한 번의 관측 배율일 뿐, 에디터 F5와 동등한 깨끗한 재현이나
2~4배 가설 확인이 아니다. 오류를 숨기거나 재시도로 좋은 배율을 선택하지 않았다.

## 검사와 남겨 둔 결과

- 커서 foreign-owner/유한 폴백, Stage 2 dispatch, flare/orb 픽셀 바이트,
  monkey 경로 및 RNG, 광장 골드 37→91 갱신 smoke: wrapper exit 0.
- 기존 monkey 이벤트, orb static cache, ResourceLoader import/terminal 소유권,
  variant skillcard art, Arachne web retirement smoke: wrapper exit 0.
- 최종 touched warning scan 20개: 경고/serious 오류 0, exit 0 (`warning_final.txt`).
- 최종 headless load: graceful shutdown terminal, exit 0 (`headless_final.txt`).
- 범위 내 `git diff --check`: exit 0. 전체 트리 검사는 미커밋 fixture의
  `godot/assets/fonts/NanumBrushScript-OFL.txt` 2/24행 trailing whitespace로
  exit 1이다. 해당 라이선스/에셋은 수정하거나 커밋하지 않았다.
- 최종 Vulkan `d1_rev6_on05/stage2.png`를 확인했다. 렌더링 경로에서 배경/보스/카드/
  Viper 다섯 스킬과 pillar를 확인했다. 픽셀 바이트 비교는 합성 flare/orb 원자에 한정된다.
- 확장 `battle_boot_resource_prewarm_smoke`는 runtime-perk-overlay의 stage 번호/
  stamp/idempotence assertion 8건이 남아 RED다. 해당 renderer와 기존 테스트는
  기준 `6da66f10`과 동일하다. 관련 Stage 2 dispatch는 별도 smoke에서 GREEN이다.
  전체 부트 suite GREEN으로 대체 표기하지 않는다.
- ObjectDB 경고는 전체 게임에서 개별 객체 원인이 미분류다. native 최소 재현과
  Guardian Spring 종료 크래시는 [별건 문서](l1_shutdown_incidents_20260913.md)에
  남겼다. 이 후보는 해당 문제의 수정이나 종료 수락을 포함하지 않는다.

모든 중간 leg도 같은 증거 루트에 보존했다. `off01`은 출력 경로 isolation 규약
위반으로 측정 전 실패했다. ON01의 412.083 ms(resolve 병목), ON02의 34.355 ms와
로딩 7906.075 ms, ON04의 pillar 9.286 ms 및 로딩 7523.201 ms도 삭제하지 않았다.
최종 ON05는 gold 읽기 분리 후의 소스이며 OFF04와 소스 해시가 같다. ON03과
ON04 사이의 로딩 대기 변동을 평균으로 가리거나 최종 수락 표본으로 섞지 않았다.

## 재실행

격리 트리에서 아래 명령을 순차 실행한다. 출력 폴더는 신규 고유 경로여야 한다.
`-DiagnosticDuringPlay`는 회귀 진단이며 실판 수락 권한을 부여하지 않는다.

```powershell
./godot/tools/run_l1_cold_transition_probe.ps1 -OutputRoot D:/tmp/l1_rev1b_repeat/d1_rev6_on -LoadoutPath D:/tmp/l1_prewarm_20260913/real_loadout.json -Seconds 10 -DiagnosticDuringPlay
./godot/tools/run_l1_cold_transition_probe.ps1 -OutputRoot D:/tmp/l1_rev1b_repeat/d1_rev6_off -LoadoutPath D:/tmp/l1_prewarm_20260913/real_loadout.json -Seconds 10 -DiagnosticDuringPlay -Reverse
py -3.12 godot/tools/analyze_l1_rev1b.py --off D:/tmp/l1_rev1b_repeat/d1_rev6_off --on D:/tmp/l1_rev1b_repeat/d1_rev6_on --reverse D:/tmp/l1_rev1b_repeat/d1_rev6_off --output D:/tmp/l1_rev1b_repeat/regression.json
```

관제탑은 지정한 실판 조건의 `-Watch` 보고서로 전환 단일 프레임 max ≤33 ms를
별도 수락해야 한다. 이 브랜치는 review_pending 후보이며 본 트리에 통합하거나
원격으로 push하지 않는다.
