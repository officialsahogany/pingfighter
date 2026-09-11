# 등정 종료 대시보드 rev1 후보 · 2026-09-12

P1~P4 시각 polish를 구현했다. 런 통계·영구 기록·저장 구조는 변경하지 않았다.
후보 착지는 관제탑 담당이다.

- 기준선: `f1b8c9a656943e4580d347a42b9d481ad99fee23` (작업 시작 당시 최신 HEAD, `0fbc8d533` 후손).
- 브랜치: `codex/tower-settlement-dashboard-rev1-20260912`.
- 격리 트리: `E:/codex_tmp/tower_settlement_dashboard_v2_20260912`.
- rev1 지시서의 재사용 허용에 따라 착지된 기존 작업 폴더에서 새 브랜치를 만들었다. 이전 후보 브랜치와 `512f60df1915c564f364882c492fc73de394014f`, 기존 캡처·로그를 보존했다.
- 본 트리 편집·통합·푸시 없음. 기존 승인된 40 GiB 보존 기준 유지; 검증 후 E: 여유 약 50.37 GiB.
- 최종 후보 SHA는 이 보고서를 포함한 커밋으로 최종 응답에 전달한다.

## 변경 파일

| 경로 | 역할 |
|---|---|
| `godot/scripts/tower_ascent/tower_ascent_settlement_renderer.gd` | 헤더/기록 산수 강화, 한지 페이드 띠·타격 인장 부트 조각, 보스 지도 아이콘 프리웜/표시, 빈 문구 중앙 정렬. |
| `godot/scripts/tower_ascent/tower_ascent_settlement_dashboard_model.gd` | 기존 보스 해석기를 재사용해 best_record에 문자열 boss_icon_id 추가. |
| `godot/tests/tower_ascent_settlement_renderer_smoke.gd` | 14종 프리웜, 실제 아이콘/소켓 draw, 이벤트·미상·캐시 누락 부정 레그, 빈 문구 중심, 추가 로드 0 검사. |
| `godot/tools/tower_ascent_phase_d_visual_qa.gd` | 캡처 태그로 전후 증거 분리, 120×90 ROI 채도/PNG 해시 기록, 픽스처의 akamu ID를 실제 akamu_rigo로 교정. |
| `docs/tower_settlement_dashboard_rev1_candidate_20260912.md` | 후보 범위·게이트·전후 비교 보고. |

## P1~P4 결과

**P1:** 헤더 원본 크롭은 `Rect2(48, 40, 1756, 330)`. 상단 70%를 alpha 0.62로 유지하고 나머지 30%만 smoothstep으로 감쇠한다. 24개 띠로 페이드 경계를 나눴다. 제목/부제 뒤에는 부트에서 구운 한지색 조각을 배치해 상하·좌우 끝을 투명하게 페이드한다. 평면 배경 사각형은 추가하지 않았다.

알파/크롭만 강화한 첫 시안은 산수 식별이 좋아졌지만 회색 원본 때문에 평균 채도가 0.191764로 내려갔다. 그 결과도 `rev1_after01`에 보존했다. 최종본은 기존 한지와 맞는 옅은 세피아 변조 `Color(1.0, 0.97, 0.90)`를 함께 적용했다. 채도 수치는 알파·크롭·색조를 합친 결과이며, 식별성은 실창 캡처로 별도 확인했다.

**P2:** 기록 산수는 `Rect2(48, 66, 510, 294)`를 셀 왼쪽 아래에 alpha 0.50로 배치하고, 좌측 52% 유지 후 우측으로 페이드한다. 보스는 기존 roster 및 `resolve_boss_icon_id_for_node`와 지도 경로 매핑으로 해석한다. 14종을 부트에서 로드하고 셀 우측 72×72 옥테 소켓 안에 alpha 0.9로 표시한다. 기록 문자열 영역과 도감 줄은 아이콘 rect와 겹치지 않는다.

이벤트 `event:*`, 미상/빈 ID, 캐시 텍스처 누락이면 보스와 소켓을 함께 생략한다. `boss_icon_id`는 표시용 문자열이며 저장 원본이나 스냅샷 구조에 들어가지 않는다. 이름이 없는 옛 기록의 폴백은 유지한다.

**P3:** 타격 셀만 별도 `strike_seal` 52×52 조각으로 바꿨다. 지름 44px의 옅은 주홍 원형 인장, 6~8px 먹색 두 획(alpha 0.9), 갈라지는 갈필 끝과 1px 금빛 하부 그림자를 부트에서 굽는다. 무공·초식 폴백의 기존 `cross`는 그대로다.

**P4:** 무공·아이템·초식·최고기록 0층의 빈 문구를 MUTED, 기본 15px, 가로/세로 중앙으로 맞췄다. 라벨 아래 29px부터 상하 대칭 여백을 확보해 실제 셀 중심과 문구 rect 중심이 일치한다. 다른 언어는 기존 폰트 측정·줄바꿈·축소 규칙을 유지한다.

