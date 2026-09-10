# MI-B v3 재제출 — 원경 먹 총량 복구

2026-09-10. 기준 브랜치 `fix/plaza-lingpet-egg-full-roster-test`,
HEAD `41ae986802e05bdc1ce0e813405f5f335009b81f`.
핸드오프 11절에 따라 원경 먹을 수정했다. **승인된 v2 한지는 바이트 그대로
재사용**했으며 새 종이를 생성하거나 보정하지 않았다. 색역 확장은 승인된 상태다.

세 파일 모두 1920×1080이다. 상운, 타이틀, 버튼과 테두리는 포함하지 않는다.

| 최종 산출물 | 형식 |
| --- | --- |
| [plate_paper_1920x1080.png](../../candidate/mi_b_v3/plate_paper_1920x1080.png) | RGB, v2와 파일 해시 동일 |
| [plate_distant_ink_1920x1080.png](../../candidate/mi_b_v3/plate_distant_ink_1920x1080.png) | RGBA, 수정한 원경 |
| [plate_composite_preview_1920x1080.png](../../candidate/mi_b_v3/plate_composite_preview_1920x1080.png) | RGB, 한지와 원경 합본 |

| 측정 항목 | v1 | v2 | v3 |
| --- | ---: | ---: | ---: |
| 정규화 알파 총합 `sum(A8/255)` | 49,796.76 | 9,572.18 | **29,370.72** |
| 피복률 `alpha > 0.02` | 14.95% | 6.74% | **12.39%** |
| 우반 x>=960 최대 알파 | 0.3490 | 0.1490 | **0.2980** |
| 좌/우 알파 총합 비율 | 1.072:1 | 2.212:1 | **2.204:1** |

먹 총합은 v2의 약 **3.07배**, v1의 약 **59.0%**다. 왼쪽 주봉의 높이와
넓은 몸체를 복구하고 오른쪽에는 더 낮고 가벼운 능선을 뒀다. 중앙에도
y880 아래에서 안개와 낮은 산줄기가 이어진다.

| 유지·정정 조건 | v3 실측 |
| --- | --- |
| 상운 사각형 x440~1480, y380~880 | 먹 알파 비영 픽셀 **0**, 합본과 한지 픽셀 일치 |
| 타이틀 x688~1232, y58~284 | 먹 알파 비영 픽셀 **0**, 합본과 한지 픽셀 일치 |
| y700 위 | 먹 알파 비영 픽셀 **0** |
| 좌우 여백의 능선 상단 | 알파 >=0.10 기준 **왼쪽 y716, 오른쪽 y746** |
| 오른쪽 여백 x1481~1919, y700~880 | 최대 알파 **0.215686**, 알파 >=0.20인 픽셀 **106개** |
| y940~1079 버튼 보호 대역 | 평균 **0.022175**, 최대 **0.117647** |
| 실제 버튼 띠 y956~1030, 전폭 | 평균 **0.027418**, 최대 **0.113725** |
| 먹 RGB / 전체 최대 알파 | **#323232 / 89/255 = 0.3490196** — 이전과 같은 8비트 상한 |
| 종이 파일 SHA256 | `d8fcce669079e55f3903598f6c2b5d65155af090ae1bf67ee9d5ce62be7bdf9f` |
| 금색 후보 픽셀 | **0**, 합본의 `R-G>=20 && G-B>=30` 조건으로 검사 |

경계 좌표는 보호를 우선해 **상운 사각형 양끝 포함**으로 처리했다. 따라서
오른쪽 여백은 x1481부터, 중앙의 새 먹은 y881부터 허용한다. 연결 안개와
원경은 y880에서 0으로 시작해 부드럽게 올라온다. 중앙의 최대 알파는
y885에 0.02745, y890에 0.08235, y900에 0.22353이다. y940 아래만 밝은
안개로 덮으므로 높은 좌우 산과 중앙 산줄기를 함께 희석하지 않는다.

