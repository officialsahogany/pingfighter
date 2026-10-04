# 캐릭터 선택 압축 A/B — 연화·호란·세린

상태: **accepted, 착지**. 2026-10-05 사용자가 정상 속도 비교 뒤 세 캐릭터 모두 통과시켰다
("압축본보니까 원본과 차이가거의없음 바꿔도될듯"). 관제탑은 이 보고서를 들인 커밋으로 24장 `.import`와
예외 목록을 착지했다. 호란 예외 목록은 빈 배열 대신 블록째 지웠다(본 트리 WIP와 같은 모양).
측정 도구·`compression_ab_manifest.json`은 착지하지 않았고 브랜치 커밋 `b89256e39`에만 있다.
아래 본문은 판정 전 격리 후보 시점의 기록이다.

- 기준: `dd2d8822e66567f195c281060e6df57dc1980bda` (생성 시 최신 HEAD, `01e0e3528` 이후).
- 이 기준에는 승인된 한미량 193프레임 클릭/선택 확정 변경이 포함돼 있다. 앞선 해제 후보
  보고서의 절대 메모리 값과 섞지 않고, 이번 기준과 후보를 모두 새로 측정했다.
- 브랜치: `codex/select-compression-ab-20261005`.
- 소스 작업 트리: `E:/codex_tmp/bosspong_select_compression_20261005`.
- 실행용 동일 소스 경로: `F:/codex_tmp/select_compression_runtime_20261005`.
- 독립 캐시: `F:/codex_tmp/select_compression_cache_20261005`.
- 텍스처 전용 임포트 프로젝트: `F:/codex_tmp/select_compression_import_20261005`.
- 도구/준비 영수증: `E:/codex_tmp/select_compression_support_20261005`.
- 측정/재생 자료: `D:/codex_tmp/select_compression_evidence_20261005`.
- 4K 측정/합성 자료: `E:/codex_tmp/select_compression_evidence_2160_20261005`.

작업 중 본 트리가 진행돼 2026-10-04 18:53:39 UTC 관측 HEAD는
`211732dbe8c260f2b56894596a2d91cfc272d73d`였다. 기준 이후 대상 PNG/`.import` 24장과
선택 data·Yeonhwa data·prewarm·preview·screen·timing·motion builder·layout·sheet geometry의
커밋 차이는 없었다(`main_head_recheck.json`). 전투·오디오·예산 등 이후 변경은 가져오지 않고
생성 시 최신이던 기준을 A/B 양쪽에 고정했다. 미커밋 본 트리 WIP도 가져오지 않았다.
보존만 요청된 해제 후보 브랜치는 `e33972704d2959abd854e405ddac702f3b3a40f6` 그대로다.

E:는 exFAT라 `.godot` junction을 만들 수 없다. F: 실행 경로는 이번 E: 작업 트리의
디렉터리만 연결하고 root 설정 파일은 해시가 같은 사본으로 둔다. F: 캐시는 이번 작업만
소유한다. 본 트리나 다른 작업의 캐시 디렉터리를 공유하지 않는다. 대상 24장은 실제 PNG를
SHA-256으로 확인했다. 나머지 변경 없는 자원은 검증된 donor receipt의 source Git blob과
materialized checkout, 동일 `.import`를 대조했고, 신규/변경 source는 실제 파일 해시도 대조했다.
복사한 cache payload SHA-256을 모두 검증했다(`cache_receipt.json`: 3,070파일, missing 0).
소스와 캐시의 저장 공간을 각각
검사했고 두 볼륨에서 80 GiB reserve를 유지한다. 전체 프로젝트의 불필요한 모바일 재임포트를
피하기 위해 24장 및 바이트 동일 비교본만 별도 프로젝트에서 임포트한다.

## 대상과 변경 범위

