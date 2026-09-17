# 피드백 28 승인 자산과 삼라만상 8프레임 시트

- 브랜치: `codex/feedback28-bitmap-20260917`
- 기준 SHA: `53297a9ac511dd910cb7561dfaf69a569b53f704`
- 격리 작업 폴더: `D:/codex_tmp/feedback28_bitmap_20260917`
- 시안 승인 커밋: `5dadc450602a25c10b650fc705086a9dac807772`.
- 이번 승격 커밋의 parent/base는 위 시안 커밋이며 브랜치 최초 분기 base는 `53297a9ac511dd910cb7561dfaf69a569b53f704`다.
- 사용자 승인: 피드백28 비트맵 3종 승인, accepted 승격·lossless import·격리 editor import·Vulkan 자산 검사 및 삼라만상 8프레임 추가 생성 지시.
- 상태: 승인 자산 승격 완료, 관제탑 착지 대기 `review_pending`.
- 본 트리 소스 편집, 런타임 배선, 착지, push 없음. 착지는 관제탑 소관.

## 검토 대상

`qa/review_sheet.png`는 각 생산 PNG의 확대 보기와 24/32/64px 어두운·밝은 배경 비교다.
추가 자산 검증은 `qa/accepted_3172_20260917100830054/`의 실제 Vulkan 캡처와 로그다.
자산 전용 검증이므로 후속 게임 화면 배선 검증을 대신하지 않는다.

| 요청 | 승인 시안 PNG | 생산 크기 | 확정 accepted 경로 |
|---|---|---|---|
| C6-9 근두운비행 | `candidates/smasher_nimbus_ride_manual_icon_imagegen_v1.png` | 256×256 RGBA | `godot/assets/sprites/perks/accepted/feedback28/smasher_nimbus_ride_manual_icon.png` |
| C7-14 패배 측 엠블럼 | `candidates/scoreboard_defeat_skull_imagegen_v1.png` | 512×512 RGBA | `godot/assets/ui/hud/accepted/feedback28/scoreboard_defeat_skull.png` |
| D1-2 삼라만상 정적 | `candidates/samramansang_mugong_icon_imagegen_v1.png` | 128×128 RGBA | `godot/assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon.png` |
| D1-2 삼라만상 시트 | AutoSprite 추가 생성 | 1024×128 RGBA, 8×1, 8프레임 | `godot/assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon_sheet.png` |

각 확정 PNG에 같은 경로의 `.png.import`가 있다. 정적 3종은 승인 시안과 파일 SHA-256까지 동일하다.
경로·파일 SHA-256·import UID·cache 해시의 기계 판독 인계 목록은 `accepted_manifest.json`이다.

C6-9는 전리품 보상 카드와 파계승 카드에서 공유할 근두운비행 초식 그림 1종으로 해석했다.
별도의 파계승 인물 그림이나 다른 초식 아이콘은 생성하지 않았다.

## 현재 소스에서 확인한 규격과 소비자

- `docs/character_skill_perk_checklist.md` §4.1의 시각 계열·alias·작은 UI 가독성 계약을 읽었다.
  이 스냅샷의 체크리스트에는 책 그림 전용 숫자 규격은 없으므로 현재 책 PNG와 import를 함께 확인했다.
- `RuntimePerkIconRenderer.MANUAL_ICON_PATHS`의 기존 스매셔 책 아이콘 10종은 256×256이다.
  참고 책은 `smasher_geongon_hwanmun_manual_icon.png`이며 남색 표지, 좌측 제본, 세로 빈 제목란,
  기울기, 한지 단면을 유지했다. 근두운은 표지의 작은 원형 그림 대신 책 앞으로 전체 구름이 펼쳐진다.
- 확인한 본 트리 소스에는 `unlock_nimbus_ride` alias와 512×512 구체 아이콘이 있으나
  `MANUAL_ICON_PATHS`에는 근두운비행 전용 책 PNG가 없다. 따라서 기존 구체 PNG를 덮어쓰지 않는다.
- 전리품 결과는 `stage_clear_result_reward_icon_resolver.gd` 및 공용 카드 렌더러,
  Tower/파계승 카드는 `runtime_perk_tower_card_icon_renderer.gd` → 공용 choice card/icon renderer가
  후속 배선 확인 지점이다. 본 작업에서는 매핑·prewarm·카드 crop을 변경하지 않는다.
