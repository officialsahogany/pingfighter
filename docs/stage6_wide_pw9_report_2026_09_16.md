# PW-9 Stage 6 테트리서 — 층 배치 구현 보고

상태: `review_pending`. 지정 격리 브랜치의 구현·검증 후보이며 착지는 관제탑 소관이다.

- 기준선: `03d3ff86069aed7ea6f3a85ed6c412b57f3e985d`
- 트리: `C:/codex_gate_trees/frame_cost_p1_20260911`
- 브랜치: `codex/stage6-wide-20260916`
- 범위: 테트리서 1변형, 데스크톱 1334×750 / 모바일 폭 760.
- 본 트리 편집·통합·푸시 없음. `godot/assets/**` 및 `.godot` 캐시는 커밋 제외.

## 구현과 소유 경계

1. `stage6_tetriser_geometry.gd`가 공용 폭·보스 열 정책을 투영한다. Stage 6 facade가 각 기믹 owner에 폭을 전달하고, 실제 `reset_ball → ball_round_actor_cleanup`도 **인트로 첫 그림 전**에 폭을 설정한다. 첫 서브에서 큐브가 옛 중심 380에 남던 경로를 함께 고쳤다.
2. 큐브의 충돌·그림·레이저 표적·EMP·파편·스타포인트 보상은 `cube.get_center()`를 공유한다. 와이드 중심은 `(667,375)`이다.
3. 테트로미노 스폰 여백·실드 수집 시작 위치는 폭 비율을 쓴다. 낙하·회전 경계, 오른쪽 벽·가드, 스타포인트 이동 경계가 1334까지 도달한다. 격자 셀 20, 벽 두께 80, 큐브 반경 90, 실드 반경 165/접촉 크기 40은 유지한다.
4. 공용 미러 바닥 확장·내부 테두리 스킵·세로 여백 0은 기준선 소유 경로를 유지한다. 폭 0 레터박스에서 사라지던 테트리서 카드 4장은 공용 부유 HUD 배치와 상단 회피 영역을 사용한다.
5. 보스 열 49만으로는 128/256 크기 그림이 상단 띠에 가려졌다. 와이드에서 **그림 전체의 위쪽을 49 이상**으로 배치하고 상태 표시도 같은 만큼 이동한다. 흔들림 포함 검사, 충돌 열·크기 유지, 760 그림 중심 무변이다. 가드도 상단 띠 아래에 둔다.
6. 광선·실드 호스트는 실제 framebuffer 크기의 전장 clip을 유지한다. 축약 컨텍스트의 `game_size`가 없을 때도 `width × render_scale`로 계산한다. 셰이더·새 이미지·입자 아트는 변경하지 않았다.

리터럴 감사: Stage 6의 760/380/680/700 및 보스 열 25는 정책 기본값·owner 값으로 정리했다. 남은 `25.0`은 실드 반사 밀어내기 거리와 게이지 충전/소모 속도이며 열 좌표가 아니다. `0.25`는 시간·알파 계수다. 호스트 프리웜 프리뷰는 정책 기본 760 크기를 유지한다. 공용 AI 이동 배율·로프 클램프·오브 반사 코드는 변경하지 않았다.

## 기능 GREEN

| 검증 | 결과 |
| --- | --- |
| 회귀 스모크 15종 | wrapper exit 0, `PASS=15 FAIL=0` |
| Stage 6 와이드 격자·가드율 | wrapper exit 0, `PASS=2 FAIL=0` |
| 최종 그림 배치 변경 후 격자·모바일·기존 상태 | wrapper exit 0, `PASS=3 FAIL=0` |
| touched/new `.gd` 경고 검사 | 24개 무경고, 최종 변경 3개 재검사 무경고 |
| 최종 headless load | exit 0, `Godot headless load check passed.` |
| 실제 Vulkan 1920×1080 / 3838×2157 | 각 9단계, terminal `stage6_wide_vulkan_qa: ok`, 각각 exit 0 |
| 모바일 Vulkan 기준선/후보 | 각각 exit 0, RGBA 및 PNG 바이트 일치 |
| CI/pre-push inventory | 587개, missing=5/allowed=5/new=0/stale=0/errors=0, exit 0 |
| harness / diff | `agent harness verification: ok`; `git diff --check` 통과 |