원본 24장의 SHA-256은 `baseline_inventory.json`에 있다. 연화 16장, 호란 4장,
세린 4장이다. 원본 PNG·그리드·프레임·배율·필터·mipmap은 변경하지 않는다.
수동 import 옵션 차이는 `compress/mode: 0→2`, `compress/high_quality: false→true`다.
Godot가 생성하는 `.ctex` remap/path와 imported_formats/VRAM metadata는 옵션과 별도로 기록한다.
한미량, 이미 BPTC인 시트, 스틸·카드·아이콘, 선택 시트 수명은 범위 밖이다.
`codex/select-warm-set-release-20261004`의 런타임 변경은 포함하지 않는다.

RGBA8 계산량은 2,559,574,016 bytes (2.3837890625 GiB), BPTC 계산량은
639,893,504 bytes (0.595947265625 GiB)다. 차이 1,919,680,512 bytes
(1.787841796875 GiB)는 메타데이터 예상치이며 게임 전체 메모리 실측과 구분한다.

## 원본 셀 단위 비교

24장 각각의 수치·최악 프레임 쌍은 외부 증거 폴더 `source_metrics/metrics.json` 및
`source_metrics/*_worst_3x.png`에 기록했다. 아래는 동작별 전체 요약이다.
PNG 원본 해시는 `materialized_source_validation.json`에서 24/24 일치를 재확인했다.
동작별 첫 후보의 페이지 구성을 production 소비 기록과 대조했다.

| 캐릭터 / 동작 | 페이지 그리드 / 유효 프레임 | 셀 | 실제 재생 시간 |
|---|---|---:|---|
| 연화 대기·일반 클릭·가슴 클릭·전신 (각 4장) | 5×5 / 25+25+25+22 = 97 | 1024px | 각 0.021초, 총 2.037초 |
| 호란 대기 (4장) | 4×4 3장 + 1×1 / 16+16+16+1 = 49 | 1536px | 0.042초, 총 2.058초 |
| 세린 전신 (4장) | 5×5 / 25+25+25+22 = 97 | 1024px | 상승 0.021, 유지 0.024, 하강 0.028, 복귀 0.021초; 총 2.310초 |

호란·세린의 선택 확정 연출은 별도의 비대상 시트를 사용한다. 연화는 `preview_only`이므로
전투 확정 소비자가 없다. 호란은 비대상 클릭·가슴 클릭 동작에서 대상 대기 시트로 복귀하는 경로도 검사한다.
전체 원시 소비 기록은 `production_consumers_baseline_81000_20261004170411418/production_consumers.json`이다.

| 캐릭터 / 동작 | 외곽 shimmer | 내부 shimmer | 외곽 crawl A/B | 외곽 뒤집힘 >16 (%) | 모션 보정 crawl |
|---|---:|---:|---:|---:|---:|
| 연화 상반신 대기 | 1.7178 | 1.1079 | 1.0334 | 1.3276 | 1.0513 |
| 연화 일반 클릭 | 2.0743 | 1.4230 | 1.0041 | 1.2457 | 1.0156 |
| 연화 가슴 클릭 | 1.7799 | 1.2549 | 1.0068 | 1.0350 | 1.0263 |
| 연화 전신 | 3.2374 | 1.6855 | 1.0087 | 4.3482 | 1.0225 |
| 호란 상반신 대기 | 1.9735 | 1.1507 | 1.0050 | 0.5632 | 1.0079 |
| 세린 전신 | 1.6857 | 1.2721 | 0.9989 | 0.7592 | 0.9996 |

A는 BPTC, B는 Lossless다. 0~255 premultiplied RGB에서 측정한다. 프레임 쌍의 외곽은
`alpha > 0.5` 마스크 각각의 반경 3px(7×7 사각 커널) dilation XOR erosion을 합집합하고, 내부는 erosion의
교집합이다. 뒤집힘은 압축 잔차의 RGB 중 하나라도 부호가 바뀌면서 시간 차이가 16을 넘는 픽셀 비율이다.
raw 수식에는 원래 포즈 변화가 양쪽에 동일하게 들어간다. 별도로 B만 이용해 추정한 DIS optical flow를
A/B에 동일 적용한 보조 수치도 남겼으며, 이를 원래 수식과 혼합하지 않았다.
동일 A=B 영점 및 인위적 부호 뒤집힘 대조군은 통과했다.