- C7-14 참고는 `ember_panel_flames_v1.png`와 manifest의 512×512 불씨 cell이다.
  `scoreboard_overlay_ember_panel_renderer.gd`는 body span 0.78을 선언한다.
  해골의 alpha>=32 실제 높이는 393px(512의 76.76%)로 해당 셀의 몸체 높이에 맞췄다.
  표시 위치·draw size는 이후 런타임 담당자가 불씨와 같은 rect로 검증해야 한다.
- D1-2는 일반 전설 장비의 테두리 규격이 아니라 `peerless_mugong_collection_manifest.json`의
  절세무공 규격을 따른다: 정적 128×128, 찢어진 한지, 끊어진 먹 이중 원, 절제된 고금 균열·주홍색.
  추가 지시에 따라 정적 인장과 같은 외곽을 갖는 8프레임 시트 1종을 만들었다.
  런타임 ID는 사용자가 지정한 `samra_mansang`이며 카탈로그에는 등록하지 않았다.

## 제작과 검사

- 3종 모두 Codex 내장 image_gen으로 각각 생성했다. 생성 프롬프트 전체는 `prompts.json`이다.
- `source/`에는 생성 원본 1254×1254 RGBA를 보존했다. `reference/`는 읽기 전용 참고 파일 복사본이다.
- `prepare_candidates.ps1`은 전체 원본 캔버스를 보존한 크기·여백 정규화와 검토판만 만든다.
  그림 재작성, 누끼 재처리, alpha 임계값 삭제, 부분 크롭을 하지 않는다.
- 수치 검사: 생산 크기 3/3, RGBA 3/3, 투명 코너 3/3, alpha>0 외곽 접촉 0픽셀.
- 시각 검사: 원본 전체 그림, 책과 전체 구름의 분리, 해골 실루엣, 한지/먹 계열,
  24/32/64px 어두운·밝은 배경에서 검토했다. 삼라만상의 작은 낱개 모티프는 24px에서 합쳐지지만
  먹 소용돌이 인장 계열은 유지되며 64px에서는 새·잎·깃털·꽃잎·물방울이 구별된다.
- 최초 시안의 수치 결과는 `qa/asset_qa.json`에 역사 기록으로 유지한다.
- 추가 시트: AutoSprite turbo 2초, 128px, 8프레임, 5 credits. 자산·job ID와 프롬프트는
  `source/samra_mansang_generation.json`, 원본 grid는 provider atlas JSON에 기록했다.
- 기존 `build_peerless_mugong_internal_motion_sheets.py` 소유자의 고정 외곽/내부 변화 전달을
  `build_samra_sheet.py`에서 재사용했다. 모든 프레임의 alpha/한지 외곽 차이는 0이며 첫 프레임은 정적 아이콘과 정확히 같다.
- 내부 변화 픽셀(정적 대비, 4 이상 RGB 변화): `0, 2412, 2552, 2877, 2898, 2909, 3062, 2967`.
  7→0 평균 RGB 차이 1.207은 인접 최대 2.363보다 작다. 파일 시트의 8개 프레임은 모두 다르다.
- 실제 Vulkan 픽셀 검사에서 32/64/128px 모두 8개 프레임이 서로 다르고, 고정 상단 영역은 모든 캡처에서 동일했다.

## 검증 판정

- GREEN: 자산 4종 lossless import, `CompressedTexture2D` 실제 로드, 각 셀의 투명 외곽,
  1280×840 Vulkan Mobile/RTX 5070 실제 창 렌더 8프레임 캡처, 자산 QA `.gd` 집중 warning scan.
- 의도적 RED: 시트의 기대 너비를 896으로 바꾼 격리 검사에서 실제 1024 너비를 검출하고 exit=3.
  정상 검사와 Vulkan 경로는 실제 1024×128로 통과했다.
- 전체 프로젝트 headless: 격리 트리의 기존 폰트 import cache 누락으로 preload/compile 오류가 발생했다.
  최초 원인은 `NanumSquareB.ttf-*.fontdata` 누락이다. 신규 PNG 4종의 import/load 성공과 분리한다.
- 미실행: 전체 nightly, 생산 게임 카드/전광판 배선 및 해당 화면 재현. 실행/배선 코드는 변경하지 않았다.

## 재현과 인계

1. `py -3 docs/art_candidates/feedback28_bitmap/build_samra_sheet.py --cols 3 --rows 3 --frames 8`
   provider atlas가 선언한 3×3 중 앞 8프레임을 8×1로 준비한다. 원본 크기로 grid를 추정하지 않는다.
