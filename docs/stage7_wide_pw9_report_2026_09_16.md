# PW-9 스테이지 7 아카무 — 층 배치 구현 보고 (2026-09-16)

상태: **review_pending**. 지정 격리 브랜치의 구현·검증 후보이며 착지는 관제탑 소관이다.

- 기준선: `440806ef86383e228ae97cec2c35246f8a7684ef`
- 트리: `C:/codex_gate_trees/m6_highlight_20260911`
- 브랜치: `codex/stage7-wide-20260916`
- 대상: 아카무 리고, 데스크톱 1334×750 / 모바일 폭 760.
- 본 트리 읽기만 수행. 자산·캐시·기존 `LEGENDARY_ITEM_TEMPLATE.md` 변경은 커밋 제외. 통합·푸시 없음.

## 구현

1. 공용 정책 폭을 분신 owner까지 전달한다. 분신 전개 간격은 기존 90/60/120을 폭 비율로 늘리고, 이동 오른쪽 한계와 반사를 실제 폭으로 계산한다. 분신 크기 110×96, 벽 여백 10, 속도·RNG 호출 순서는 유지한다.
2. 수리검 퇴장 판정은 실제 폭/높이를 사용한다. 오른쪽 확장 영역에서 조기에 소멸하던 경로를 수정했다. 구름 중앙 돌진·탈출·스타포인트의 기존 동적 경계는 유지하고 폴백을 공용 정책으로 모았다.
3. 구름·잔상 호스트는 논리 폭/높이를 전달받고, `game_offset + render_scale`을 한 번 적용한다. 재사용 때 1334→760 축소도 갱신한다. 구름 상태 소멸/비활성/알파 0에서는 기존 detached host를 명시적으로 정리한다.
4. 와이드 각성 암전·중앙 글자·극정호신 타이머가 전체 폭을 사용한다. 타이머는 상단 띠 아래로 내린다. 보스 전신 사각형은 와이드에서 위쪽 y≥49를 보장하며 상태 표시도 같은 만큼 이동한다. 보스 충돌 열 49·스프라이트 크기·모바일 그림 위치는 유지한다.
5. 기둥 폭 0에서 사라지던 스킬 카드를 공용 부유 카드 배치로 연결했다. 기본 3장, 각성 후 4장과 상단 회피 영역을 검증했다. 카드 프리웜은 기존 임포트 캐시를 우선 사용한다.
6. 인트로 영상 호스트도 owner의 실제 폭으로 배치한다. 배경은 기준선의 공용 미러 스트립·내부 테두리 스킵·세로 여백 0 경로를 유지한다. 사이드 장식은 남는 레터박스에만 그려지고 와이드 중앙에 추가 틀을 만들지 않는다.

리터럴 감사: Stage 7의 좌표용 760/380/680/700/25는 공용 정책·owner 값으로 정리했다. 남은 25는 입자 속도, 시간 주파수, 색상 채널이며 열 좌표가 아니다. 원본 풋프린트 설명 주석의 700/680은 유지했다. 공용 이동 배율·로프 클램프·보스 오브 반사 코드는 변경하지 않았다.

## GREEN

| 검증 | 결과 |
| --- | --- |
| 신규 geometry / mobile parity / guard rate | 각각 wrapper exit 0, terminal ok |
| 최종 수정 경로 9종 | `PASS=9 FAIL=0`, wrapper exit 0 |
| 공통 폭/축약 컨텍스트/바닥/보스 로프/HUD 공 반사 | `PASS=5 FAIL=0`, wrapper exit 0 |
| Stage 7 기존·신규 39종 탐색 | 최초 28 GREEN / 11 RED. 기존 source-shape 검사 1개를 새 동적 이름으로 개정하고 재검증 GREEN. 나머지 10개는 기준선에서도 동일 실패 |
| touched/new GDScript | 24개 경고 없음, wrapper exit 0 |
| 최종 headless load | `Godot headless load check passed.`, exit 0 |
| Vulkan 전투 | 1920×1080·3838×2157 각 9장, 최종 각 wrapper exit 0 |
| Vulkan clip | 두 해상도 × 구름/잔상, 모두 누출 0 및 음성 대조 검출 |
| 모바일 Vulkan | 기준선/후보 PNG 바이트와 RGBA 일치, 각각 exit 0 |
| agent harness / scoped diff | `agent harness verification: ok`, diff check 통과 |
| CI/pre-push inventory | staged tree 검사: 595종, missing 5 / allowed 5 / new 0 / stale 0 / errors 0, exit 0 |

[최종 9종 로그](qa_evidence/stage7_wide_pw9_2026_09_16/final_green.txt), [전체 탐색](qa_evidence/stage7_wide_pw9_2026_09_16/all_smokes.txt), [경고 검사](qa_evidence/stage7_wide_pw9_2026_09_16/warnings_final.txt), [headless](qa_evidence/stage7_wide_pw9_2026_09_16/headless_final.txt).