위 표는 원본 셀의 인접 프레임 비교이며 화면 픽셀 배율의 측정과 구분한다.
모든 동작에서 외곽 shimmer가 내부보다 높았다. 3배 확대판에서는 흰 천·장식·손 주변의 작은 색 차이를
확인했다. 이 사실만으로 정상 속도 화질의 합격·불합격을 정하지 않는다.
벼리 참고 수치와는 마스크·알파 처리 정의의 동일성을 검증하지 않았으므로 직접 합격선으로 쓰지 않았다.

투명 렌더는 `premultiplied`임을 실제 Vulkan 대조군으로 확인했다.
밝은·어두운 배경 합성의 최대 오차는 0.002200 미만(8-bit 1단계 미만)이었다.
실제 화면 PNG는 그대로 보존하고, 진단용 투명 패스에는 알파를 이중으로 곱하지 않는다.
대조군: `alpha_control_15040_20261004173219963/alpha_calibration.json`.

## 실제 선택 화면과 재생 자료

1080p 유효 실행: `visual_1080_fixed_29872_20261004182031010`, Windows Vulkan Forward+,
engine/wrapper exit 0, `character_select_compression_visual_probe: ok []`, 16 records.
12개 캡처(6동작 × 2방식)와 호란 일반 클릭/가슴 클릭 복귀 검사 4개다.
모든 A/B 쌍의 crop, preview transform/size, trim, framing, filter, page grid,
프레임별 duration이 같고 각 4페이지가 원본 RGBA8(5), 후보 BPTC_RGBA(22)로 확인됐다.
실제 framebuffer는 1920×1080, preview modulate는 모두 흰색/불투명이다.

연화 상반신·호란 crop은 `[403,100,961,873]`, 연화 전신 `[1396,286,377,513]`,
세린 전신 `[1396,360,377,438]`이다. 연속 실시간 관측에서는 연화 무손실 가슴 클릭의
97프레임 중 96개를 관측했고 나머지는 97개(호란 49개)를 관측했다. 이어진 결정적 캡처는
모든 유효 프레임을 production draw로 다시 그렸으므로 누락 없이 각각 보존했다.
두 관측을 혼동해 모든 프레임이 실시간으로 표시됐다고 주장하지 않는다.

4K 유효 실행: E: 결과 루트의 `visual_2160_44172_20261004182943896`.
engine/wrapper exit 0, semantic `ok []`, 16 records, framebuffer 3840×2160.
12개 동작에서 연속 관측한 프레임도 모두 native 97개(호란 49개)였다.
원본/후보 crop·trim·framing·filter·grid·프레임별 duration은 일치했다.
연화의 preview transform 기록에는 Y 원점 201.0915/201.0916의 **0.0001px 반올림 차이**가
있어 문자 그대로 동일하다고 쓰지 않는다. 행렬 비교는 0.001px 이내를 허용했고 나머지 행렬 요소는
같다. production transform 설정은 수정하지 않았다. 전신 동작은 별도 screen draw를 사용한다.
4K 상반신 crop `[807,201,1922,1747]`, 연화 전신 `[2792,572,755,1026]`,
세린 전신 `[2792,721,755,877]`이며 A/B 각각 동일하다.

1080p 렌더 수치(`render_metrics_1080/metrics.json`, 원본 수치와 동일한 수식):

| 동작 | 외곽 shimmer | 내부 shimmer | 외곽 crawl A/B | 외곽 뒤집힘 >16 (%) |
|---|---:|---:|---:|---:|
| 연화 대기 | 1.1822 | 0.8606 | 1.0272 | 0.2084 |
| 연화 클릭 | 1.3540 | 1.0137 | 1.0042 | 0.1908 |
| 연화 가슴 클릭 | 1.1999 | 0.9234 | 1.0070 | 0.1649 |
| 연화 전신 | 1.6736 | 1.1879 | 1.0073 | 0.7854 |
| 호란 대기 | 1.1610 | 0.8813 | 1.0034 | 0.0793 |
| 세린 전신 | 0.9196 | 0.9406 | 0.9997 | 0.1121 |