2. `docs/art_candidates/feedback28_bitmap/run_asset_verification.ps1`은 task-local editor import,
   imported load, 의도적 잘못된 너비, Vulkan 8프레임, 집중 warning scan, 별도 전체 load를 수행한다.
   모든 생성 Godot 프로세스는 BelowNormal이며 고유 로그를 쓰고 wrapper는 caller priority를 복원한다.
3. `.godot`와 import cache는 커밋하지 않는다. sidecar UID/remap과 해시 검증된 cache 사본은
   격리 트리에 준비되어 있다. 본 트리 editor/game은 종료하거나 수정하지 않았다.
4. 후속 배선 시 삼라만상 시트는 `(cols=8, rows=1, frames=8, cell=128)` 및 250ms 프레임/2초 루프를
   사용한다. 현재 공용 기본 cadence는 110ms이므로 기존 절세무공처럼 ID별 250ms 등록이 필요하다.
   본 작업에서는 그 매핑을 편집하지 않았다.

실제 게임의 배선과 생산 화면 QA, 착지는 관제탑 및 후속 런타임 담당 범위다.

## 2026-09-17 후속: 근두운활주 초식 구슬 1종

- 지시: `docs/feedback28_nimbus_glide_dash_icon_codex_directive_2026_09_17.md`.
- 브랜치: `codex/feedback28-nimbus-glide-icon-20260917`.
- base: `bfebb0cb9dd5115836aaaff40654c2af30b6543d` (분기 및 커밋 준비 시 본 트리 최신 HEAD).
- 격리 폴더: `D:/codex_tmp/feedback28_nimbus_glide_20260917`.
- 상태: accepted 승격 및 격리 후보 커밋, 관제탑 착지 대기 `review_pending`.
  이 절의 커밋 SHA는 최종 인계 응답 및 `git log -1 --format=%H -- README.md`로 확인한다.
- accepted: `godot/assets/sprites/skills/accepted/feedback28/smasher_nimbus_glide_dash_skill_orb.png`
  및 같은 경로의 `.png.import`.
- PNG SHA-256: `8be8d139bdfb2df5601f6637a4592b6c9d39a8e3ce0e4ae06a29550fa1153b2d`.
  import UID: `uid://b231o54bdpx8n`.

### 그림과 프레임 검수

Codex 내장 image_gen으로 1회 생성했다. 프롬프트 전체는
`source/nimbus_glide_dash_prompt_v1.txt`, 생성 원본은
`source/nimbus_glide_dash_imagegen_v1.png` (1254×1254 RGBA)다.
참고 3종은 base blob/LFS SHA-256과 본 트리 파일 일치를 확인한 뒤 읽었다.
기존 비행 구슬을 편집 참조로 제공하고 내부 현상만 수평 활주로 생성했다.
후처리는 전체 캔버스를 512×512로 Lanczos 축소한 것뿐이다.
부분 크롭, 그림 합성·재작성, 색 보정, 알파 임계값 삭제는 하지 않았다.

`prepare_nimbus_glide.py`는 생산 후보와 검토판을 재현한다.
생산 후보와 accepted 파일의 바이트가 같고, 투명 코너 4개와 alpha>0 외곽 접촉 0픽셀을 확인했다.
원본의 극미한 외곽 알파 3픽셀은 전체 캔버스 축소에서 사라졌으며 별도 누끼/삭제를 적용하지 않았다.
상세 수치와 해시는 `qa/nimbus_glide_asset_qa.json`에 있다.

금색 픽셀(alpha≥128)을 4방위 장식 부근을 제외한 각도에서 측정한 원 피팅 결과:

| 항목 | 형제 3종 공통 | 활주 생산 PNG |
| --- | --- | --- |
| 금테 외경 | 480.474px | 480.748px |
| 금테 중심 | (255.949, 256.294) | (255.931, 256.187) |
| 바깥 금색 rail 중앙 두께 | 5.338px | 5.280px |
| 투명 코너 / 외곽 접촉 | 4 / 0 | 4 / 0 |

4방위 장식은 같은 축·위치에 있으며 비행 참고와 각 구역의 금색 경계 차이는 최대 1 생산 픽셀이다.
같은 프레임 치수를 맞췄다는 판정이며, 생성 결과가 기존 프레임과 픽셀 단위로 동일하다는 뜻은 아니다.

