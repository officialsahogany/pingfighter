# MI-B v2 재제출

2026-09-10. 기준 브랜치 `fix/plaza-lingpet-egg-full-roster-test`,
HEAD `41ae986802e05bdc1ce0e813405f5f335009b81f`.
범위는 핸드오프 10절의 **아트 후보 재제출**이다. v1 수치가 틀렸다는 판정이
아니라 합성에서 발견된 네 문제를 수정했다. 최종 미감 승인과 런타임 승격은 별개다.

최종 세 파일은 아래와 같다. 모두 1920×1080이며, 기존 v1과 MI-A는 보존했다.

| 산출물 | 형식 |
| --- | --- |
| [plate_paper_1920x1080.png](../../candidate/mi_b_v2/plate_paper_1920x1080.png) | RGB, 한지 |
| [plate_distant_ink_1920x1080.png](../../candidate/mi_b_v2/plate_distant_ink_1920x1080.png) | RGBA, 먹산과 안개 |
| [plate_composite_preview_1920x1080.png](../../candidate/mi_b_v2/plate_composite_preview_1920x1080.png) | RGB, 확인용 합본 |

**세 파일 모두 상운·타이틀·버튼·테두리를 포함하지 않는다.** 상운을 얹은 이미지는
`qa/mi_b_v2/`에만 있다. 상운 폭 1000px와 좌표 `(460,348)`은 QA용 가정이며
MI-C의 최종 배치 확정이나 사용자 승인을 뜻하지 않는다.

| 요구/검사 | v2 실측 |
| --- | --- |
| 하단 y940~1079 먹 알파 | 평균 **0.005068**, 최대 **0.094118** |
| ButtonStack 띠 y956~1030, 전폭 | 평균 **0.005032**, 최대 **0.070588** |
| ButtonStack x530~1390, y956~1030 | 평균 **0.004440**, 최대 **0.070588** |
| v1 버튼 띠 재측정 | 평균 0.171374, 최대 0.349020; 관제탑 판정과 일치 |
| 먹 RGB / 전체 최대 알파 | **#323232 / 89/255 = 0.349020** |
| 타이틀 x688~1232, y58~284 | 먹 알파 비영 픽셀 **0** |
| 중앙대 y480~810 | 먹 알파 비영 픽셀 **0** |
| 위쪽 안개 | 최대 **20/255 = 0.078431**, 알파 0.03~0.08 코어 62,517픽셀 |
| 경계 부근 | 첫 비영 픽셀 y814; y820 최대 .035294, y830 최대 .050980 |
| 비대칭 원경 | 주봉은 좌측; y840~939 산 먹 질량의 91.70%가 왼쪽 절반, 무게중심 x679.02 |
| 종이 국소 명암 | 기준 크림색 대비 **−14~+10**, 1/99백분위 **−10/+8** 레벨 |
| 종이 방향성 | 구조 텐서 고유값비 **2.248**, 주방향은 가로축 대비 약 −10.8도 |
| 금색 | 정의한 금색 후보 조건 `R-G>=20 && G-B>=30`에 해당하는 종이 픽셀 **0**; 먹은 무채색 |

산의 하부는 밝은 종이가 드러나는 안개로 처리했다. y907~940에서 먹의 투과율을
부드럽게 줄이되, 능선은 남겼다. 주봉 뒤의 옅은 안개는 imagegen으로 별도
생성한 뒤 **원경 RGBA 한 장 안에** 합쳤다. 굵은 중앙 가짜 붓 획은 없다.

종이는 기본색 **#F5F0E5**와 크림 색조를 유지하고 섬유의 명암을 확장했다.
실제 RGB 최솟값은 **#E7E2D7**, 최댓값은 **#FFFAEF**다. 따라서 원문의
`#F2EDE1~#FAF6EC`를 모든 픽셀의 엄격한 RGB 상·하한으로 해석하면 그 범위는
벗어난다. 좁은 RGB 구간과 ±8~14 명암을 동시에 만족시킬 수 없어서 초기에
해석을 질문했으며, 응답 없이 기본색/색조 유지 해석으로 제작했다. 이 해석을
사용자 승인으로 기록하지 않는다. 타이틀 영역은 부드러운 마스크로 결을 낮춰
휘도 표준편차 1.565를 유지했다.

한지·산·상단 안개는 **내장 image_gen**으로 생성했다. 후처리는 소스 크롭,
리샘플링, 흰 매트의 광학 농도 알파 추출, 색조/명암 보정과 하단 안개 투과율이다.
원경 투명 출력 첫 시도는 체크무늬가 RGB에 구워져 반려했고, 거친 종이 첫 시도는
합성에서 주름처럼 보여 제외했다. 최종 종이 `paper_fine_imagegen.png`, 원경
`ink_white_matte_imagegen.png`, 안개 `mist_white_matte_imagegen.png`를 채택했다.
프롬프트는 [기본 호출 기록](../../source/mi_b_v2/imagegen_prompts.json),
[최종 종이](../../source/mi_b_v2/paper_fine_prompt.txt),
[상단 안개](../../source/mi_b_v2/mist_prompt.txt)에 보존했다.