15종 범위: Stage 6 grid/mobile/state/wiring/starpoint/beam-crystal/pillar-tetris/visual-prewarm/card-prewarm, all-stages width, shared floor, reduced-context audit, boss-rope bounce, HUD-orb bounce, 기존 Stage 1 가드율. 목록과 terminal은 [회귀 로그](qa_evidence/stage6_wide_pw9_2026_09_16/regression.txt)에 보존했다.

### 가드율: 테트리서, 시드 20260915, 각 200랠리

| 폭/조건 | 성공 | 가드율 | 판정 |
| --- | ---: | ---: | --- |
| 760 | 176/200 | 88% | 기준 비교 |
| 1334 정책 이동 배율 | 172/200 | 86% | 84%±5 수용 |
| 1334 실제 로프 경로 포함 | 164/200 | 82% | 84%±5 수용 |
| 1334 이동 배율 제거 | 136/200 | 68% | 의도한 성능 저하 검출 |

모든 케이스 timeout 0. Champion AI/예측/물리 owner를 사용하는 기존 하네스에 선택적 `stage_id` 인자만 추가했다. 가드율은 기믹을 모두 켠 실전 승률이 아닌 고정 서브 표본의 보스 수비율이다. [원자료](qa_evidence/stage6_wide_pw9_2026_09_16/guard.json)

## 의도한 RED 반증

- `PW9_STAGE6_REVERSE=cube`: production 폭 전달 후 큐브만 760으로 되돌리면 중심·충돌·EMP·보상·레이저 검사가 실패한다. wrapper exit 1, `PASS=0 FAIL=1`.
- `PW9_STAGE6_REVERSE=edge`: 오른쪽 벽 owner만 760으로 되돌리면 끝 좌표 760≠1334를 검출한다. wrapper exit 1, `PASS=0 FAIL=1`.
- 실제 GPU clip 해제 대조: 아래 표처럼 누출 픽셀을 검출하고, clip 복원 후 다시 0이다. 측정은 전장 외곽의 1 framebuffer px 래스터 허용 범위를 제외한다.

| 해상도 | FX | 정상 외부 픽셀 | clip 해제 | 복원 | 옛 760 너머 발광 픽셀 |
| --- | --- | ---: | ---: | ---: | ---: |
| 1920×1080 | 광선 | 0 | 18213 | 0 | 12205 |
| 1920×1080 | 실드 | 0 | 8340 | 0 | 23734 |
| 3838×2157 | 광선 | 0 | 37748 | 0 | 43642 |
| 3838×2157 | 실드 | 0 | 16687 | 0 | 108122 |

## 캡처·기하·모바일 씰

Vulkan 1.4.325 / Godot 4.6.2 / Forward Mobile / RTX 5070. 실제 Main scene 부팅·프리웜 후 production state/update/draw/FX host 경로를 사용했다. QA가 시간과 기믹 시작을 제어한다.

각 해상도의 서브→랠리→격자 조립→설치→실드 수집→활성→광선 충전→발사→정리 9단계를 캡처했다. 보스 **전체 sprite rect**와 카드 트레이의 상단 띠 가림 면적은 모두 0. 첫 서브 큐브 중심 `(667,375)`, 우측 격자 끝 1334, 실제 FX host clip 위치·크기를 JSON에 보존했다.

| 해상도 | 서브 | 랠리 | 격자 | 광선/초인 | 기하 |
| --- | --- | --- | --- | --- | --- |
| 1920×1080 | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/1920x1080_serve.png) | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/1920x1080_rally.png) | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/1920x1080_grid_installed.png) | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/1920x1080_beam_firing.png) | [JSON](qa_evidence/stage6_wide_pw9_2026_09_16/1920x1080_geometry.json) |
| 3838×2157 | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/3838x2157_serve.png) | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/3838x2157_rally.png) | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/3838x2157_grid_installed.png) | [PNG](qa_evidence/stage6_wide_pw9_2026_09_16/3838x2157_beam_firing.png) | [JSON](qa_evidence/stage6_wide_pw9_2026_09_16/3838x2157_geometry.json) |