- `qa/nimbus_glide_review_sheet.png`: 전체 생성 원본, 비행과 활주 나란히, 24/32/40/56/64px 어두운·밝은 배경.
- `qa/nimbus_glide_stage2_style_comparison.png`: 공통 아트 디렉션에서 지정한 Stage 2 기준 캡처와 정적 비교.
  원 캡처는 `reference/nimbus_glide_stage2_style_reference.png`에 보존했으며 새 런타임 배선 증거가 아니다.
- 32px에서 비행의 양쪽으로 솟는 구름과 활주의 수평 흰 띠·오른쪽 머리가 구분된다.
  24px에서도 가로 실루엣은 남지만 작은 구름 말림과 바람 갈래의 세부는 합쳐진다.
- 아트 판정: **대체로 부합**. 수평의 큰 흰 구름, 부드러운 청색 명암과 한국 판타지 구름 형태가 읽힌다.
  인물·번개·보라/노랑 에너지는 없다. 형제 구슬과의 연속성을 유지한 금테와 배경의 가는 구름 질감은
  Stage 2 기준보다 세밀하고 밝다. 전체 HUD의 화풍 통일 완료를 뜻하지 않는다.

### 검증과 인계 범위

최종 증거: `qa/nimbus_glide_43296_20260917122218906/`.
`run_nimbus_glide_verification.ps1` 실제 exit=0, 터미널:

```text
NIMBUS_GLIDE_ASSET_VERIFICATION passed accepted=1 imported_load=2 negative_exit=3 vulkan_captures=1 warnings=0 full_project_load=red
```

- GREEN: task-local **windowed editor** import, lossless `compress/mode=0`, mipmaps 없음,
  `CompressedTexture2D` 실제 로드 2종(비행 참고·활주), 512×512 및 전체 알파 roundtrip 일치.
- GREEN: Vulkan 1.4.325 / Forward Mobile / RTX 5070, 실제 창 1180×900 캡처 1장
  `nimbus_glide_vulkan.png`. 512px와 실제 24/32/40/56/64px를 양 배경에서 확인했다.
- GREEN: `run_warning_scan.ps1 -Paths res://tools/nimbus_glide_display_qa.gd`,
  checked 1/1, no GDScript warnings. `git diff --check` 통과.
- 의도적 RED: QA 기대 너비만 448px로 바꾼 fixture에서 실제 512px를 검출, exit=3 및
  `NIMBUS_GLIDE_SIZE_FAIL`. 원본·accepted·실행 배선은 변경하지 않았다.
- 환경 RED: 전체 프로젝트 `run_headless_load_check.ps1`은 실행했으나 sparse 트리에서
  제외한 기존 `main_menu_ink_cloud_mask.tres`, `NanumSquareB.ttf` 등 리소스가 없어 실패했다.
  엔진 exit=0에도 wrapper가 오류를 검출했다. 오류 발췌와 전체 로그 위치는
  `full_headless_load_excerpt.txt`에 있다. 신규 아이콘 imported load 성공과 구분한다.
- 첫 warning 실행은 scanner가 수집하지 않는 루트 경로를 지정해 실패했다.
  QA를 scratch의 `tools/` 아래 복사해 실제 1개 스크립트 검사로 바로잡았다.
  첫 실패 실행 `nimbus_glide_7928_20260917122057370`은 격리 폴더에 남기고 커밋에서 제외했다.
- 미실행/후속: 전체 nightly, 실제 게임 초식 슬롯 배선·쿨다운/잠금 상태 화면 QA.
  자산 전용 창은 생산 게임 화면 검증을 대신하지 않는다.

기존 소비자는 `scripts/resources/battle_skill_icon_paths.gd`의 `nimbus_glide_dash`와
`scripts/characters/smasher_nimbus_skill_runtime.gd`의 `CARD_ICON_PATHS[GLIDE_DASH]`다.
base에서 둘 다 비행 구슬을 사용함을 확인했다. 이 매핑과 씰·프리웜은 편집하지 않았다.
본 트리 파일 편집, 런타임 배선, 착지, push는 없으며 이후 교체는 관제탑 범위다.
검증 프로세스는 고유 로그와 확인된 BelowNormal priority를 사용했고 wrapper는
`finally`에서 caller priority를 복원했다. 기존 사용자 editor/game은 종료하지 않았다.
