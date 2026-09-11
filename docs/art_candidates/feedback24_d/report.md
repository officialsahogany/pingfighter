# 피드백24 배치 D 후보 보고

후속 승인·배선 결과는 [WIRING_REPORT.md](WIRING_REPORT.md)를 참조한다.
아래는 `101aebba0` 후보 생성 시점의 이력이다.

상태: **아트 후보 5종 생성 완료 / 사용자 승인 대기 / 정본 준비 미완료**.
격리 브랜치 `codex/fb24-d-ui-chrome-20260911`, 작업 트리 `C:/codex_gate_trees/fb24_d_ui_chrome_20260911`.
기준선: 작업 시작 당시 최신 HEAD `ed6d56923ef14b10ce2b26196c000889fa803a12`.
핸드오프의 후보 승인 → 배선 순서와 사용자 요청에 따라 이번 산출물은 후보 PNG·프롬프트·검토 자료이다.
본 트리 편집, 통합, 푸시, 정본 교체 및 Godot 런타임 배선은 수행하지 않았다.

## 후보

동일 폴더의 [review.html](review.html)은 밝은/어두운 배경 전환과 원본 링크가 있는 검토 갤러리다. 실제 게임 캡처가 아니다.

|범위|후보 원본|크기|판단|
|---|---|---|---|
|D1 보스 트레이|[d1_boss_tray_v1_source.png](d1_boss_tray_v1_source.png)|1122×1402|먹색 몸통, 황동 캡·격자. 3/5장 가변 높이용 캡·몸통 분할 필요. 몸통 중간 장식은 늘리면 왜곡되므로 별도 구간 선택 필요.|
|D1 보유 무공 소켓|[d1_owned_socket_v1_source.png](d1_owned_socket_v1_source.png)|1254×1254|빈 원형 받침을 가진 정사각 크롬. 축소 시 모서리 장식 복잡도 검토 필요. 원형 보존을 위해 비균일 9패치 확대 대신 등비 사용 권장.|
|D2 확인 대화상자|[d2_confirm_panel_v1_source.png](d2_confirm_panel_v1_source.png)|2115×744|넓은 먹지 중심, 단청 모서리. 상하 중앙 꽃 장식은 독립 고정 영역으로 다뤄야 한다.|
|D3 강화 띠 패널|[d3_upgrade_panel_v1_source.png](d3_upgrade_panel_v1_source.png)|2149×732|실제 도형은 가로로 긴 현판. 좌상단 제목 명판·우측 정보 명판 포함. 소스 전체 여백을 패널로 계산하지 말 것. 명판은 별도 영역으로 고정하고 중앙만 늘린다.|
|D3 보상 소켓|[d3_reward_socket_v1_source.png](d3_reward_socket_v1_source.png)|1254×1254|빈 원형 받침과 레벨 라벨 발판. 상하 장식이 크게 나왔으므로 실제 6칸 간격과 아이콘 크기에서 검토 필요.|

생성 도구: 내장 `image_gen`, 자산별 독립 호출 5회. 정확한 전체 프롬프트 및 원본 생성 경로는 [prompts.json](prompts.json).
입력 이미지를 편집한 작업은 아니다. 기존 크롬/피드백 참조를 눈으로 검토한 뒤 동일 재료와 팔레트를 프롬프트로 지정했다.
원본 픽셀은 재가공하지 않았다. 알파 정리본·runtime sibling은 아직 없으며, 파일명의 `source`가 이를 구분한다.
각 PNG는 단일 크롬이며 애니메이션/슬롯 시트가 아니다. Grid `(1,1,1)`.

## 기존 자산 재사용

- `godot/assets/ui/unified_buttons/hwangyeok/v1/`의 primary/secondary × idle/hover/pressed 6장을 D2·D3에서 재사용한다. 새 버튼 생성 없음.
- NPC 대화 패널을 직접 확인했다. 가로로 긴 비율·넓은 모서리 구름 장식의 대사판이라, D2 확인 모달용 간결한 후보를 따로 생성했다.
- D3 카드 종이/기존 제목/아이콘을 새 이미지에 굽지 않았다. runtime 라벨·아이콘은 기존 소유자가 계속 그릴 계획이다.

## 자산 검사와 한계