검수 이미지:

- [1920×1080 판: Vulkan 분리 레이어 합성](vulkan_plate_separate_layers_1920x1080.png)
- [종이 결 v1/v2 2배 확대](paper_fibers_before_after_2x.png)
- [원경 v1/v2 1:1 비교](landscape_before_after_1x.png)
- [보호 영역 가이드](safe_regions_1920x1080.png)
- [상운 1000px + 기존 타이틀: Vulkan QA 전용](vulkan_title_motif1000_QA_ONLY_1920x1080.png)
- [기존 씬의 직렬화된 버튼: Vulkan QA 전용](vulkan_serialized_buttons_QA_ONLY_1920x1080.png)

Vulkan은 Godot 4.6.2 / Forward Mobile / NVIDIA RTX 5070에서 실행했다.
논리 크기, 창 크기, 캡처 프레임버퍼는 모두 1920×1080, 배율 1.0이다.
CPU 합본과 **분리 레이어를 실제 Vulkan으로 합성한 캡처**의 RGB 차이는
평균 **0**, 최대 **0**이다. 첫 실행은 측정 띠로 차단됐고, 파일이 해제된 뒤
공유 guard를 거쳐 실행했다. BelowNormal 확인 및 caller 우선순위 복원을 적용했다.

Vulkan 버튼 프리뷰는 `main_menu.tscn`의 직렬화된 ButtonStack/OnlineButton
노드를 사용했다. 라이브 메뉴 스크립트, 앰비언트, 리빌은 실행하지 않았다.
따라서 버튼 글씨와 MI-D/MI-E 완성도, 부팅 전환, 앰비언트 한 주기 검증의
통과 증거가 아니다. 실제 색상·효과 전환은 MI-C 이후 통합 검증 대상이다.

| 직접 실행한 검사 | 결과 |
| --- | --- |
| [픽셀 출력 검사](export.log) | exit 0, `MI-B v2 candidate export / pixel checks: PASS` |
| 의도적 반례 | 중앙대 침범, 하단 최대/평균 초과, 연결 안개 제거, 능선 제거, 가짜 투명 배경 **6/6 검출** |
| [Vulkan 래퍼](vulkan_wrapper.log) | exit 0, `MI-B v2 candidate Vulkan wrapper: PASS (exit 0)` |
| [QA GDScript 집중 warning scan](warning_scan.log) | exit 0, 경고 0; 동일 파일을 임시 경로에 복사해 검사 후 제거 |
| [기존 생산 경로 메뉴 smoke 6종](production_baseline_smokes.log) | exit 0, `PASS=6 FAIL=0 TOTAL=6`; 아래 한계 참조 |
| [headless load](headless_load.log) | exit 0, graceful shutdown 완료 및 `Godot headless load check passed.` |
| 전체 `git diff --check` | 기존 무관 `NanumBrushScript-OFL.txt:2,24` trailing whitespace로 실패 |
| 이번 추가 텍스트 | 줄 끝 공백·충돌 표식 0 |

생산 경로 smoke는 mask_data, vignette, projection, visual, artwork, flow다.
여전히 기존 밤 대문 자산을 검사하므로 **v2 승격 증거가 아닌 현재 작업 트리의
기준 검사**다. flow 종료에 `ObjectDB instances leaked` 경고가 있지만 래퍼는
exit 0으로 통과했다. 경고 없는 종료라고 보고하지 않는다.

최종 파일을 독립 재확인해 기존 v1 세 파일의 SHA256이 이전 metrics와 모두
일치함을 확인했다. 종이의 Gaussian sigma12 주변 평균 대비 잔차 1/99백분위는
−10.183/+8.096 레벨이다. 가로 64/128/256/384/512/640/960px 이동 상관계수는
최대 0.02398로, 검사한 간격의 타일 반복 신호가 없다. 확대 이미지에서도
격자 반복은 보이지 않았다. 이 검사는 모든 가능한 반복 간격의 부재를 증명하지는 않는다.

전체 수치·자산/소스 SHA256은 [metrics.json](metrics.json), 재현 코드는
[prepare.py](../../source/mi_b_v2/prepare.py), 캡처 진입점은
[run_render_qa.ps1](../../source/mi_b_v2/run_render_qa.ps1)이다.
런타임 자산, 매니페스트, 마스크·비네트, 기존 Godot 소스는 변경하지 않았다.
스테이징·커밋·푸시는 하지 않았다.