4K 렌더 수치(E: 결과 루트의 `render_metrics_2160/metrics.json`):

| 동작 | 외곽 shimmer | 내부 shimmer | 외곽 crawl A/B | 외곽 뒤집힘 >16 (%) |
|---|---:|---:|---:|---:|
| 연화 대기 | 1.6882 | 0.8724 | 1.0156 | 0.3603 |
| 연화 클릭 | 1.8971 | 1.0249 | 1.0024 | 0.3102 |
| 연화 가슴 클릭 | 1.6965 | 0.9323 | 1.0040 | 0.2704 |
| 연화 전신 | 2.2839 | 1.2420 | 1.0046 | 1.1246 |
| 호란 대기 | 1.4483 | 0.8996 | 1.0022 | 0.1176 |
| 세린 전신 | 1.1586 | 0.9591 | 0.9982 | 0.1774 |

두 해상도 각각 동작당 4페이지, 총 24장별 aggregate·최악 쌍·3배 nearest 확대판도 해당 폴더에 있다.
양쪽 렌더 분석은 A=B 영점, 인위적 부호 뒤집힘, 렌더 알파를 이중으로 곱하지 않는 대조군을 통과했다.
상반신 반응의 전체 요약은 복귀 구간을 포함하며 페이지별 수치에서는 이를 따로 분리한다.
연화 전신은 원본·1080p·4K에서 뒤집힘 비율이 대상 중 가장 높으므로 사용자 우선 검토 지점이다.
이는 정상 속도에서 눈에 띄는지 확인하라는 뜻이며 불합격 선언이 아니다. 확대판은 라벨대로
왼쪽 A=BPTC / 오른쪽 B=Lossless이고, 정상 속도 재생 페이지의 좌우 순서는 반대다.

반복 동작은 native count + 2 seam frames, 반응 동작은 native 97 + 실제 복귀 16 frames다.
분석은 반복의 마지막→첫 프레임 쌍을 정확히 한 번 포함하고, 반응의 복귀 구간은
`return_idle`로 별도 분리한 페이지 수치도 제공한다. 실제 화면은 production 배경 그대로,
알파 진단은 같은 production actor/full-body draw 메서드와 transform/filter를 복제하며
장식 outer haze만 제외한다. 따라서 알파 진단은 전체 UI의 픽셀 동일 사본이 아니다.

초기 `visual_1080_14448_20261004181407754`는 동작 간 참조 소실로 SCRIPT ERROR가 있어
무효 처리했다. 이번 작업 소유 PID 68280/50684만 경로·로그 일치 확인 후 종료했고 원시 자료는 보존했다.
진단 노드의 비소유 cleanup을 막고 입력을 차단했으며, 동작별로 production idle를 새로 준비한 뒤
전체 1080p를 다시 실행했다. wrapper도 exit 0과 별개로 serious engine/script error를 거부한다.

사용자 재생 자료는 결과 루트의 `review.html`이다. 왼쪽 B=기존 Lossless, 오른쪽 A=BPTC.
영상 코덱 없이 PNG를 직접 읽으며 dark/light는 보정된 premultiplied alpha 합성의 무손실 PNG다.
실제 타이밍(세린 phase 포함)으로 프레임을 선택한다. 클릭·가슴 클릭에는 마지막 idle 15개+idle 0을
앞에 붙여 실제 반응 snapshot의 idle 0과 연결하고, 뒤에는 캡처한 복귀를 붙인다.
기본은 CSS 폭을 devicePixelRatio로 나눈 실제 캡처 픽셀 1:1이다. 브라우저 100%에서
사용하고, `화면에 맞춤`은 별도의 축소 보기다. 한 동작을 먼저 메모리에 준비하므로 초기 대기가 있다.

