# 피드백24 E — 격리 후보 구현·검증 보고

2026-09-11. 브랜치 `claude/fb24-e-fx-20260911`.
기준선 `17b5f0210c9a51a42245f89e1b257b06c34ee79e`(시작 시 최신 HEAD, `e31fc8cbd` 포함).
작업 트리 `C:/codex_gate_trees/fb24_e_fx_20260911`. 본 트리 편집·통합·푸시 없음.

## 결과와 검증 경계

E1~E3 구현과 집중 기능·Vulkan 검증은 GREEN이다. 전체 프리웜/하네스 씰은 아래의
기준선 결함 때문에 RED이므로 전체 게이트 GREEN이나 착지를 주장하지 않는다.

| 게이트 | 실제 종료 코드 / 결과 |
| --- | --- |
| 최종 집중 스모크 묶음 | 0, PASS=5 FAIL=0 TOTAL=5 |
| E1 생산 렌더러/호스트 경로 | 277 통과, 0 실패 |
| E3 생산 디스패처/전광판 상태 | 44 통과, 0 실패 |
| 기존 무혼 보상 / 샘터 FX / 부트 | 각각 9/0, 178 assertions, `stutter_b_boot_warmup_smoke: ok` |
| E1·E2 Vulkan | 0, `tower_guardian_spring_ritual_fx_visual_qa: ok` |
| E3 Vulkan | 0, `feedback24_e_ember_visual_qa: ok` |
| 접촉 GDScript 경고 스캔 | 0, 15개 파일, 경고 없음 |
| headless load | 0, `Godot headless load check passed.` |
| 범위 한정 diff check | 0 |
| CI/pre-push 스모크 목록 | 각각 469개, 차이 없음 |
| 전체 PSO prewarmer / shader coverage 씰 | 1, 기준선의 메뉴 셰이더 소유자 누락 |
| 하네스 검증 | 1, 기준선의 저장소 관리 소유 파일·문서 라우트 누락 2건 |

최종 로그는 `E:/codex_tmp/fb24_e_suite_final.log`, `fb24_e_warning_verified.log`,
`fb24_e_load.log`, `fb24_e_spring_vulkan_final.log`, `fb24_e_ember_vulkan_final.log`에 있다.
전체 nightly는 실행하지 않았다. 성능 인과 실험이나 실제 플레이 전체 런 완료를 주장하지 않는다.

## E1 — 원점 누출 원인과 수리

확정한 직접 원인은 후보 (d)의 **두 ripple Sprite2D 위치 미배치**다. 기존 `_layout()`은
이 둘의 회전만 설정했고 `_push_ripple()`도 크기·색만 바꿨다. 새 `_layout()`은 둘 다
석상 중심에 고정한다. 중심 `(380,330)`, 캔버스 오프셋 `(97,61)`에서 모든 페이즈
ascend/reveal/confirm/absorb/impact의 첫 3개 관찰 프레임에 두 파문의 전역 위치가
`(477,391)`임을 생산 renderer `_draw` 경로로 기록했다. Sprite AABB·원점 거리도 검사한다.

| 후보 | 확인 내용 / 처분 |
| --- | --- |
| (a) center 기본값 0 | 생산 호출자는 center를 제공한다. 정상 경로에서 누락을 관찰하지 않았다. 누락·비Vector2·NAN 입력은 이제 숨김/리셋으로 종료한다. ZERO 기본값만 복원한 역방향에서 누락 입력 검사가 실패했다. |
| (b) 분리된 deferred 재부모 | 잘못된 부모에서 먼저 보일 가능성을 제거했다. 대기 중 숨김, 하나의 deferred 바인딩 함수 안에서 remove/add/sync를 연속 실행한다. draw 안에서 트리를 수정하지 않으며 첫 3프레임 검사에서 잘못된 부모의 visible 관찰은 0이다. 원래 신고의 직접 원인으로 단정하지 않는다. |
| (c) 전역 파티클 | 기존 발생 함수의 위치 지정 후 방출 순서를 유지하고 local_coords=true로 캔버스 이동과 함께 움직이게 했다. 이 배치에서 별도의 원점 파티클 잔상을 재현한 것은 아니다. 실제 GPU 결과는 Vulkan 캡처/퇴장 차분으로 보완한다. |
| (d) Sprite 레이아웃 | ripple 2개의 누락을 확정. 해당 한 줄을 ZERO로 되돌린 역방향에서 E1 60개 검사가 실패한다. |

