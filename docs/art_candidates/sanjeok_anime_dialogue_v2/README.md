# 산적 일러스트와 대화 배치 v2

후속 사용자 지시(5.5등신·상반신 중심)는 [v3 결과](../sanjeok_55head_upperbody_v3/README.md)로 적용·검증했다. 아래 v2는 이전 단계의 보존 기록이다.

2026-09-12 사용자 요청에 따라 현재 작업 트리에 소스 반영. 커밋·스테이징 없음.

## 변경

- 산적만 별도 액자와 명판을 제거하고, 760×750 기준 `(-24, 70, 448, 672)`의 입상 일러스트를 공용 대화창 뒤에 그린다. 대사·독백·선택·결과의 기존 상태와 클릭 영역은 유지한다. 일반 NPC 폴백 배치는 유지한다.
- 기존 산적의 남성 체형, 상투, 수염, 호랑이 가죽, 팔짱을 보존하고 현재 한미량 v47 / 세린 v5 캐릭터 선택 정지화를 그림체 참고로 사용했다. 깨끗한 애니 선화·셀 채색으로 기본/협박 포즈를 생성했다.
- 그림자는 기본 포즈와 같은 알파의 RGB(20,20,20) 실루엣이다. 대화창 명판 하나가 `???` / `산적`을 표시하며 독백에서는 사라진다.

런타임 에셋 디렉터리: `godot/assets/sprites/tower/noncombat/sanjeok_npc/`

- `sanjeok_portrait_closed_sleeve_anime_imagegen_v2.png`
- `sanjeok_portrait_sleeve_raised_anime_imagegen_v2.png`
- `sanjeok_portrait_shadow_anime_imagegen_v2.png`

각 768×1152 RGBA, 무손실·밉맵 없음. GPU 비압축 합계 10.125 MiB. 원본 v1은 보존했다. 생성기는 built-in `image_gen`; 전체 프롬프트는 `prompts.md`, 생성 원본은 `source/`, 오프라인 키 제거/축소는 `prepare_assets.ps1`에 있다. 첫 생성의 체크무늬 배경은 채택하지 않았으며, 후속 단색 매젠타 소스를 투명 PNG로 준비했다.

## 검증 상태

- 오프라인 픽셀 검사: exit 0 / `sanjeok_asset_pixels: ok`. 매젠타 번짐 0, 기본/그림자 알파 불일치 0. `qa/asset_pixels.txt`.
- 기존 에디터가 3개 새 리소스를 임포트했다. `.ctex` 존재와 import 기록의 source MD5 일치 확인. `qa/import_receipt.json`.
- 접촉 경로 `git diff --check`: exit 0.
- 스모크, 접촉 `.gd` 경고 스캔, headless load, 산적 Vulkan wrapper: 각각 exit 1, 모두 **실행 전 환경 차단**. `D:\tmp\stutter_audit_0902\LANE_BUSY.flag` (01:51:44 작성)가 다른 세션의 성능 측정 레인을 점유하고 있다. 토큰이나 플래그를 변경하지 않았다. 런타임 GREEN이나 렌더 승인을 주장하지 않는다.
- 새 배치의 역방향 검출과 실제 픽셀 캡처는 잠금 해제 후 실행해야 한다. 새 게임 세션에서 변경된 리소스를 읽는다.

## 잠금 해제 후 남은 검증

`godot/`에서 표준 wrapper 실행:

```powershell
./tools/run_smoke_tests.ps1 -Tests @('res://tests/feedback24_c_art_wiring_smoke.gd','res://tests/tower_sanjeok_event_smoke.gd','res://tests/tower_scripted_event_dialogue_line_smoke.gd','res://tests/tower_taiji_elder_rpg_dialogue_smoke.gd')
./tools/run_warning_scan.ps1 -Paths @('scripts/tower_ascent/tower_sanjeok_portrait_art.gd','scripts/tower_ascent/tower_scripted_event_presentation_state.gd','scripts/tower_ascent/tower_ascent_flow_renderer.gd','tests/feedback24_c_art_wiring_smoke.gd','tools/tower_scripted_event_visual_qa.gd')
./tools/run_headless_load_check.ps1
./tools/run_tower_scripted_event_visual_qa.ps1 -Sanjeok
./tools/run_tower_scripted_event_visual_qa.ps1
```

`SANJEOK_DETACHED_PORTRAIT_REVERSE=1`을 테스트 프로세스에만 설정해 art-wiring 스모크가 부착/단일 명판 단언에서 RED인지 확인한다. `FB24_C_BAD_PATH=1`은 경로 오류 RED. 각 환경변수 원복 후 동일 스모크 GREEN을 확인한다. 현재 두 RED는 미실행이다.

산적 Vulkan은 760×750의 기본/그림자/독백/결제/선택/협박 및 2020×1246, 2856×2151의 기본 장면을 캡처한다. 실제 생성 후 `godot/.godot/codex_captures/tower_scripted_event/`에서 확인할 것. 이 문서 작성 시 새 런타임 캡처는 없다.

`qa/preexisting_renderer.diff`는 작업 전 renderer의 별도 WIP 기록이다. 해당 행로 현지화/무혼 픽업 수정은 이번 작업에 포함하지 않았으며 보존했다.
