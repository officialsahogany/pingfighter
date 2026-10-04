# 캐릭터 선택 시트 압축 화질 비교: 연화·호란·세린 (Codex 인계)

2026-10-05: 2번 후보(전투 중 선택 시트 해제, `codex/select-warm-set-release-20261004` = `e33972704`)는
선택 화면 복귀가 1.71~3.59초에서 76.01~82.74초로 늘어 즉시 반영을 보류했다. 관제탑 추천 1번(무압축 시트의
압축 화질 비교)에 Codex 검토가 동의했고, 사용자가 그 검토를 전달했다.
import 설정은 비트맵 자산 레인이라 CLAUDE.md 분담상 Codex 몫이다. 화질 검토 의견은 Claude가 내고, 최종 판정은 사용자가 한다.

## 0. 기준

- 기준선: 이 문서를 들인 커밋 이후의 최신 HEAD. 격리 브랜치에서 작업하고 커밋 SHA를 보고한다.
- 본 트리(`D:/main/bosspong`) 편집, 통합, 푸시 금지. 착지는 관제탑이 한다.
- 2번 후보 브랜치 `e33972704`는 보존만 한다. 이번 작업에 섞지 않는다.

## 1. 근거 (실측과 추정을 구분)

실측 출처는 `e33972704`의 `docs/character_select_warm_set_battle_release_report.md` 고정 시작 카드 비교다.

- `RENDER_TEXTURE_MEM_USED` / `RENDER_VIDEO_MEM_USED`는 Godot 내부 할당량이다. Windows 전용 VRAM 사용량과 같은 값이 아니다.
- 기준 전투 중 텍스처 9.72~9.74GiB, 비디오 메모리 11.11~11.37GiB. 진입 중 비디오 최대값은 11.41GiB(12,247,249,024바이트 = 12.25GB).
- 같은 실행의 Windows WMI 관측(기준 전투 중 전용 8.71~8.96GiB, 공유 2.79~2.91GiB)은 다른 작업과 경합한 상태의 표본이다.
  메모리 부담은 크지만, 이 측정만으로 프레임드랍의 원인을 확정하지 않는다.
- 전투 중에 내린 선택 화면 전용 시트는 78장, 5.54GiB였다(실측 차이). import 설정으로 계산한 값 5.535GiB와 맞는다.
  그중 무압축(`compress/mode=0`) 44장이 4.37GiB, 이미 BPTC인 34장이 1.16GiB다.
- 무압축 44장 중 한미량 20장(1.99GiB)은 제외한다. controlled A/B에서 BPTC가 긴 남색 외곽에 색 블록 반짝임을 더하는 것이
  재현됐다(`docs/character_select_live2d_edge_stabilization_contract.md` §5).
- 이번 대상은 나머지 24장, RGBA8 2.384GiB다. BPTC(1바이트/픽셀)로 바꾸면 0.596GiB, **예상** 절감 1.788GiB다.
  메타데이터 계산이며 적용 후 실측이 아니다. 실측은 이 작업의 산출물이다.
- 현재 BPTC 시트와 대상 무압축 시트의 `.import` 차이는 `compress/mode`(2 / 0)와 `compress/high_quality`(true / false) 두 줄뿐이다.
- 이 방식은 시트를 내렸다가 다시 읽지 않으므로 선택 화면 복귀에 추가 대기를 도입하지 않는다.
  부팅 로딩에 미치는 영향(압축 해제 감소, 읽는 양 변화)은 모른다. 측정한다.

## 2. 대상 24장

경로 앞부분은 `res://assets/ui/character_live2d/`다. 크기는 현재 가져온 크기, MiB는 RGBA8 기준이다.

연화 16장 (HEAD 코드에 무압축 예외 목록 없음):

```text
yeonhwa/yeonhwa_upperbody_idle_v6_page00.png ~ page03.png      5120x5120  각 100.0
yeonhwa/yeonhwa_upperbody_click_v6_page00.png ~ page03.png     5120x5120  각 100.0
yeonhwa/yeonhwa_upperbody_chest_v6_page00.png ~ page03.png     5120x5120  각 100.0
yeonhwa/yeonhwa_fullbody_55_idle_v1_page00.png ~ page03.png    5120x5120  각 100.0
```