내장 **image_gen**으로 v2 원경 생성 원본을 참조해 원경만 한 번 수정 생성했다.
[프롬프트 전문](../../source/mi_b_v3/imagegen_prompt.txt)과
[원본](../../source/mi_b_v3/ink_white_matte_imagegen.png)을 보존했다.
흰 기술용 매트에서 먹 농도를 연속 알파로 추출하고, 같은 생성본의 왼쪽·오른쪽·
낮은 중앙 산을 명시한 크롭으로 배치했다. 광학 농도 곡선과 오른쪽 농도를
조정해 약 2.21:1 무게를 유지했다. 상단 연결 안개는 v2의 imagegen 생성 안개를
재사용해 y880 경계로 옮겼다. 크롭·리샘플링·알파 보정은
[prepare.py](../../source/mi_b_v3/prepare.py)에 있으며 산을 코드로 새로 그리지 않았다.

직접 확인한 검수 이미지:

- [분리 레이어의 Vulkan 합성, 1920×1080](vulkan_plate_separate_layers_1920x1080.png)
- [v2/v3 원경 비교, 1:1 픽셀 크롭](v2_v3_landscape_1x.png)
- [보호 영역 가이드](safe_regions_1920x1080.png)
- [3분할 산출물 연락판](three_layer_contact_sheet.png)
- [기존 상운·타이틀 합성 — QA 전용](vulkan_title_motif1000_QA_ONLY_1920x1080.png)
- [기존 씬 직렬화 버튼 배치 — QA 전용](vulkan_serialized_buttons_QA_ONLY_1920x1080.png)

상운 합성 QA는 기존 MI-A 원본에서 폭 1000px를 사용하고, 정정된 상운 사각형
안의 `(460, 약408)`에 배치했다. 이 좌표는 검수용이며 MI-C의 최종 배치 확정이
아니다. **상운은 납품 세 파일에 굽지 않았다.**

Godot 4.6.2 / Forward Mobile / Vulkan / NVIDIA RTX 5070에서 캡처했다.
논리 크기, 실제 창, 프레임버퍼는 모두 **1920×1080, 배율 1.0**이다.
분리된 한지와 원경을 Vulkan으로 합성한 캡처와 CPU 합본의 RGB 차이는
평균 **0**, 최대 **0**이다. 창 실행은 공유 guard의 `-AllowDuringPlay`,
검증한 BelowNormal 우선순위, 실행별 고유 로그와 `finally` 복원을 사용했다.

| 직접 실행한 검증 | 결과 |
| --- | --- |
| [출력·픽셀 검사](export.log) | exit 0, `MI-B v3 candidate export / pixel checks: PASS` |
| 의도적 반례 | **9/9 검출**: v2 먹 부족, 상운 영역 침범, 하단 최대/평균 초과, 오른쪽 제거, 대칭화, 총량 초과, 타이틀 침범, y700 위 침범 |
| [Vulkan 래퍼](vulkan_wrapper.log) | exit 0, `MI-B v3 candidate Vulkan wrapper: PASS (exit 0)` |
| [QA GDScript 집중 warning scan](warning_scan.log) | exit 0, 1개 검사, 경고 0; 동일 내용 임시 파일 검사 후 제거 |
| [headless load](headless_load.log) | exit 0, graceful shutdown 완료, `Godot headless load check passed.` |
| [기존 생산 경로 메뉴 smoke](production_baseline_smokes.log) | exit 0, `PASS=6 FAIL=0 TOTAL=6` |

기존 생산 경로 smoke는 mask_data, vignette, projection, visual, artwork, flow다.
이들은 현재 밤 대문 자산을 검사하므로 **v3 런타임 승격의 증거가 아니다**.
flow 종료에는 기존과 같은 `ObjectDB instances leaked` 경고가 있으며 래퍼는
exit 0으로 통과했다. QA 버튼 캡처도 직렬화된 노드의 배치 검사이며 라이브 메뉴
스크립트·리빌·앰비언트 한 주기 검증을 대신하지 않는다.

전체 `git diff --check`는 기존 무관 파일 `godot/assets/fonts/NanumBrushScript-OFL.txt`
2·24행의 trailing whitespace로 실패했다. 해당 파일은 수정하지 않았다.
이번 추가 텍스트의 줄 끝 공백과 충돌 표식은 0건이다.

전체 실측·반례·최종 파일 해시는 [metrics.json](metrics.json), 검증 요약은
[validation_summary.json](validation_summary.json)에 있다. 기존 v2 세 파일은
기존 metrics의 SHA256과 전부 일치한다. 런타임 자산·코드·매니페스트·베이크는
변경하지 않았으며 스테이징·커밋·푸시도 하지 않았다. 상태는 **MI-B v3 후보
재제출 완료, 런타임 미승격**이다.
