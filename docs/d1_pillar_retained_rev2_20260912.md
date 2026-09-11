# D1 rev2 후보 — 2026-09-12

실판 성능 판정은 **UNRUN / 미승인**이다. 요구한 전투 창
`pillar_scene + draw.pillar.retained.total <= 1.0ms`를 입증하지 않았다.
기능·픽셀 씰은 통과했지만 기존 검사 4개가 BASELINE RED이므로 전체 검증을
GREEN으로 보고하지 않는다. 본 트리 소스는 편집하지 않았다.

- 브랜치: `codex/d1-pillar-retained-20260912`
- 작업 트리: `E:/codex_tmp/bosspong_d1_pillar_20260912`
- 부모 후보: `76b0cf12c6614d11671e62e574840a371676b98b`
- 증거 루트: `E:/codex_tmp/d1_rev2_evidence_20260912`
- 입력: `D:/tmp/live_play_20260910_loadout/run12.log`
  SHA-256 `28f4a73e5b449db2f290bfdf45a9edc1b79ac5bd027313ba2b86978c2889c86d`.
  NUL 13,627,854바이트를 포함하므로 `rg -a` 및 바이트 파서로 읽었다.
  모든 파싱 창은 `run12_windows.json`에 보존했다. 진단용 필터에는 혼합 창이
  남아 있으므로 사용자가 제시한 전투 창 수치를 이 필터의 평균으로 대체하지 않았다.

## 변경

마우스가 플레이필드 밖에 있다는 이유만으로 매 프레임 인라인 폴백을 켜고
캐시를 지우던 경로를 제거했다. 실제 모달·힌트·컷인·액티브 슬롯 hover는
인라인 순서를 유지하고, 보스 툴팁은 마지막 리테인드 레이어에서 그린다.

정적 레이어는 Callable·인자 스냅샷을 만들기 전에 키를 검사한다. 게이지와
대시의 얇은 레이어들은 프레임당 하나의 소유 컨텍스트를 공유한다. 상단 미니판은
동일 상태에서 인자 생성을 생략하며, 반복되던 상단/필러 레이아웃 계산도 캐시한다.
호스트는 256개 예약 노드 전체 대신 이번/지난 프레임에 사용한 레이어만 방문한다.

공통 S1~S7 필러 외에 액티브 패널·슬롯 아이콘/번호·보스 카드 장식/텍스트를
분리했다. 보스 fill 보간은 매 프레임 한 번 갱신하고, 같은 시각 상태의 명령은
재사용한다. 펄스·게이지·쿨다운·비행 효과는 동적 경로를 유지한다. Lingpet 카드는
기존 동적 렌더러를 별도 순서에 배치하며 카드 내부의 추가 분리는 하지 않았다.
액티브 16슬롯 초과는 하나의 동적 콜백으로 처리한다. S8은 기존 placeholder다.

상단 미니판 의존체인에 있던 `ember_top_mini_row_renderer.gd`의 중복 `frame`
선언도 제거했다. 두 번째 선언의 기존 슬롯 자세 규칙을 유지했다. 이전 소스
픽셀 대조에도 이 파싱 수정은 동일하게 적용했다.

## BattlePerf 창의 계수

각 `[BattlePerf-Samples]` 창에 다음을 출력한다.

| 라벨 | 의미 |
|---|---|
| `draw.pillar.retained.inline_frames sum=... max=... n=...` | 전체 HUD 인라인 프레임 수. 호스트 미준비도 포함 |
| `draw.pillar.retained.static_redraws sum=... max=... n=...` | 정적 CanvasItem의 실제 `_draw` 횟수. 상단 미니판 포함 |
| `draw.pillar.retained.submit avg=...us max=...us n=...` | 부모에서 수행한 리테인드 제출 준비, 키 검사, 인자/컨텍스트 처리 CPU |
| `draw.pillar.retained.total avg=...us max=...us n=...` | 자식 콜백 및 가시성 처리 CPU. 확장한 보스/액티브/미니판 포함 |

계수는 시간 단위로 위장하지 않는다. HUD 프레임의 0도 분모에 포함하며,
HUD 표본이 없는 창은 요청 계수와 submit을 `n=0`으로 표시한다. 창 초기화 뒤
이전 계수를 남기지 않는다. submit은 부모 비용의 부분집합이므로 scene 비용에
다시 더하면 이중 계산이다. `draw.shell.total`은 부모와 자식 CPU를 이미 포함하며,
로그 발행은 자식 계측이 끝난 뒤 수행한다. 이 라벨들은 run12에는 없었으므로
run12의 정확한 폴백 비율을 소급해 단정하지 않는다.

## 검증 영수증