전체 18장은 지정 트리의 `godot/.godot/pw9_stage6/captures/`에 있다. 대표 8장·모바일 1장·JSON·검증 로그와 SHA-256 manifest는 이 보고서 옆 `qa_evidence/stage6_wide_pw9_2026_09_16/`에 포함한다.

모바일 씰:

- 760 경로 1200tick / 60 snapshot, 시드 20260916. 기준선에서 먼저 채취한 상태 JSON SHA-256 `8657ad31c2eaee36a5abc7e9f1bf16ae51ca23dda68f373e4bc6ce72a7b4ae74`, 최종 RNG state `5278416697942177237` 일치.
- 기준선 Stage 6 소스를 `git show 03d3ff860`으로 task cache에 추출해 같은 760×750 Vulkan 장면을 비교했다. 벽·가드·테트로미노·큐브·실드·레이저의 production 저품질 fallback을 고정해 GPU 입자/벽시계 시간을 배제했다.
- RGBA hex SHA-256 `c516c167c251618341f94fe79be65e2c3b15f900b56b93315fbd0cf2b90d80e7`. PNG 파일 SHA-256도 양쪽 `8f7b4324aae5baa987c042209d749ad2431f0fca8229b8fb5a22e9f5e2e1bcda`로 동일하다. [픽셀 증거](qa_evidence/stage6_wide_pw9_2026_09_16/mobile_760.png)

## 환경·잔여 경고·미실행 범위

- 초기 Vulkan에서 승리 시트의 기존 `.ctex`가 지정 트리 cache에 없었다. 본 트리와 원본 PNG/`.import` 해시 일치를 확인한 뒤 해당 cache 2개만 복사해 해결했다. tracked asset 수정·headless import·편집기 종료 없음.
- 초기 QA 수동 `_exit_tree`/registry 해제로 종료 충돌이 발생했다. QA scene을 실제 `current_scene`으로 등록하고 `ApplicationQuitCoordinator`에 정리를 위임했다. 최종 두 해상도 wrapper exit 0, 종료 crash/RID leak 오류 없음.
- 최종 battle QA 종료에는 `ObjectDB instances leaked at exit` 경고가 남는다. 원인/기준선 여부는 확정하지 않았다. 이것을 무경고 실행으로 분류하지 않으며, `.gd` 경고 검사 통과와 구분한다.
- 공용 Smasher 프리웜의 `WritheEmberMaterial: unknown preset 'smasher_void_phantom_writhe'` 경고도 남는다. 해당 소유 파일은 변경하지 않았다. Inventory의 기존 누락 5건은 기준선 allowlist로 분류되며 Stage 6 신규 3개 smoke는 모두 존재하고 양쪽 목록이 일치한다.
- 모바일 씰은 데스크톱 Vulkan에서 폭 760의 결정적 기믹 경로다. 실제 Android/iOS 장치, 전체 모바일 HUD/시간 의존 FX의 바이트 동등성은 미검증이다.
- 전체 nightly, 전체 warning baseline scan, 혼잡 없는 새 프로세스의 성능 인과 측정은 미실행. 사용자 편집기와 타 작업 세션을 유지했고, routine wrapper는 AllowDuringPlay/BelowNormal/고유 로그/finally 복구로 실행했다.

## 재현 명령

지정 트리의 `godot/`에서:

```powershell
./tools/run_smoke_tests.ps1 -Tests @('res://tests/stage6_wide_grid_smoke.gd','res://tests/stage6_wide_mobile_parity_smoke.gd','res://tests/stage6_wide_boss_guard_rate_smoke.gd')
./tools/run_stage6_wide_vulkan_qa.ps1 -Mode battle
./tools/run_stage6_wide_vulkan_qa.ps1 -Mode clip
./tools/run_stage6_wide_vulkan_qa.ps1 -Mode mobile -Tag baseline
./tools/run_stage6_wide_vulkan_qa.ps1 -Mode mobile -Tag candidate
./tools/run_headless_load_check.ps1
./tools/verify_focused_smoke_inventory.ps1 -Treeish HEAD
```

RED 재현은 `PW9_STAGE6_REVERSE`를 `cube` 또는 `edge`로 임시 지정한 뒤 grid smoke를 실행하고 `finally`에서 이전 환경값을 복원한다. tracked 파일을 되돌리거나 stash할 필요가 없다.