호란 4장 (`character_select_data.gd` 예외 목록, 주석 "Approved 1536 quality exception". 목록에는 page00~02만 있고 page03은 목록 없이 무압축):

```text
horan_sangun_gunner_upperbody_autosprite_legacy1536_v1_idle_loop49_realesrgan_x4plusanime_hq1536_lossless_paged_page00_r1_safe.png  6144x6144  144.0
horan_sangun_gunner_upperbody_autosprite_legacy1536_v1_idle_loop49_realesrgan_x4plusanime_hq1536_lossless_paged_page01_safe.png     6144x6144  144.0
horan_sangun_gunner_upperbody_autosprite_legacy1536_v1_idle_loop49_realesrgan_x4plusanime_hq1536_lossless_paged_page02_safe.png     6144x6144  144.0
horan_sangun_gunner_upperbody_autosprite_legacy1536_v1_idle_loop49_realesrgan_x4plusanime_hq1536_lossless_paged_page03_safe.png     1536x1536    9.0
```

세린 4장 (`character_select_data.gd` 예외 목록. 같은 목록의 스틸·v17·legacy1536 경로는 이번 대상 밖):

```text
viper_serin_hwangyeok_bandit_fullbody_5head_reference_verticalkick_max97_autosprite_v19_page00_safe.png ~ page03_safe.png  5120x5120  각 100.0
```

호란 1536 페이지는 승인된 품질 예외로 기록돼 있다. 결함으로 취급하지 말고, 사용자 판정 없이 바꾸지 않는다.

## 3. 할 일

1. **기준 기록.** 엣지 안정화 계약 §3.1대로 시트별 production 소비 상태(대기 루프, 클릭, 가슴 클릭, 전신 화면, 선택 확정 등),
   grid, frame count, cell size, filter, mipmap, import mode와 PNG·`.import` SHA-256을 기록한다.
2. **바꾸는 것은 압축 설정 두 줄뿐.** `compress/mode=2`, `compress/high_quality=true`. 원본 PNG, 해상도, 배율, crop, transform,
   filter, mipmap, 페이지 구성, 그 밖의 import 키는 그대로 둔다.
3. **A/B는 계약 §3.3대로.** 같은 코드 트리에서 바이트가 같은 PNG 두 벌을 다른 파일명·다른 `.import`로 두고 비교한다.
   생성된 `.ctex`가 의도한 mode인지 확인한다. import는 격리 트리에서만 실행한다. 본 트리나 에디터가 연 프로젝트에서 headless `--import` 금지.
4. **실제 선택 화면에서 움직임으로 비교.** 실제 character-select Vulkan renderer에서 각 시트가 쓰이는 상태를 전부 재생한다.
   - 루프 시트는 처음부터 끝까지, 마지막 프레임에서 첫 프레임으로 넘어가는 이음부까지 본다.
   - 클릭·가슴 클릭 시트는 대기에서 시작해 동작을 거쳐 대기로 돌아오는 전환까지 본다.
   - 1920x1080(계약 기준)과 3840x2160(사용자 화면, 미리보기가 더 크게 그려져 블록이 더 잘 보인다) 두 해상도에서 본다.
   - 어두운 배경·밝은 배경 합성과 실제 선택 화면 배경을 함께 본다.
   - VRAM 압축은 손실 압축이다. 정지 화면뿐 아니라 외곽의 색 블록과 움직일 때의 반짝임까지 확인한다.
5. **수치.** 캐릭터 알파로 마스크하고 외곽 띠(알파 > 0.5의 dilate(3) XOR erode(3))와 안쪽을 따로 잰다.
   - shimmer: 외곽 띠의 |(A−B)[f+1] − (A−B)[f]|를 안쪽과 비교
   - crawl 증폭: 외곽 띠의 mean|A[f+1]−A[f]| / mean|B[f+1]−B[f]|
   - 색차 뒤집힘 비율(16단계 초과)
   - 가장 나쁜 프레임 쌍의 3배 nearest 확대판

   참고값: 벼리는 BPTC로 증폭 1.04~1.08, 외곽 shimmer가 안쪽 이하, 색차 뒤집힘 0.23% 이하였다. 참고값이지 자동 합격선이 아니다.