| 게이트 | 결과 / 실제 종료 코드 | 증거 |
|---|---|---|
| 후보 기능 검사 | 10 PASS, 1 BASELINE FAIL / wrapper 1 | `smokes_final.txt` |
| 최종 계수·revision·정상/역방향·hover 검사 | PASS 1/1 / wrapper 0 | `regression_verified.txt` |
| 변경 GDScript 경고 | PASS 36/36 / wrapper 0 | `warnings_verified.txt` |
| 최종 캡처 스크립트 경고 | PASS / wrapper 0 | `warning_capture_final.txt` |
| 헤드리스 로드 | graceful shutdown PASS / wrapper 0 | `headless_final.txt` |
| 최종 Vulkan Mobile 2020x1246 | PASS / engine 0, wrapper 0 | `vulkan_input_sealed_wrapper.txt` |
| 정지 N=60 | 정적 redraw=0, 정적 명령 생성=0, 미니판 명령 생성=0 | `vulkan_input_sealed/*.log` |
| 정상 실행 안의 역방향 12프레임 | 정적 redraw=360 | 같은 로그 |
| 강제 무효화 반증 | 의도한 RED / engine 1, wrapper 1; N=60 정적 draw/build=1800 | `reverse_input_sealed_wrapper.txt` |
| 이전 소스와 픽셀 대조 | 4개 전체 캔버스 모두 차이 0 | `source_pixel_comparison.json` |

픽셀 케이스는 점수/통화·게이지·토큰·스킬 슬롯·쿨다운·보스 상태·액티브 선택·
일반/정적 LOD를 포함한다. 별도 보스 tooltip 쌍과 부모 modal 쌍도 차이 0이고,
hover 해제 및 실제 부스트 활성→숨김→복귀를 검사했다. 이전 렌더 소스 25개를
격리 트리 안에서 임시 적용한 뒤 복원 해시 25/25를 확인했다
(`source_pixel_reverse_receipt.json`). 캡처 자산과 Godot 캐시는 커밋하지 않는다.

캡처의 입력 정책 변경도 기록한다. `vulkan_sealed`는 검사 중 외부 마우스가
이동해 보스 tooltip 영역 18,503픽셀이 달라졌고 wrapper 1이었다. 최종 검사는
실제 Vulkan 창에 표시하는 동일 크기 SubViewport에 입력을 명시적으로 공급한다.
툴팁 표시·해제도 따로 검사하므로 단순히 hover 검사를 없애지 않았다.
또한 콘솔 런처의 우선순위만으로 실제 엔진의 우선순위를 보장할 수 없어,
전용 래퍼가 실제 엔진 PID의 BelowNormal 영수증을 캡처 전에 확인하고 감시한다.
실패한 시도와 모든 시간 표본/이상치는 그대로 보존했다.

BASELINE RED 4개는 별도다. 액티브 mouse 검사의 catalog 등록/tooltip 배선 두
실패는 원본 active renderer로도 동일했다. S2 render-budget 검사의 기존 배경
warning/prewarm 배선 두 실패는 수정하지 않은 배경 소스에서 재현됐다
(`baseline_wiring_smokes.txt`, wrapper 1). S4·S6 prewarm 단계 수 검사는 이전 후보
렌더러로도 동일하게 실패했다 (`baseline_prewarm_smokes.txt`, wrapper 1).
S2·S3의 이번 HUD 함수 분리에 따른 검사 경로는 실제 `draw -> _draw_hud` 위임을
확인하도록 수정했다. nightly/full CI는 실행하지 않았다.

## 성능 판정의 한계

최종 고정 HUD 진단의 OFF1/ON1/ON2/OFF2 평균은 각각
2462.07 / 1523.46 / 1471.79 / 2445.00us였다. ON의 submit은 790.61 / 767.39us,
자식/가시성 total은 633.40 / 606.62us였다. 각 arm은 N=120이며 ON의 inline 및
정적 redraw 합은 각각 0, OFF의 inline 합은 각각 120이다. 전체 원시 표본은
`vulkan_input_sealed/diagnostic_cost.json`에 있다.

이는 정지 Smasher HUD + S3 카드/액티브/미니판 픽스처의 진단이다. run12의
Viper 실판 전투·동일 loadout·같은 디스플레이/콘텐츠 창의 측정이 아니다.
실행 중인 본 트리 게임/에디터와 다른 검증 프로세스를 보존했고, 전용 무경합
성능 레인을 점유하지 않았다. 따라서 이 감소율로 실판 <=1.0ms나 기존 D1의
draw.shell <=9ms / 더블링 감소를 승인하지 않는다. 다음 실판에서는 새 계수와
동일한 전투 창의 부모+자식 합을 함께 비교해야 한다. 아직 성능 수리 완료나
본 트리 landing으로 보고할 수 없는 후보다.
