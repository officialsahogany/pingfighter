# 피드백 28 비트맵 3종 — 승인 대기

- 브랜치: `codex/feedback28-bitmap-20260917`
- 기준 SHA: `53297a9ac511dd910cb7561dfaf69a569b53f704`
- 격리 작업 폴더: `D:/codex_tmp/feedback28_bitmap_20260917`
- 상태: `review_pending`, 사용자 시안 승인 대기. accepted 승격/import는 미실행.
- 이 시안 커밋은 검토물을 보존하는 후보 커밋이며 자산 승인·런타임 적용·착지 완료를 의미하지 않는다.
- 본 트리 소스 편집, 런타임 배선, 착지, push 없음. 착지는 관제탑 소관.

## 검토 대상

`qa/review_sheet.png`는 각 생산 PNG의 확대 보기와 24/32/64px 어두운·밝은 배경 비교다.
이 검토판은 비트맵 자산 검토이며 실제 게임 렌더 검증을 대신하지 않는다.

| 요청 | 후보 PNG | 생산 크기 | 승인 후 예정 accepted 경로 |
|---|---|---|---|
| C6-9 근두운비행 | `candidates/smasher_nimbus_ride_manual_icon_imagegen_v1.png` | 256×256 RGBA | `godot/assets/sprites/perks/accepted/feedback28/smasher_nimbus_ride_manual_icon_imagegen_v1.png` |
| C7-14 패배 측 엠블럼 | `candidates/scoreboard_defeat_skull_imagegen_v1.png` | 512×512 RGBA | `godot/assets/ui/hud/accepted/feedback28/scoreboard_defeat_skull_imagegen_v1.png` |
| D1-2 삼라만상 | `candidates/samramansang_mugong_icon_imagegen_v1.png` | 128×128 RGBA | `godot/assets/sprites/perks/accepted/feedback28/samramansang_mugong_icon_imagegen_v1.png` |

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
  현재 계열의 8프레임 내부 모션은 본 요청의 정적 비트맵 3종 범위에 포함하지 않았다.
  삼라만상의 새 런타임 ID는 등록하거나 추정하지 않았다.

## 제작과 검사

- 3종 모두 Codex 내장 image_gen으로 각각 생성했다. 생성 프롬프트 전체는 `prompts.json`이다.
- `source/`에는 생성 원본 1254×1254 RGBA를 보존했다. `reference/`는 읽기 전용 참고 파일 복사본이다.
- `prepare_candidates.ps1`은 전체 원본 캔버스를 보존한 크기·여백 정규화와 검토판만 만든다.
  그림 재작성, 누끼 재처리, alpha 임계값 삭제, 부분 크롭을 하지 않는다.
- 수치 검사: 생산 크기 3/3, RGBA 3/3, 투명 코너 3/3, alpha>0 외곽 접촉 0픽셀.
- 시각 검사: 원본 전체 그림, 책과 전체 구름의 분리, 해골 실루엣, 한지/먹 계열,
  24/32/64px 어두운·밝은 배경에서 검토했다. 삼라만상의 작은 낱개 모티프는 24px에서 합쳐지지만
  먹 소용돌이 인장 계열은 유지되며 64px에서는 새·잎·깃털·꽃잎·물방울이 구별된다.
- 승인 전이므로 Godot accepted 파일/import/실제 Vulkan 검증은 미실행이다.
  `.gd` 변경은 없다. 전체 headless load/nightly는 실행하지 않았다.

## 승인 후 확정 범위

1. 승인된 후보를 표의 versioned accepted 경로로 복사하고 파일 해시 일치를 기록한다.
2. PNG당 lossless `.png.import`, no mipmaps, alpha border fix, non-premultiplied 설정을 준비한다.
3. 본 트리의 실행 중인 editor/game은 유지한다. 격리된 소규모 editor import 프로젝트에서
   자산만 import하고 matching cache를 후보 트리에 복사한다. headless `--import`는 사용하지 않는다.
4. import된 texture load/크기/alpha와 창 기반 Vulkan 자산 표시를 확인한다.
5. 정확한 자산·import·인계문서만 격리 브랜치에 커밋하고 base/tip SHA와 `review_pending`을 보고한다.

실제 게임의 배선과 생산 화면 QA, 애니메이션 추가, 착지는 본 비트맵 인계 이후 별도 담당 범위다.