`fb24_e_reverse.log`: 파문 ZERO 사본 E1 PASS=217 FAIL=60, wrapper exit 1.
`fb24_e_center_reverse.log`: center ZERO 기본값 사본 PASS=276 FAIL=1, wrapper exit 1.
임시 역방향 패치는 모두 복원했고 최종 정상 묶음을 다시 통과했다.

## E2 — 확인 패널의 FX 제외 영역

확인 패널은 부모 `_draw`, FX는 자식이어서 전류가 문구 위에 합성됐다. 호스트를
석상 뒤로 보내지 않고 베일·전류·인장·파문·파티클 전부에 동일한 제외 rect를 전달한다.
캔버스/뷰포트 변환으로 framebuffer px로 바꾼 rect를 `FRAGCOORD`와 비교한다.
기존 패널 채움 알파 0.96을 유지한다.

실창 Vulkan, 캔버스 1.25배, 실제 render target 950×938에서 문구 영역 ON/OFF 평균 차분
**0.000000 < 0.02**, 대비 **17.073909:1 >= 4.5:1**. 클립을 끈 동일 경로의 역방향 차분은
**0.087097 > 0.02**였다. FX 추가 픽셀 95014, 종료 후 잔류 픽셀 0, burst 2.
기존 캡처 도구가 번역 문구를 비워둔 문제도 수정하여 실제 생산 번역 키의 문구·버튼을 측정했다.
초기 빈 패널 대비 실패 로그는 `fb24_e_spring_vulkan.log`에 보존했다.

캡처 디렉터리: 작업 트리의 `godot/.godot/codex_captures/tower_guardian_spring_ritual_fx/`.

- `fb24_e1_start_first_frames_vulkan.png`: 시작 전체 화면.
- `fb24_e1_origin_128_vulkan.png`: 좌상단 128×128 원본 크롭.
- `fb24_e2_confirm_on_vulkan.png`: CONFIRM 전체 화면, E1/E2 공유.
- `fb24_e2_confirm_off_vulkan.png`, `fb24_e2_confirm_diff_vulkan.png`: 동일 문구 영역 OFF/차분.
- `fb24_e2_clip_disabled_reverse_vulkan.png`: 클립 해제 역방향.
- `contact_sheet_vulkan.png`: 전체 페이즈 및 퇴장 묶음.

## E3 — 보스 불씨에서 무혼으로

새 `ember_victory_fx_host.gd`가 화면 공간 FX를 소유하고, `scoreboard_state`가 기존 승리
handoff/스킵/콜백 수명을 소유한다. 디스패처는 불씨 모드에서 전용 transform을 호출한다.
실제 경제 결제는 기존 A7 경로이며 `record.boss_ember_total == amount == win_goal`을 확인한다.
0~0.6초 N개 빈 슬롯 점등, 0.6~1.7초 고정 산술 베지어 비행, 1.7~2.4초 무혼 불꽃·+N 팝이다.
게임 RNG를 소비하지 않는다. 결제는 즉시, 좌상단 잔액 표시만 1.7초까지 지연하며 스킵은 즉시 완료한다.
비불씨 subtraction 경로는 유지한다. B5가 숨기는 보상 오버레이 이전에 콜백이 끝난다.

기존 불꽃/헤일로/불티 조각을 재사용한다. 꼬리는 GPUParticles2D 한 호스트, 수렴 플래시는
베이크 헤일로, 숫자 팝은 Tween이다. 밝은 한지 위의 무혼 아이콘은 일반 알파 합성과 두 색
불꽃 조각으로 보존하고, 빛은 ADD 셰이더로 합성한다. 새 fragment는 이미 texture×tint인
COLOR를 사용하여 알파를 두 번 곱하지 않는다.