6. **사용자 판정 자료.** 캐릭터·동작별로 같은 프레임·같은 게임 배율의 좌우 비교를 정상 속도로 볼 수 있게 만든다.
   영상 인코딩이 결함을 만들거나 가리지 않게 무손실 또는 그에 가까운 설정을 쓰고 설정을 적는다.
   격리 트리에서 실제 선택 화면을 띄워 볼 수 있는 실행 명령도 함께 준다. 결과 폴더 경로를 보고서에 적는다.
7. **메모리 실측.** 2번 후보 보고서와 같은 방법·조건으로 기준(HEAD)과 후보를 둘 다 잰다:
   선택 화면 대기, 전투 첫 플레이, 전투 60초. Godot 내부 할당량은 바이트와 GiB로, Windows WMI는 따로 적는다. 경합 여부를 기록한다.
8. **진입 로딩 비용.** 선택 화면 시트는 부팅 때 예열된다. `godot/tools/run_entry_loading_budget.ps1`를 기준·후보 각각 새 프로세스 3회로 돌려
   `read_mib`와 `quiet_cpu_seconds`를 보고한다. `entry_loading_budget.json`은 바꾸지 않는다.
9. **예외 목록.** BPTC로 바꾼 호란·세린 경로는 `godot/scripts/ui/character_select_data.gd`의
   `large_live2d_lossless_exception_paths`에서 뺀다. 연화 목록은 본 트리 미커밋 WIP(`character_select_yeonhwa_data.gd`)에만 있으니
   후보에서는 `.import`만 바꾸고, 목록 정리는 착지 때 관제탑이 맞춘다.
10. **커밋은 캐릭터별로.** 연화, 호란, 세린을 따로 커밋해 사용자가 통과시킨 것만 골라 착지할 수 있게 한다.

## 4. 판정과 반영

- 판정 기준: 같은 시트의 현재 무압축 버전보다 정상 속도·게임 배율에서 눈에 띄게 나빠지지 않아야 한다.
  확대판이나 수치로만 보이는 차이는 기록만 하고 불합격 사유로 쓰지 않는다.
- Codex는 수치와 의견을 보고하고 합격·불합격을 선언하지 않는다. Claude가 검토 의견을 내고, 사용자가 실제 움직임을 보고 최종 판정한다.
- 통과한 시트만 관제탑이 착지한다. 본 트리 반영은 에디터 포커스 재임포트 경로로 한다.
- 불합격 시트는 무압축으로 남기고, A/B 근거를 production record와 예외 주석에 남긴다(계약 §6).

## 5. 비범위

한미량, PNG·해상도·프레임 수·배율 변경, 전투 중 해제 등 수명 변경(2번 후보), 이미 BPTC인 34장, 공유 스틸·카드·기술 아이콘.

## 6. 완료 조건

1. 24장 전부의 A/B 수치와 사용자 판정 자료(두 해상도).
2. `.import`와 `.ctex` mode 일치 확인.
3. 3절 7번 메모리 실측표(기준·후보).
4. 3절 8번 진입 로딩 비용 기준·후보 비교.
5. 표준 게이트: 격리 트리 `run_headless_load_check.ps1`, `.gd`를 바꿨으면 `run_warning_scan.ps1 -Paths`, 캐릭터 선택 집중 스모크,
   `git diff --check`. `character_select_large_sheet_import_smoke`는 HEAD에 예외 처리가 없어(본 트리 WIP에만 있음) 기준에서도 RED다.
   통과 여부가 아니라 기준·후보의 실패 경로 집합을 비교한다.
6. 보고서 `docs/character_select_compression_ab_report.md`: 실측과 추정 구분, 단위는 GiB(2^30바이트)와 원 바이트 병기,
   막힌 항목은 A 환경 / B 설계 결정 필요 / C 측정 불가 / D 범위 밖 결함으로 분류.

## 7. 규칙

- 격리 브랜치에 커밋해 SHA 보고, 본 트리 편집·통합·푸시 금지, 착지는 관제탑.
- 그림을 바꾸지 않는다. import 설정 외의 자산 변경 금지.
- Godot 내부 할당량과 Windows 전용 VRAM을 섞어 쓰지 않는다. 예상치를 실측처럼 쓰지 않는다.
  이번 측정으로 프레임드랍 원인을 확정했다고 쓰지 않는다.
