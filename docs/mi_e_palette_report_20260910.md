# MI-E 버튼·시작 문구 팔레트 검증

작업 기준 HEAD는 `bf763d0d8b909df31f1d923a365c575fefb4e108`, 작업 브랜치는
`fix/plaza-lingpet-egg-full-roster-test`다. 메인 작업 폴더에 적용한 미커밋 후보이며,
스테이징·커밋·착지는 하지 않았다. 아래 검증은 이번 세션에서 직접 실행했다.

## 변경과 소비 경로

- `godot/scenes/main_menu.tscn`: 온라인 버튼, 종료 확인 예/아니오 버튼 및 숨겨진
  MENU/QUIT 버튼이 공유하는 스타일을 먹·한지 계열로 변경했다. normal/hover/pressed의
  테두리는 같은 먹회색이다. hover는 내부 밝기를 올리고 pressed는 먹 농도를 높인다.
  focus는 기존 외곽선을 제거하고 실루엣 안쪽 2px부터 한지색 반투명 면으로 표시한다.
  위치·버튼 크기·모서리 반경·폰트 크기·기존 버튼 글자 외곽선 두께는 유지했다.
- `godot/scripts/ui/main_menu_touch_start_prompt.gd`: 글자 속을
  `(0.16, 0.15, 0.135)` 먹색으로 바꾸고 프롬프트의 검정 외곽선을 제거했다.
  문안·번역·펄스·입력 통과·장식 위치 및 `HAIRLINE_COLOR (176,141,87)`은 유지했다.
- 시작 버튼 자체는 `main_menu_scene.gd`에서 투명 스타일로 덮어쓰므로, 중앙 문구를
  위 전용 소유자에서 수정해야 실제 화면에 반영된다. 장면/전환 소유자는 수정하지 않았다.
- UI-007 공용 `hwangyeok_unified_button_drawer.gd`는 금색/청록색 비트맵을 사용한다.
  해당 공용 자산의 재제작·탈색은 이번 팔레트 범위를 넘고 버튼에 금색을 추가하지 말라는
  요구와 충돌하므로 흡수하지 않았다. 기존 장면 내 스타일 범위를 확장하지 않았다.

금테가 구워진 두 판은 HEAD의 LFS 객체 SHA-256과 현재 원본 SHA-256이 일치한다.
베이커의 `FRAME_INSET_PX = 18`, 판, 타이틀, 매니페스트는 이 작업에서 수정하지 않았다.

| 판 | SHA-256 |
| --- | --- |
| logo | `97521200fd97376207fc69d63c313f5af863dca0709846ec4e11587c80af152e` |
| no_logo | `10262397e83ee0f418bd90c7ef91197d76ec555011c4020147978521dd3ba174` |

## 13.4 실제 입력·픽셀 게이트

`main_menu_mi_e_palette_smoke.gd`는 실제 장면을 띄우고 `Viewport.push_input`으로
마우스 진입 → 누름 → 버튼 밖으로 이동 → 놓기를 구동한다. 종료창은 생산 게임패드
취소 입력으로 열고 닫는다. 무관한 ambient/prompt 시계만 고정해 프레임 간 차이를 측정한다.
온라인 이동·종료 동작이 바깥에서 놓기로 실행되지 않는 역방향 단언도 포함한다.

1920×1080 실창, Godot 4.6.2, Vulkan Mobile, RTX 5070에서 확인했다.
새 래퍼는 `-AllowDuringPlay`, BelowNormal 확인, 실행별 고유 로그, `finally` 우선순위 복구를 사용한다.

| 버튼 | hover 내부 휘도 변화 | press − hover | focus − idle | 외부 hover/press/focus 변경 픽셀 | idle 복귀 차이 |
| --- | ---: | ---: | ---: | --- | ---: |
| 온라인 | +0.093851 | −0.123060 | +0.077691 | 0 / 0 / 0 | 0 |
| 종료 예 | +0.110695 | −0.159091 | +0.087477 | 0 / 0 / 0 | 0 |
| 종료 아니오 | +0.098782 | −0.143083 | +0.078511 | 0 / 0 / 0 | 0 |

외부 표본은 버튼 사각 영역 바깥 4px 띠 전체와 둥근 실루엣 바깥의 네 사각 모서리
2×2px다. 델타는 허용 오차 없이 RGBA 픽셀 동일성으로 판정한다.
테스트 프로세스에서 hover 스타일만 복제해 사각 외곽선/4px 확장을 주입한 RED는
온라인 2424px, 예/아니오 각각 1776px 변화를 검출했다. 엔진과 래퍼 모두 exit 1,
`UI-008 ... outside silhouette rectangular-corner delta must be zero` 오류가 발생했다.
RED는 생산 파일을 수정하지 않았으며 후속 최종 GREEN 래퍼는 exit 0이다.

최종 실창 캡처를 직접 확인했다. 먹빛 프롬프트 글자 속이 한지에서 읽히며 온라인 버튼과
종료 확인 버튼의 한국어 글자가 내부에 들어가고 금테와 겹치지 않는다.