`py docs/art_candidates/feedback24_d/inspect_assets.py`: **PASS=0 FAIL=5**, 프로세스 exit **1** (엄격 정본 준비 검사).
RGBA는 5/5이며 중앙 알파는 모두 **253/255**다. 시각적으로 거의 불투명하지만 검사에서 요구한 255는 아니다.
D1 소켓 좌하단 모서리 알파 **1**; 나머지 후보의 네 모서리는 0이다.
D1 트레이·D1 소켓·D3 패널은 미세 알파 잔여 때문에 alpha>0 bbox가 이미지 가장자리에 닿는다.
이는 런타임 회귀도 의도적인 RED 반증도 아니며, 생성 원본의 기술 준비 실패다. 검사를 완화해 통과로 표시하지 않았다.
[asset_measurements.json](asset_measurements.json)에 이미지 크기, 실제 alpha>0 bbox, 모서리/중앙 알파, 픽셀 수, SHA-256, 실바이트를 기록했다.
정본 전 알파 잔여 제거·패딩·분할 앵커 확정이 필요하다. **아트 방향 승인과 정본 준비 통과는 별도**다.
빈 소켓은 어두운 물리 받침으로 그려졌다. 장착 아이콘을 저알파로 복제해서 빈 자리를 표현하지 않았다.

## 승인 이후 배선 범위 (이번 diff에는 없음)

- D1: `boss_skill_card_hud_spec.gd` 옆 공용 드로어 하나와 스테이지 렌더러 9곳 호출. 카드 수/간격에서 트레이 rect 파생, 필러 프리웜 등록. `runtime_perk_hud_strip_renderer.gd` 셀과 활성 FX 간섭 확인.
- D2: `main_menu.tscn`의 DialogVBox 중앙 정렬·내용 기반 최소 크기 및 `main_menu_run_controls.gd` 하드 오프셋 정리. 통일 버튼을 StyleBoxTexture에 매핑; 다른 메뉴 스타일 불변.
- D3: 보상 화면의 상태 띠와 `_get_status_slot_rect`/`_get_status_counter_rect`가 실제 가로 패널·6칸 배치를 소유한다. 핸드오프가 지목한 `tower_reward_pick_upgrade_layout.gd`의 `REFERENCE_PANEL_RECT=(149,79,1123,916)`는 별도 강화 비교 모달이며 가로 띠 크롬에 그대로 쓰지 않는다.
- D3: 계속하기를 unified drawer로 연결, 퍽 크롬 프리웜 등록. `_fit_tower_reward_title_position`, 히트 rect, 승인 모달·화살표·체크 위치는 보존.

## 미실행 런타임 증거

승인 전 배선하지 않았으므로 다음은 **미실행**이며 통과를 주장하지 않는다.

- D1: 2020×1246 3/5장·무공 0/1/2칸 및 1456×1086 필러 캡처 5장; rect 포함·통화 비중첩·상수 높이 RED.
- D2: ko 새 여정/종료, ru, 게임패드 포커스 캡처 4장; 7로케일 ±6px·정렬 복귀 RED.
- D3: 2/6·0/6·hover 캡처 3장; 6칸 포함·unified_nine_patch 경로·오타 fallback RED.
- Godot smoke/headless load/`.gd` warning scan/Vulkan: 이번 변경은 `docs/art_candidates`만이며 Godot 소스·리소스·임포트 변경이 없어 실행하지 않았다.
- 정본 PNG `.import`/`.ctex` 생성 없음. 신규 후보는 Godot 외부에만 저장했다. 헤드리스 import 없음.

## 격리 및 보존

완전 체크아웃 19,483개 파일 생성 완료, lifecycle wrapper exit 0. 캐시 예산 12 GiB와 80 GiB reserve 검사 허용.
체크아웃에서 기존 366개 파일의 LFS 비포인터 경고가 나왔다. 후보 생성 전에 tracked diff가 비어 있음을 확인했고 기존 파일을 수정하지 않았다.
형제 트리 캐시 씨딩은 `seed_cache.py`와 `cache_seed_receipt.json` 참조. **PASS, exit 0, 2,657개 / 12,270,544,047바이트**, sidecar mismatch 0. 소스/임포트 설정 해시가 일치하는 개별 아티팩트만 독립 복사했으며, donor나 본 트리는 쓰지 않았다. 이는 캐시 씨딩 증거이며 Godot 실행 증거가 아니다.
후보 PNG에는 이 폴더 전용 `.gitattributes`로 LFS를 적용했다. 최종 Git 증거는 별도 `git_verification.txt`에 기록한다.