부트의 runtime overlay node 사다리에서 생성·캔버스 부착하고, goal 바인딩 시 필요한 풀 크기를
확보한다. draw 경로는 기존 풀의 레이아웃/유니폼만 갱신한다. 두 새 셰이더는 PSO step30에
등록·실제 draw 연결했다. 공유 detached FX registry와 scoreboard reset/PREDELETE가
스코프 정리·파티클 중지·Tween 해제를 소유한다.

E3 스모크는 N=7/9, 실제 활성 flame Sprite 수, 2.399초 미완료/2.4초 콜백 1회,
중복 결제 방지, 스킵 즉시 완료, 잔액 표시 전환, 전역 RNG 차등, 공유 cleanup 및 reset의
오래된 콜백 제거, 비불씨 경로를 확인한다. 기존 불씨 제외 경로를 복원한 역방향은
PASS=24 FAIL=20, wrapper exit 1(`fb24_e_reverse.log`)이었다.

실창 Vulkan, 캔버스 1.25배, render target 1200×1125. 실제 전광판/상단 미니판/통화 렌더러와
생산 state/FX를 사용한 장면이다. 배경과 캐릭터 초상은 게임 전체 런의 캡처가 아닌 QA fixture다.
네 장 모두 FX 호스트만 숨긴 동일 화면 대비 기여 픽셀을 확인했다.

| 캡처 | 시각 | FX 기여 픽셀 | 무혼 표시 |
| --- | --- | --- | --- |
| `01_highlight_vulkan.png` | 0.40 | 14281 | 20 |
| `02_flight_vulkan.png` | 1.15 | 16221 | 20 |
| `03_convergence_vulkan.png` | 1.74 | 9921 | 27 |
| `04_number_pop_vulkan.png` | 2.10 | 36100 | 27 |

위치는 작업 트리의 `godot/.godot/codex_captures/feedback24_e_ember/`이다.

## 기준선 실패와 보존

`fb24_e_suite.log`의 전체 7개 묶음은 처음 exit 1이었다. 보상 테스트의 새 산적 배경 import
누락은 동일 source/import 해시의 C 배치 캐시를 씨딩해 해결했고 최종 보상 테스트가 통과했다.
나머지 PSO 두 씰의 유일한 unowned shader는 `main_menu_title_reveal.gdshader`이다.
`git show HEAD`의 기존 coverage 표와 HEAD 셰이더 목록을 직접 비교해 E 변경 이전부터
누락임을 확인했다. 메뉴 셰이더의 프리웜 소유권을 E 범위에서 임의로 만들어 통과시키지 않았다.

하네스는 canonical skill에서 ignored mirror를 생성한 뒤에도 다음 기준선 2건으로 exit 1이다:
`tools/remove_completed_agent_worktree.ps1` 없음, `docs/agent_operating_posture.md`에
`docs/agent_storage_lifecycle.md` 라우트 없음. HEAD 객체 검사도 두 결함을 확인한다.
증거: `E:/codex_tmp/fb24_e_baseline_audit.json`, `fb24_e_harness_after_mirror.log`.

완전 체크아웃을 E에서 C로 옮겼으며 19694개 파일의 SHA256을 대조 후 Git worktree를 repair했다.
현재 C의 임포트 캐시는 복사본이며 hardlink가 아니다. 씨딩은 source/.import/.md5 hash를 검증했다.
이동 후 Git 필터 때문에 modified로 보이는 비작업 367개 파일은 모두 HEAD와 raw byte가 같음을
별도 검사했다. 이 파일과 캐시는 stage하지 않는다. 정확한 E 변경 경로만 커밋한다.

옛 `E:/codex_tmp/bosspong_fb24_e_fx_20260911` 복사본은 보존했다. 해시 확인 후 요청했던 재귀 삭제를
자동 승인 검토가 정책상 차단했으며 구체적인 이유는 제공하지 않았다. 다른 삭제 수단으로 우회하지 않았다.
현재 검토할 후보는 C 작업 트리이며 E 복사본은 이후 수정·검증을 반영하지 않는다.