연결 가능한 브라우저가 없어 브라우저 UI 재생 자체는 **미검증**이다 (`No browser is available`,
`Browser is not available: iab`). PNG/타이밍 및 UI 로직의 정적 검증은 실제 브라우저 검증과 구분한다.
정적·모의 DOM 검증은 exit 0: 12개 클립 × 3개 배경의 PNG 참조 7,370회 읽기, PNG 크기,
이음부 타이밍, 반응 전 idle 0 연결, DPR 1.5의 픽셀 배율과 맞춤 전환을 확인했다.
영수증은 지원 폴더 `review_static_validation.json`이다.
정상 속도 시각 판정은 사용자가 수행한다.

실제 선택 화면에서 직접 보는 명령(격리 runtime만 사용, fresh APPDATA / 고유 로그 / BelowNormal):

```powershell
& 'F:\codex_tmp\select_compression_runtime_20261005\tools\run_character_select_compression_probe.ps1' `
  -ProjectPath 'F:\codex_tmp\select_compression_runtime_20261005' `
  -Label live_review -ScriptPath 'res://tools/character_select_compression_live_review.gd' `
  -Width 3840 -Height 2160 -TimeoutSeconds 86400
```

캐릭터를 고른 뒤 **F6=무손실 / F7=압축 후보**로 전환한다. 한미량은 대상이 아니므로 전환해도 그대로다.
비교 원본 alias PNG는 작업 트리에만 보관하고 production 후보 커밋에는 넣지 않는다.
새 머신에서 재현할 때는 `compression_ab_manifest.json`의 원본 해시·import 기록으로 동일 PNG alias를
준비하고 독립 import를 해야 한다. 현재 F: runtime과 캐시는 이미 준비돼 있다.

## 메모리 및 복귀 실측

Godot 4.6.2 / RTX 5070 / Windows Vulkan Forward+ / 1920×1080. 기준·후보 각각 새
사용자 데이터와 새 프로세스로 한 번 실행했다. stage 1, champion, smasher,
seed `7601334`, 고정 시작 카드 `reinforced_boomerang_gauntlet` 및 동일 offer signature다.
기존 해제 후보의 **관측 프로토콜만** 재사용했으며 해제 로직은 가져오지 않았다.
관측 스크립트 SHA-256은 양쪽 실행 전후 모두
`59991B6C4366EC600C170370CDA163A297D27170885D62BF1448F8D970E4A65F`다.

아래 값은 Godot 내부 할당량, `bytes (GiB)`다. Windows 전용 VRAM과 같은 계수가 아니다.

| 시점 | 기준 texture | 후보 texture | 기준 video | 후보 video |
|---|---:|---:|---:|---:|
| 선택 화면 대기 | 6,842,076,672 (6.372180) | 4,922,396,160 (4.584339) | 7,967,419,968 (7.420238) | 6,047,739,456 (5.632396) |
| 전투 첫 플레이 | 10,966,610,944 (10.213452) | 9,052,918,272 (8.431187) | 12,176,897,856 (11.340620) | 10,527,453,392 (9.804455) |
| 전투 60초 | 10,967,725,056 (10.214490) | 9,052,328,448 (8.430638) | 12,185,559,600 (11.348687) | 10,534,093,520 (9.810639) |
| F10 선택 화면 복귀 | 7,396,854,272 (6.888857) | 5,481,941,504 (5.105456) | 8,615,289,296 (8.023613) | 6,964,617,680 (6.486306) |

선택 대기의 texture/video 차이는 각각 **1,919,680,512 bytes (1.787841796875 GiB)**로
24장 계산량과 정확히 같다. 전투 60초 texture 차이는 1,915,396,608 bytes (1.783852 GiB),
video 차이는 1,651,466,080 bytes (1.538048 GiB)다. 동적인 다른 자원의 차이까지
정확히 압축 효과로 돌리지 않는다. 진입 중 video 최대값은 기준 12,209,883,312 bytes
(11.371340 GiB), 후보 10,553,419,760 bytes (9.828638 GiB)다.

F10 복귀는 기준 **4.748017초**, 후보 **5.331722초**였다. 시트 수명과 로딩 경로는
변경하지 않았다. N=1 및 환경 경합으로 0.58초 차이를 회귀/개선으로 확정할 수 없으며,
3회 왕복·다른 복귀 경로의 완료를 주장하지 않는다.

Windows WMI는 checkpoint를 뒤늦게 관찰한 프로세스별 표본이다. 원시 `windows_gpu.jsonl`에
전용/공유 bytes 및 관측 시간이 있고, Godot 표본과 엄밀히 동시가 아니다. 기준 실행 전후
다른 Godot 프로세스 7→2개, 후보 4→7개였다. 에디터·게임·다른 QA가 함께 실행됐으며
Windows GPU residency 차이를 압축만의 효과 또는 프레임드랍 인과로 해석하지 않는다.

| WMI 시점 | 기준 전용 bytes (GiB) | 후보 전용 bytes (GiB) | 기준 공유 bytes (GiB) | 후보 공유 bytes (GiB) |
|---|---:|---:|---:|---:|
| 선택 화면 | 5,392,064,512 (5.021751) | 414,400,512 (0.385941) | 3,660,115,968 (3.408749) | 6,310,916,096 (5.877499) |
| 전투 첫 플레이 | 4,603,883,520 (4.287701) | 498,495,488 (0.464260) | 8,160,604,160 (7.600155) | 10,744,295,424 (10.006405) |
| 전투 60초 | 4,134,977,536 (3.850998) | 531,984,384 (0.495449) | 8,630,366,208 (8.037655) | 10,710,740,992 (9.975155) |
| 선택 복귀 | 4,008,337,408 (3.733055) | 472,317,952 (0.439880) | 7,489,515,520 (6.975155) | 9,502,781,440 (8.850155) |

원시 자료:

- `memory_baseline/select_release_43780_20261004174146163/{memory.json,windows_gpu.jsonl,environment.json,engine.log,priority.jsonl}`
- `memory_candidate/select_release_52616_20261004175945931/{memory.json,windows_gpu.jsonl,environment.json,engine.log,priority.jsonl}`
- 양쪽 `failures=[]`, wrapper `SELECT_RELEASE_QA_OK engine_exit=0`, 실제 엔진 BelowNormal 확인.
- 양쪽 종료 시 `ObjectDB instances leaked at exit` 경고가 있어 엔진 무경고 통과라고 표현하지 않는다.

부팅→선택 첫 관측의 보조 표본은 기준 CPU 46.640625초 / read 2,089,716,506 bytes,
후보 CPU 38.34375초 / read 2,441,430,874 bytes다. 각각 N=1 누적 프로세스 관측이며
engine tick 기준 선택 대기 도달은 기준 126.270496초, 후보 132.126368초였다.
부팅 경합·OS cache를 통제하지 않았다. 아래 진입 wrapper의 계측 창과 합산하거나
읽기 감소/부팅 개선의 증거로 쓰지 않는다.

## 진입 로딩 비용 3회씩

표준 `run_entry_loading_budget.ps1 -Vulkan -Legs 3 -KeepRuns 0`를 같은 stage 1 /
smasher / champion / dwell 1초 / fresh user data로 실행했다. 각각 wrapper exit 0,
3/3 `ok=true`, engine errors 0, 실제 엔진 BelowNormal이다. 모든 회차가 `contended`다.

| 구분 / 회차 | read_mib | CPU seconds (경합 포함) | wall seconds | quiet_cpu_seconds |
|---|---:|---:|---:|---|
| 기준 1 | 1947.710800 | 56.203125 | 100.953864 | null |
| 기준 2 | 2008.050851 | 65.781250 | 96.429013 | null |
| 기준 3 | 1978.466090 | 66.375000 | 94.700524 | null |
| 후보 1 | 1985.401430 | 67.046875 | 104.073487 | null |
| 후보 2 | 1994.522490 | 64.468750 | 116.095554 | null |
| 후보 3 | 1994.638487 | 68.593750 | 105.285735 | null |
| 기준 중앙값 | **1978.466090** | 65.781250 | 96.429013 | **null / quiet 0회** |
| 후보 중앙값 | **1994.522490** | 67.046875 | 105.285735 | **null / quiet 0회** |

읽기 중앙값 차이는 +16.056399 MiB (+0.812%)다. 기준/후보 모두 다른 CPU 32.9~51.3%,
다른 IO 90.8~181.4 MiB/s, disk idle 15.1~23.0%가 관측됐다. 비경합 CPU·wall은 측정 불가이며,
일반 CPU를 `quiet_cpu_seconds` 대신 기입하거나 로딩 개선을 선언하지 않는다.
부팅 전체 시트 예열을 포함하는 계측과도 구분한다. 표준 wrapper의 실제 probe는
`character_select.tscn`을 직접 연 뒤 confirm→battle warmup을 재므로 full boot가 아니다.

핀 기준 `dd2d8822e`의 budget JSON은 null이라 양쪽 판정은 **UNBUDGETED**다.
작업 중 본 트리의 별도 커밋 `90f51f58e`가 read cap 2036 MiB를 기록했지만, 그 커밋이나
budget 파일을 가져오거나 수정하지 않았다. 이번 결과를 최신 본 트리의 예산 통과로 표현하지 않는다.
원시 자료: `entry_baseline/summary.json`, `entry_candidate/summary.json`, 각 `leg1..3`,
`priority.jsonl`; wrapper 로그는 지원 폴더 `entry_baseline.log`, `entry_candidate.log`다.

## 검사 상태

표준 검증 원시 로그: `validation_18124_20261004181441498`.

- `run_headless_load_check.ps1`: exit 0, `graceful headless shutdown complete` 및 `Godot headless load check passed.` 확인.
- 집중 smoke: geometry PASS, 나머지 3개 RED. 전체 suite/nightly GREEN을 주장하지 않는다.
- `character_select_large_sheet_import_smoke`: 기준 47경로 / 235오류 → 후보 24경로 / 120오류.
  제거된 23경로는 연화 16 + 호란 큰 페이지 3 + 세린 4. 새 실패 0, 남은 것은 모두 한미량이다.
  작은 호란 page03은 원래 큰 시트 gate 대상이 아니며 별도 48-resource format 검사로 확인했다.
  경로 집합은 `large_import_failure_comparison.json` 참조.
- `yeonhwa_character_select_smoke`: 기존 6개 번역 map에서 이름/소속 누락, 12오류.
  기준 Data fixture에서도 같은 12오류를 재현했다. 번역·연화 roster·production consumer는 변경하지 않았다.
- `character_live_preview_one_shot_restore_smoke`: 비대상 `ufo_player`(한미량)의 idle가
  headless 180-frame 대기 안에 완료되지 않고 restart 검사가 연쇄 실패했다. 기준 Data fixture에서도
  같은 두 실패가 있었고 경합 중 click-call 193ms > 50ms 실패가 추가됐다. 비경합 runtime 회귀로 확정하지 않는다.
- 위 두 counterproof는 원본 테스트의 Data preload 경로만 기준 커밋의 파일 사본으로 바꾼 것이다.
  전체 기준 checkout 재실행과 구분한다. 변경한 24장의 압축 방식은 그 실패 조건에 관여하지 않으며,
  대상 페이지 `ResourceLoader.exists` 검사에는 오류가 없었다. fixture는 외부 검증용 untracked 파일로 남긴다.
- Counterproof: `baseline_yeonhwa_counterproof_29256_20261004182205270`,
  `baseline_restore_counterproof_60748_20261004182222487`. 두 wrapper/engine exit 1 확인.
- 최종 7-script warning scan 및 scoped diff check exit 0:
  `validation_34976_20261004183419850`. 종료 문구는
  `Godot warning scan passed with no GDScript warnings.`다. 이후 `.gd` 변경은 없다.
- 실제 런타임 import 검사는 `runtime_import_verify_64272_20261004175707658`:
  48개 자원(24장 × 2방식), `failures=[]`, engine/wrapper exit 0.
  모든 원본은 RGBA8/mode 0, 후보는 BPTC_RGBA/mode 2이며 mipmap 없음이 일치했다.
  ASTC payload도 생성·해시 기록했지만 모바일 실제 렌더 검증은 주장하지 않는다.

| 항목 | 상태 |
|---|---|
| 원본 24장 해시/크기 | 완료, 최종 PNG 바이트 불변 재검증 |
| 별도 파일명 Lossless/BPTC 임포트 | 완료, 실제 Vulkan 48-resource format 확인 |
| 24장 외곽/내부 시간축 수치 | 원본 셀·1080p·4K 모두 완료 |
| 실제 선택 화면 1920×1080 / 3840×2160 | 완료, 각 16 records 및 모든 결정적 프레임 보존 |
| 기준/후보 선택·전투 첫 플레이·60초 메모리 | 완료, Godot/WMI 분리, 환경 경합 명시 |
| 기준/후보 진입 비용 각각 3회 | 완료, 6회 모두 경합, quiet CPU null / UNBUDGETED |
| 집중 smoke / headless load / warning / diff | load·warning·diff·geometry 통과, 기존/비대상 RED는 위에 구분 |
| 정상 속도 사용자 화질 판정 | review_pending |

메모리 계수는 Godot 내부 texture/video bytes와 Windows 전용/공유 GPU 표본을 구분한다.
경합한 관측으로 프레임드랍 원인이나 하드웨어 교체 효과를 확정하지 않는다.
진입 예산 wrapper는 confirm→battle warmup 구간을 계측한다. 부팅 시 선택 화면 전체
예열 비용과 같은 구간으로 오해하지 않도록 별도 부팅 관측을 기록한다.

## 판정 경계

Codex는 수치와 검토 의견을 제공한다. 화질 합격/불합격은 선언하지 않는다.
Claude 검토와 사용자 정상 속도 판정 뒤 관제탑이 통과한 캐릭터만 착지한다.
본 트리 편집·통합·푸시는 수행하지 않는다. 환경/미측정/범위 밖 실패는
A 환경 / B 설계 결정 / C 측정 불가 / D 범위 밖 결함으로 구분해 기록한다.

| 분류 | 남은 판단 또는 제한 |
|---|---|
| A 환경 | 다른 게임·에디터·QA와 CPU/IO/GPU 경합. 비대상 headless 복귀 검사의 frame 제한 실패도 기준 fixture에서 재현됐다. |
| B 판정 필요 | 사용자 정상 속도 화질 판정과 캐릭터별 채택. 호란의 기존 승인 예외를 결함으로 취급하지 않는다. |
| C 측정 불가 | quiet CPU 0회로 비경합 로딩 인과 미확정. 브라우저 연결 부재로 HTML의 실제 UI 재생 검증 불가. |
| D 범위 밖 결함 | 기존 연화 번역 누락 및 한미량 큰 시트 import gate RED. 수정하거나 전체 GREEN으로 표시하지 않는다. |

정규화한 원시 영수증·24장별 수치·원본 및 import 해시는
[`character_select_compression_ab_evidence.json`](character_select_compression_ab_evidence.json)에 보존한다.
큰 PNG 프레임 자료는 위 D:/E: 결과 폴더에 있으며 Git에 중복 저장하지 않는다.

## 캐릭터별 후보 커밋

| 대상 | 커밋 SHA | production 변경 |
|---|---|---|
| 연화 | `8b0098a94de5c08c545a0fcbd74a32dd11204966` | 16개 `.import` |
| 호란 | `3864e4cc23383fccf99ceb965537d6de6a66ab6f` | 4개 `.import` + 호란 예외 목록 3경로 제거 |
| 세린 | `e3ab00706b36d01bb883639913b1af9738659656` | 4개 `.import` + 세린 v19 예외 목록 4경로 제거 |

호란·세린이 같은 Data 파일을 쓰지만 각 커밋에는 해당 캐릭터의 hunk만 들어 있다.
사용자가 통과시킨 캐릭터만 선택해 착지할 수 있다. 연화 예외 목록은 본 트리 WIP의 별도 항목이므로
착지 담당자가 통합 때 정리한다. 측정 도구·manifest·이 보고서·증거 JSON은 후속 별도 커밋이다.
본 트리 파일 편집, 통합, 푸시는 하지 않았다. 기존 해제 후보와 이번 격리 작업 트리·캐시는 보존한다.