- [idle](D:/tmp/mi_e_20260910/vulkan_final/35436_20260910093522729/online_idle.png)
- [hover](D:/tmp/mi_e_20260910/vulkan_final/35436_20260910093522729/online_hover.png)
- [pressed](D:/tmp/mi_e_20260910/vulkan_final/35436_20260910093522729/online_pressed.png)
- [종료 확인 hover](D:/tmp/mi_e_20260910/vulkan_final/35436_20260910093522729/quit_yes_hover.png)
- [최종 픽셀 수치](D:/tmp/mi_e_20260910/vulkan_final/35436_20260910093522729/pixel_receipts.json)
- [RED 픽셀 수치](D:/tmp/mi_e_20260910/vulkan_red/17748_20260910093329972/pixel_receipts.json)

## 나머지 검증과 한계

- 지정 3개 스모크 `main_menu_flow`, `main_menu_touch_start_prompt`,
  `main_menu_quit_confirmation` 및 신규 팔레트 스모크: 최종 래퍼 exit 0,
  각각 `: ok`, `PASS=4 FAIL=0 TOTAL=4`, `All Godot smoke tests passed.`
  [로그](D:/tmp/mi_e_20260910/smokes_final.log).
- 기존 flow 스모크는 사용자의 저장 슬롯이 있으면 이어하기로 진입하여 최초 실행에서
  다섯 단언이 실패했다. 테스트에만 PID별 빈 저장 경로를 주입해 신규 시작 경로를 검증했다.
  실제 저장 파일을 지우거나 옮기지 않았다. flow 실행의 `ObjectDB instances leaked at exit`
  경고는 최초 및 최종 실행 모두 남아 있다. 래퍼는 해당 경고를 실패로 분류하지 않는다.
  이 경고의 소유자/회귀 원인은 이 배치에서 확정하지 않았으며 무경고 통과로 주장하지 않는다.
- 수정/신규 `.gd` 4개 warning scan: exit 0, `scanning 4 scripts`,
  `Godot warning scan passed with no GDScript warnings.`
  [로그](D:/tmp/mi_e_20260910/warnings_final.log).
- headless load: `graceful headless shutdown complete`,
  `Godot headless load check passed.`, exit 0.
  [최종 로그](D:/tmp/mi_e_20260910/headless_load_final.log).
- 후보 범위 `git diff --check`: exit 0. 저장소 전체는 이 작업 밖의
  `godot/assets/fonts/NanumBrushScript-OFL.txt:2,24` 공백 때문에 exit 2다.
  [전체 출력](D:/tmp/mi_e_20260910/diff_check_full.log).

## 12.8 HEAD 고정 차등 스캔

저장 예산 PreviewCreate를 먼저 통과했다(예약 80GiB, 예상 16.66GB,
가용 290.29GB, 캐시 계획 없음). 기존 C: 트리는 다른 HEAD/owner이므로 재사용하지 않았다.
`GIT_LFS_SKIP_SMUDGE=1 git worktree add --detach`로
`C:/codex_gate_trees/mi_e_bf763d0_20260910`을 기준 HEAD에 만들었다. import/cache 공유는 하지 않았다.

1. HEAD의 `LanguageSettings.translate`를 임시로 이름 변경하여 의존 부재를 주입했다.
   실제 warning scan 래퍼 exit 1과
   `Parse Error: Static function "translate()" not found in base`를 확인한 뒤 정확히 복구했다.
2. 후보 6개 소스/검증 파일 전량을 오버레이하고 `.gd` 4개를 스캔했다: 오류 0, exit 0.
3. 같은 트리에서 후보를 제거하고 기존 파일이 순수 HEAD와 같은지 `git diff --exit-code`로
   확인했다. 순수 HEAD `.gd` 3개 스캔도 오류 0, exit 0이다. 신규 스모크는 HEAD에 없어
   대조군에 남기지 않았다. 이 좁은 의존 경로에서는 미수입 폰트/텍스처 오류도 없었다.
4. 후보에만 있는 오류는 0건이다. [기계 비교 결과](D:/tmp/mi_e_20260910/gate_differential.json).

게이트 트리는 순수 HEAD 대조 상태와 로그를 보존했고 lifecycle은 `review_pending`이다.
이 증거는 정적 의존 완결성 검사이며 새 착지 SHA의 기능/시각 검증을 의미하지 않는다.

## 12.9 변경 소유권·정확 경로

아래 tracked 4개는 착수 시 깨끗했고 현재 헝크는 모두 MI-E 소유다.
기존 더티 `main_menu_scene.gd`, `main_menu_start_transition_state.gd`,
`main_menu_start_transition_state_smoke.gd`는 착수 스냅샷과 SHA-256이 그대로다.

1. `godot/scenes/main_menu.tscn`
2. `godot/scripts/ui/main_menu_touch_start_prompt.gd`
3. `godot/tests/main_menu_touch_start_prompt_smoke.gd`
4. `godot/tests/main_menu_flow_smoke.gd`
5. 신규 `godot/tests/main_menu_mi_e_palette_smoke.gd`
6. 신규 `godot/tools/run_main_menu_mi_e_vulkan_qa.ps1`
7. 신규 `docs/mi_e_palette_report_20260910.md`

스테이징 의도 집합 0개, 실제 index 경로 0개다. 커밋은 만들지 않았다.
[후보 소스 해시/기존 WIP 보존](D:/tmp/mi_e_20260910/candidate_manifest.json)과
`D:/tmp/mi_e_20260910/candidate/`에 6개 소스/검증 파일을 별도 보존했다.
