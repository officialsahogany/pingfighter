# FB23-C rev1 CI 제목 씰 정합성 회신

기준 `86b24bb23cb36a98333211c3e6dbdbec3ce81f9e` (`60f54f491` 후손).
브랜치 `codex/fb23-c-title-seal-20260908`.
격리 트리 `D:/codex_tmp/bosspong_fb23_c_title_seal_86b24bb23`.
관제탑 착지 대상이며 본 트리 수정·통합·푸시는 하지 않는다.

## 원인

**1층 제목 arm 호출 누락이 아니라, 이관 전 API를 검사한 씰의 불일치다.**
`b1f90ecce`가 `get_run_intro_title_visual_model()`을 빈 호환 hook으로 바꾸고
첫 제목을 공통 `floor_reveal_state`로 이관했다. `60f54f491`은 그
`begin_new_run_map()` 안의 `begin_if_needed(1, 0)` 호출을 그대로 유지하면서
제목 뒤 경로 발사를 첫 노드 자동 도착으로 바꿨다.

기존 cloud-contract 씰의 `_new_flow()`는 승리 후 API인 `begin_vertical_slice()`를
호출한 뒤 폐기된 ambient hook의 active/target/progress를 기대했다.
승리 후 이 시계를 되살리면 새 런 제목을 다시 재생하는 잘못된 수리가 된다.

수정 전 런타임·테스트·도구 diff가 없는 격리 HEAD에서 다음 **3개 단언**을 재현했다.
제보에 언급된 추가 한 건은 이 기준 HEAD에서는 재현되지 않았다.

```text
a fresh floor-1 run must arm the run-start title window
the run-start title must name floor one
the run-start title progress must advance on the ambient clock
Smoke summary: PASS=0 FAIL=1 TOTAL=1
FB23C_REV1_VALIDATION gate=Smoke exit=1 caller_priority_restored=Normal
```

증거: `D:/tmp/fb23_c_title_seal/baseline.log`.
소스/import 일치 캐시만 준비했으며, 해시 검증한 hydration의 missing은 0이다.
에디터 import를 병행 실행하지 않았다.

## 변경

- [층 진입 제목 계약](tower_floor_entry_title_contract.md)에 생산 진입 API,
  공통 시계, 암전/가시화 경계, 구름 공개와 제목의 차이, 승리 후 재생 금지를 명시했다.
- cloud-contract 씰은 실제 `prepare_new_run_map` → `begin_new_run_map`에서 arm을 만들고,
  가시화 전 시간 정지, 암전 중 시작 거부, 가시화 후 정확히 2초,
  첫 노드 1회 도착과 RNG 보존, 첫 승리 후 재생 없음을 검사한다.
- 첫 제목은 `target_floor == revealed_floor == 1`이다. 제목 진행 중에도 잠긴
  상층 구름 벽 전체 상태가 같음을 검사하여 기존 차폐 의도를 유지했다.
- C 전용 래퍼의 기본 Smoke 및 Warning 목록에 cloud-contract 씰을 추가했다.
  기존 CI/pre-push 등록은 양쪽 그대로 유지했다.
- 런타임·지도 draw·제목 아트/모션·부트 `new_run_map.prepare`에는 최종 diff가 없다.

## 반증과 검증

생산 arm 한 줄을 제거한 역픽스처는 새 arm, 가시화 전 pending 유지,
renderer의 active 모델, 1초 midpoint 단언 **4개**로 RED가 됐다.
`reverse_final.log`: `PASS=0 FAIL=1 TOTAL=1`, wrapper exit 1.
생산 호출을 복원한 파일 SHA-256은 변경 전과 완전히 같다:
`397B9C6210A207EC35867DBEEA04258747FADAC4E3430450CCD420163C286F9B`.

`final_smoke.log`: `Smoke summary: PASS=3 FAIL=0 TOTAL=3`, wrapper exit 0.
기존 vertical-slice 및 실제 floor-entry-title production 씰과 수정한 cloud-contract를
기본 목록으로 함께 실행했다. 자식 BelowNormal 검증 6프로세스/254회.

```text
[FB23CNewRun] prologue_to_map=true floor1_visible_frames=120 route_aim_before_first_combat=0 first_combat_transitions=1
[FloorEntryNegativePaths] skip_count=2 hitch_count=4 rng_unchanged=true
[FB23CFirstTitle] skip=true route_aim=false first_combat_transitions=1 rng_unchanged=true
[FB23CTitleSeal] owner=floor_reveal_state visible_window=2s upper_clouds=unchanged arrivals=1 victory_title_replay=false
```

| 최종 게이트 | 결과와 terminal | 증거 |
| --- | --- | --- |
| Warning | 8/8, `Godot warning scan passed with no GDScript warnings.`, wrapper exit 0 | `warning.log` |
| Load | `Godot headless load check passed.`, wrapper exit 0 | `load.log` |
| Vulkan new_run | `feedback23_c_production_qa: ok case=new_run`, wrapper exit 0 | `qa.log` |

경고·로드·QA의 자식 BelowNormal 검증은 각각 2프로세스/24회, 2프로세스/213회,
2프로세스/723회이며 모든 wrapper가 호출자 우선순위를 Normal로 복원했다.
각 실행 전 레인 플래그 부재를 확인했고 다른 세션을 종료하지 않았다.

실창 증거 디렉터리:
`D:/tmp/fb23_c_title_seal/qa/new_run_39340_20260907221410197`.
2020×1246 Vulkan 캡처 `first_map_title.png`에서 **1층 홍진 어귀** 제목을,
`first_node_combat.png`에서 첫 노드 도착 후 **플레이어 서브** 대기를 직접 확인했다.
`result.json`은 failures 0, title_starts 1, obscured_frames 0,
route_aim_before_first_combat 0, selector_launched false를 기록했다.
제목은 실제 클릭 한 번으로 0.906171초에 스킵됐고 도착 노드는 `floor_01_gatekeeper`다.
스킵 없는 정확한 2초 창은 위 production/cloud-contract smoke가 별도로 검증했다.

병행 프로세스가 있는 이 QA의 first_map_max_frame_ms 148.73은 성능 승인값이 아니다.
지도 첫 draw 및 부트 `new_run_map.prepare` 범위는 변경하지 않았다.
QA 로그의 기존 unknown preset/module 경고와 종료 ObjectDB 경고를 유지했다.
기존 QA의 수호샘 host 종료 우회도 그대로이며 생산 수리로 주장하지 않는다.

기존 production fixture의 종료 ObjectDB 경고 및 의도적 flow-active 거부 경고는
별도 보존했다. wrapper 종료/terminal을 판정자로 사용했으며 zero-leak 또는
nightly 전체 스위트 완료·성능 승인을 주장하지 않는다.