**P5:** 금화/무혼 공용 드로어는 수정하지 않았다. 기준선에 이미 착지된 보라 보옥을 그대로 사용하며, 금화의 기존 `scale_factor=1.0, alpha=1.0` 기본 인자와 현재 정산 호출의 호환을 확인했다.

## 게이트와 실제 종료 코드

로그 루트: `godot/.godot/dashboard_rev1_evidence/`.

| 게이트 | 결과 | 증거 |
|---|---|---|
| 포커스 4개 | PASS=4 FAIL=0 TOTAL=4, All Godot smoke tests passed., exit 0 | smoke02.log |
| 새 이벤트 아이콘 반증 | PASS=0 FAIL=1, 기대한 event:sanjeok 소켓 단언만 실패, exit 1 | reverse01.log |
| 반증 뒤 정상 재확인 | PASS=1 FAIL=0, All Godot smoke tests passed., exit 0 | normal_after_reverse.log |
| 변경 스크립트 4개 경고 검사 | no GDScript warnings, exit 0 | warnings01.log |
| 헤드리스 로드 | graceful headless shutdown complete, load check passed., exit 0 | load01.log |
| 변경 전/후 실창 Vulkan | 각각 captures=8, QA passed., exit 0 | baseline_visual01.log / visual02.log |
| 지정 ROI 채도 비교 | PASS=4 FAIL=0, exit 0 | header_comparison.json |
| diff/index/커밋 범위 | 정확한 5개 경로와 blob 해시 확인 | commit_receipt.json |

포커스는 settlement_renderer, run_settlement, phase_d_visual_qa_contract, true_ending이다.
렌더러 씰은 482개 단언을 통과했다. 14종 보스 모델/텍스처, 아이콘 셀 내부·텍스트 비겹침, 실제 draw에서의 이벤트/미상/누락 소켓 생략, 빈 문구 중심 오차 2px 이내, 7개 로케일 문자 경계, 부트 후 반복 draw의 추가 텍스처 로드 0을 포함한다.

반증은 테스트 전용 환경 변수 `TOWER_SETTLEMENT_POLISH_REVERSE=1`로 이벤트 모델에 잘못된 포도대장 아이콘을 주입하여 실제 소켓 그리기가 검출되는지 확인한다. 생산 코드의 임시 토글은 없다.

모든 Godot 검사는 표준 AllowDuringPlay 래퍼, 확인된 BelowNormal, 고유 로그 경로와 finally 우선순위 복원을 사용했다. 사용자 에디터/게임을 종료하지 않았고 import를 실행하지 않았다. 필요한 보스 아이콘은 소스·import 해시가 일치하는 파생 캐시만 준비했다. 별도 Ember 에셋의 메타데이터 불일치 항목은 캐시 복사를 생략했으며, 표준 로드/캡처는 통과했다.

기존 `smasher_void_phantom_writhe`의 unknown preset 경고가 변경 전후 Vulkan 로그에 동일하게 존재한다. 변경 경고 스캔의 GDScript 경고와 구분한다. 전체 nightly·전체 경고 스캔·성능 벤치마크는 실행하지 않았다.

## 캡처 전후 비교

캡처 루트: `godot/.godot/codex_captures/tower_ascent_phase_d/`.

| 종류 | 변경 전 | 최종 |
|---|---|---|
| 풍부한 패배 통계 | rev1_baseline_f1b8c9a65/04_defeat_settlement.png | rev1_after02/04_defeat_settlement.png |
| 진엔딩 | rev1_baseline_f1b8c9a65/06_true_ending_settlement.png | rev1_after02/06_true_ending_settlement.png |
| 빈 사용 통계 | rev1_baseline_f1b8c9a65/07_zero_settlement.png | rev1_after02/07_zero_settlement.png |
| 정적 LOD | rev1_baseline_f1b8c9a65/08_static_settlement.png | rev1_after02/08_static_settlement.png |

760×750 실창 Vulkan 결과를 직접 비교했다. 좌상 산·정자, 우상 달·매화가 더 뚜렷해졌고 제목/부제 가독성을 유지한다. 최고기록에는 아카무 리고/홍련/포도대장 지도 아이콘이 읽히며, 산수가 셀 왼쪽 아래에 보인다. 빈 사용 문구는 같은 중앙 정렬이고 테두리나 다른 셀로 누출되지 않는다. 04와 08의 최종 PNG 해시는 동일하여 정적 LOD와 완료 프레임의 결과가 일치한다.

고정 ROI는 플레이필드 `Rect2i(20, 30, 120, 90)`이며 모든 픽셀의 HSV S를 평균했다. 네 캡처 모두 같은 헤더 영역을 공유한다.

| 평균 채도 | 변경 전 | 최종 | 증가 |
|---|---:|---:|---:|
| 04/06/07/08의 동일 헤더 ROI | 0.222179985 | 0.241735708 | +0.019555723 / +8.80% |

PNG 옆 JSON에 ROI·평균 채도·PNG SHA256을 남긴다. 전후 비교는 이번 기준선에서 새로 캡처했으며, 과거 후보 캡처를 최신 착지본으로 대신 사용하지 않았다.