[공통 회귀 5종](qa_evidence/stage7_wide_pw9_2026_09_16/common_regressions.txt), [CI/pre-push inventory](qa_evidence/stage7_wide_pw9_2026_09_16/inventory.txt). Inventory의 허용 누락 5종은 기존 allowlist의 다른 배치 항목이며 이번 Stage 7 추가 3종은 양쪽 목록에 모두 등록했다.

### 가드율

Champion AI/예측/물리의 기존 Stage 1 하네스에 Stage 7을 주입했다. 시드 20260915, 각 200랠리, timeout 모두 0.

| 조건 | 가드 | 가드율 |
| --- | ---: | ---: |
| 모바일 760 | 176/200 | 88.0% |
| 1334 정책 배율 | 173/200 | **86.5%** |
| 1334 로프 포함 | 164/200 | **82.0%** |
| 1334 배율 제거 대조 | 136/200 | 68.0% |

와이드 두 조건은 84%±5 수용 범위다. 기믹 전체를 켠 실전 승률이 아니라 동일 첫 접근 표본의 수비율이다. [원자료](qa_evidence/stage7_wide_pw9_2026_09_16/guard.json)

## RED 반증

- 분신 오른쪽 경계를 일시적으로 기본 760으로 돌렸을 때 오른쪽 확장 이동/벽 반사 검사가 실패했다. wrapper exit 1, `PASS=0 FAIL=1`.
- 수리검 오른쪽 퇴장 경계를 일시적으로 기본 760으로 돌렸을 때 확장 영역 생존/퇴장 검사가 실패했다. wrapper exit 1, `PASS=0 FAIL=1`.
- 두 임시 패치는 focused apply_patch로 복원하고 최종 geometry GREEN을 확인했다. [분신](qa_evidence/stage7_wide_pw9_2026_09_16/reverse_clone.txt), [수리검](qa_evidence/stage7_wide_pw9_2026_09_16/reverse_shuriken.txt).

실제 GPU 클립 대조는 전장 외곽 1 framebuffer px 래스터 허용 범위를 제외해 측정했다.

| 해상도 / FX | 정상 외부 픽셀 | 클립 해제 | 복원 | 옛 760 너머 표시 픽셀 |
| --- | ---: | ---: | ---: | ---: |
| 1920×1080 구름 | 0 | 38,025 | 0 | 117,918 |
| 1920×1080 잔상 | 0 | 1,972 | 0 | 6,205 |
| 3838×2157 구름 | 0 | 86,418 | 0 | 541,168 |
| 3838×2157 잔상 | 0 | 9,053 | 0 | 30,859 |

[1920 clip JSON](qa_evidence/stage7_wide_pw9_2026_09_16/1920x1080_clip.json), [3838 clip JSON](qa_evidence/stage7_wide_pw9_2026_09_16/3838x2157_clip.json).

## 캡처와 모바일 씰

Godot 4.6.2 / Vulkan 1.4.325 / Forward Mobile / RTX 5070. 실제 Main scene 부팅·프리웜 후 production state/update/draw/FX 경로를 사용했고, QA가 시각·기믹 시작을 제어했다.

각 해상도에서 서브→랠리→분신/수리검→구름→탈출→각성→극정호신 정지→극정호신→정리 9장을 저장했다. 전신 사각형과 카드 트레이의 상단 띠 가림 면적은 전부 0이다. 실제 영상 호스트 크기도 같은 전장 크기임을 확인했다.

| 해상도 | 서브 | 랠리 | 분신/수리검 | 구름 | 기하 |
| --- | --- | --- | --- | --- | --- |
| 1920×1080 | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/1920x1080_serve.png) | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/1920x1080_rally.png) | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/1920x1080_clones_shuriken.png) | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/1920x1080_cloud.png) | [JSON](qa_evidence/stage7_wide_pw9_2026_09_16/1920x1080_geometry.json) |
| 3838×2157 | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/3838x2157_serve.png) | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/3838x2157_rally.png) | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/3838x2157_clones_shuriken.png) | [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/3838x2157_cloud.png) | [JSON](qa_evidence/stage7_wide_pw9_2026_09_16/3838x2157_geometry.json) |

전체 18장은 지정 트리 `godot/.godot/pw9_stage7/captures/`에 있다. 대표 8장·모바일 1장·기하·로그·SHA-256 [manifest](qa_evidence/stage7_wide_pw9_2026_09_16/manifest.json)를 함께 커밋한다.

모바일:

- 1200tick / 60 snapshot, 시드 20260916. 기준선 소스는 `git show 440806ef8`로 task cache에 추출했다.
- 상태 SHA-256 `36230c983a4bd9aba7b234a1899ac19ffe6d89c2815c7e089cc8e3df8cfc2954`, 최종 RNG `-1387193619824545880` 일치.
- 바닥·보스·분신·수리검·구름·극정호신 글자/타이머의 760 Vulkan 비교. 보스 프레임과 구름의 인스턴스 ID 기반 시드만 QA에서 고정했다.
- RGBA hex SHA-256 `8f06c645b78e744ce21f4661f96bffb64a3ac008a0bfbfd1902c75c80e542a18`; PNG도 바이트 동일. [PNG](qa_evidence/stage7_wide_pw9_2026_09_16/mobile_760.png).

## 캐시와 기존 RED

원본 실파일 또는 LFS 포인터의 SHA-256/크기를 본 트리 실파일과 대조하고, `.import`는 LF 정규화 해시(원시 해시도 기록)로 대조했다. 현재 기준선의 Stage 7 원본은 23개, 선언 캐시/MD5는 46개다. 누락 23개를 보충했다. 아카무 맵 아이콘의 누락 MD5 1개도 같은 방식으로 보충했다. 합계 24원본/48캐시의 최종 해시가 donor와 일치한다. [해시 영수증](qa_evidence/stage7_wide_pw9_2026_09_16/cache_hashes.json)

사용자 사전 집계의 donor Stage 7 캐시 50개에는 현재 기준선에 원본·import가 없는 구형 `stage7_akamu_bgm.ogg`와 무방향 `stage7_akamu_boss_dash.png` 4개도 포함돼 있다. 이 4개는 복사하지 않았다. 소스 자산·import 수정, headless import, 본 트리 편집, 사용자 게임/편집기 종료는 하지 않았다.

기준선 코드로 재현한 10개 RED는 이번 후보에서 고치지 않았다. [기준선 비교 로그](qa_evidence/stage7_wide_pw9_2026_09_16/baseline_failures.txt)

| 기존 테스트 | 기준선에서도 재현한 실패 |
| --- | --- |
| golden_clone_starpoint | drop-only runtime cleanup 기대 |
| pillar_field_art | LFS 포인터를 원본 PNG로 직접 디코드 |
| prebattle_live_frame | RegistryProbe의 request_threaded_script 누락 |
| result_scene / slice6_result_loading | 원본 PNG 직접 디코드 오류 |
| slice2 | slow/gauge owner fixture 경로 불일치 |
| slice3 | bounce_auxiliary_boss_paddle 메서드 불일치 |
| slice5 / superspeed_dash_parity | 이전 각성·대시/hold fixture 기대 |
| sprite_runtime | 오래된 프리웜 단계 수 기대 |

## 한계와 미실행

- 3838 전투 QA 한 번은 terminal ok 이후 엔진 종료 중 Shader/RID leak과 native crash가 발생했다. 원인은 확정하지 않았다. 해당 로그를 보존했으며 동일 해상도 재실행은 모든 장면과 wrapper exit 0을 통과했다.
- 최종 전투 종료의 ObjectDB leak 경고와 공용 Smasher 프리웜 unknown preset 경고는 남는다. 무경고 실행으로 보고하지 않는다. [종료 재실행 로그](qa_evidence/stage7_wide_pw9_2026_09_16/battle_3838_retry.txt)
- 모바일은 데스크톱 Vulkan에서 폭 760의 결정적 경로를 비교했다. 실제 Android/iOS, 전체 HUD 및 모든 시간 의존 FX의 바이트 동등성은 미검증이다.
- 전체 nightly·전체 warning scan·혼잡 없는 성능 인과 측정은 미실행이다. 테스트 준비 오류로 전체 suite가 잠시 시작된 실행은 즉시 중단했으며 검증 실적으로 세지 않는다.
- 모든 routine wrapper는 AllowDuringPlay, 검증된 BelowNormal, 고유 로그, finally 우선순위 복구를 사용했다.

## 재현

지정 트리의 `godot/`에서:

```powershell
./tools/run_smoke_tests.ps1 -Tests @('res://tests/stage7_wide_geometry_smoke.gd','res://tests/stage7_wide_mobile_parity_smoke.gd','res://tests/stage7_wide_boss_guard_rate_smoke.gd')
./tools/run_stage7_wide_vulkan_qa.ps1 -Mode battle
./tools/run_stage7_wide_vulkan_qa.ps1 -Mode clip
./tools/run_stage7_wide_vulkan_qa.ps1 -Mode mobile -Tag baseline
./tools/run_stage7_wide_vulkan_qa.ps1 -Mode mobile -Tag candidate
./tools/run_headless_load_check.ps1
./tools/verify_focused_smoke_inventory.ps1 -Treeish HEAD
```
