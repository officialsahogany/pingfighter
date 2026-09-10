# MI-C + MI-D 한지 먹 판·앰비언트 후보 보고 (2026-09-10)

두 배치를 한 착지 단위로 구현했다. B안 합성은 정본 Python 베이커가 생산하며,
수동 PNG 덮어쓰기는 사용하지 않았다. 현재 미커밋·미스테이징 상태다.
HEAD 고정 차등 검사에서 최종 후보 고유 오류는 0건이다. 구현·검증 완료 후보이며
커밋 착지와 클린 HEAD 실창 검증을 완료했다는 뜻은 아니다.

## 생산 계약과 기존 단언

- 입력: `candidate/mi_b_v3/plate_paper_1920x1080.png`와
  `plate_distant_ink_1920x1080.png`, MI-A `ink_cloud_motif_alpha_2048.png`.
- 상운 알파 bbox `(343,777)-(1686,1398)`를 크롭하고 Lanczos로 1000×462,
  좌상단 `(460,399)`에 배치한다. 원본 2048×2048과 bbox가 다르면 베이커가 실패한다.
- 순서: paper → distant ink → authored cloud → 기존 금테 → 기존 타이틀.
- 매니페스트 schema는 **8**, `polish_round`는 `MI-C+MI-D`다. 판의 두 입력 및
  상운의 경로·SHA-256, 원본 사용자 JPG의 경로·고정 SHA-256을 기록한다.
  `ink_cloud.source_bbox`와 `ink_cloud.target_rect`가 후속 MT-B 좌표의 정본이다.
- `_apply_r6_fog_pass`는 시작 시점에도 생산 경로에서 호출되지 않는 legacy
  함수였다. 새 `_compose_ink_plate` 역시 이를 호출하지 않는다. 전체 base를
  승인된 세 입력의 독립 합성과 대조해 추가 정적 안개가 끼어들지 못하게 했다.
- 기존 타이틀·금테·은퇴 배너 PNG는 생산 결과가 기존 파일과 동일하다.
  별도 출력 디렉터리 재생산에서 **PNG 8장과 매니페스트가 모두 바이트 동일**했다.

§12.4 여섯 계약은 다음과 같이 유지·교체했다.

| 계약 | 현재 결과 |
| --- | --- |
| 타이틀 solid 25,000~43,000 | 범위 유지. 실제 36,001픽셀. |
| 타이틀 `(1000,140)` alpha ≥0.90, `(1300,100)` ≥0.50 | 기준 유지. 실제 1.0, 246/255. |
| base/baked `(1000,140)` delta ≥0.15 | 기준 유지. 실제 0.525490. |
| base/baked `(540,550)` delta ≤0.02 | 기준 유지. 실제 0.0. 문구 대신 상운 획의 비변경 계약으로 설명을 갱신. |
| 좌측 `Rect2i(470,382,180,430)` 평균 delta ≤0.02 | **사각형·허용치는 그대로 유지**하고, 비교 대상을 승인된 paper+ink+cloud 독립 합성으로 교체. 실제 Godot delta **0.000414**. 오른쪽 영역도 동일하게 교체. 전체 base에는 더 엄격한 평균 ≤0.005를 추가. |
| 은퇴 배너 alpha 0 | 그대로 유지. |

## 앰비언트 7레이어 판정

| 레이어 | MI-D 결정 |
| --- | --- |
| 대문 seam/orb | `MainMenuAmbientProjection.is_gate_light_enabled()`의 기본값 false. 분류기·그리기 두 진입점·호환 조회 API 모두 off를 따른다. 마스크 schema 3과 `gate_light_enabled` 필드로 이전 베이크를 구분한다. |
| 색 드리프트 | 인디고/시안을 담묵 회청 `(0.24,0.26,0.28)` ↔ `(0.30,0.31,0.32)`로 변경. alpha 0.040 → 0.012, 20초 주기 유지. |
| 하늘 24점 | 기존 수·위치·주기를 유지하는 먹 티끌. 먹색 `(0.16,0.17,0.18)`, 최대 alpha 0.22. |
| 까마귀 | 기존 시뮬레이션·그리기 유지. 밝은 판에서 검은 실루엣이 읽힌다. |
| 상승 티끌 | 기존 수·운동을 유지하고 흰/금빛을 같은 먹색으로 교체. 최대 alpha 0.58 → 0.24. |
| 비네트 | 순검정 대신 sepia `(0.55,0.47,0.35)`로 재베이크. runtime strength 0.22 → 0.055. 256×256, falloff 0.45, 기존 호흡 주기 유지. |
| 안개 3장 | 정본 베이커에서 어두운 중성 RGB로 재생산하고 하단으로 제한. 각 960×540, 43/51/61초·drift·overscan 유지. alpha ≥0.02 영역은 좌 42,544 / 우 44,181 / 하 70,303픽셀. |

금테와 버튼/진입 문구의 MI-E 디자인 결정은 이 배치에서 변경하지 않았다.
기존 입력·배경 레이아웃을 유지하며 실제 캡처에서 잘림과 겹침을 점검했다.

## 반증과 실행 증거

**기둥 반증:** 기본 off를 임시로 켠 뒤 실제 마스크 베이커를 실행했다.
새 판에서 true 픽셀의 bbox는 **37×780**, 최장 세로 연결은 **382px**였다.
정수 좌표의 `±18` 포함 비교라 실제 폭은 37픽셀이다. 형태 단언 두 개가
모두 RED였으며 스모크 wrapper는 exit 1이었다. 개수 증가는 판정 근거로 쓰지 않았다.
실제 [RED 마스크](../tmp/mi_cd_orb_red/orb_mask.png)와
[RED 로그](../tmp/mi_cd_orb_shape_red.log)를 보존했다.

기본값 복원·재베이크 후 bbox **0×0**, 최장 세로 연결 **0**, orb true 픽셀 **0**.
글자 마스크는 **49,623**픽셀로 그대로다.
[GREEN 마스크](../tmp/mi_cd_orb_green/orb_mask.png),
[복원 실행 로그](../tmp/mi_cd_orb_restored_green.log): wrapper exit 0,
`PASS=3 FAIL=0 TOTAL=3`.

**정적 함수 결손 반증:** C: 게이트 트리에서 후보 mask-data만 얹고 projection을
HEAD에 남겼다. `Static function "is_gate_light_enabled()" not found in base`
파스 오류와 wrapper exit 1을 확인했다.
[검출력 로그](../tmp/mi_cd_gate_dependency_red.log).

검증 기록:

- [텍스처 임포트](../tmp/mi_cd_texture_import.log): 에디터 부재 확인 뒤 wrapper
  실행. exit 0, `main_menu_ink_plate_import: ok sources=5 priority=BelowNormal`.
  다섯 `.ctex`와 source MD5를 대조해 새 PNG의 실물 임포트를 확인했다.
- [최종 스모크 11종](../tmp/mi_cd_acceptance_smokes.log): wrapper exit 0,
  `Smoke summary: PASS=11 FAIL=0 TOTAL=11`, `All Godot smoke tests passed.`
  artwork, mask, vignette, projection, visual, ambient-state, main-menu-flow,
  MT-A handoff, ink-haze-host, BGM handoff, boot-menu ownership을 포함한다.
- [최종 GDScript 12개 경고 스캔](../tmp/mi_cd_acceptance_warnings.log): exit 0,
  `checked 12/12`, `Godot warning scan passed with no GDScript warnings.`
- [최종 headless load](../tmp/mi_cd_acceptance_load.log): exit 0,
  `graceful headless shutdown complete`, `Godot headless load check passed.`
- [정확 33경로 diff 검사](../tmp/mi_cd_scoped_diff_check.log): exit 0.
  새 텍스트 파일의 trailing whitespace도 0건이다.
- 전체 `git diff --check`는 작업 외 `NanumBrushScript-OFL.txt` 2·24행의
  기존 trailing whitespace로 RED다. [기준선 로그](../tmp/mi_cd_full_diff_check.log).
- 일반 `ObjectDB instances leaked at exit` 경고가 flow/실창 QA 종료에 남는다.
  이를 GDScript 경고 0과 혼동하지 않는다. 별도 boot-menu ownership smoke는 통과했다.

## 실창 연속성과 시각 검수

[최종 영상](../tmp/mt_a_18280_20260910082649152/boot_to_menu.mp4)은 실제 Vulkan
QA 창을 1920×1080, 60fps, **76.85초 / 4,611프레임** 연속 녹화한 무음 영상이다.
ffprobe 확인 및 전체 디코드 오류 검사 exit 0.
[실창 wrapper 로그](../tmp/mi_cd_vulkan_record_final.log)는 exit 0,
`loading_ink_menu_vulkan_qa: ok`, serious errors 0이다.
UI-009 시각 적합성: 실제 정착·1주기 캡처에서 한지 섬유, 상운 획, 하단 원경이
읽히며 세로 발광 기둥이 없다. 타이틀·인장과 금테 사이 간격, 하단 진입 문구와
온라인 버튼의 영역 분리를 확인했고 글자 넘침·장식 겹침·화면 잘림은 관찰되지 않았다.

- [부트 마지막](../tmp/mt_a_18280_20260910082649152/boot_last.png)
- [메뉴 첫 프레임](../tmp/mt_a_18280_20260910082649152/menu_first.png)
- [먹 fade 중간](../tmp/mt_a_18280_20260910082649152/video_fade_mid.png)
- [메뉴 정착](../tmp/mt_a_18280_20260910082649152/menu_settled.png)
- [앰비언트 1주기 이후](../tmp/mt_a_18280_20260910082649152/menu_ambient_cycle.png)

[Telemetry](../tmp/mt_a_18280_20260910082649152/telemetry.json): 위상
**9.1167328889 → 9.1167328889**, 먹 텍스처 객체 재사용 true, failures 0.
먹 중심 영역의 첫 프레임 RGB 평균 차이는 **0**. 실제 framebuffer 1920×1080,
논리 viewport 2215×1246, 배율 약 (0.866817, 0.866774).
전환 프레임 160.871ms는 녹화·GPU readback을 포함하므로 순수 성능 결과가 아니다.

첫 녹화는 도중 캐릭터 선택으로 이동한 뒤 QA가 해제된 reveal을 조회하여
네이티브 크래시로 끝났다. 실패 영상 마지막 프레임으로 이동을 확인했다.
QA에서만 GUI/메뉴 입력을 차단하고 유효성 검사를 추가한 뒤 재실행했다.
제품 입력 로직은 변경하지 않았으며 첫 실패는 통과 증거에서 제외했다.

## 착지 집합과 별도 WIP

LFS 누락 보완 후 의존·동반 메타데이터를 포함한 목록은 **34경로**다. 이 중 런타임 `.import`
5개는 HEAD에 이미 있고 내용 변경이 없지만 PNG의 필수 동반 파일로 명시한다.
`docs/`의 승인 입력 PNG는 Godot 프로젝트 밖의 오프라인 입력이므로 `.import`
생성 대상이 아니다.
실제 변경은 **tracked 22 + untracked 7 = 29경로**이고 나머지 5경로가 기존
`.import`다. [LFS 보완 후 경로별 SHA-256·상태](../tmp/mi_cd_lfs_review_inventory.json)와
[최초 33경로 HEAD·index·오버레이 감사](../tmp/mi_cd_final_audit.json)를 보존했다.

```text
.gitattributes
docs/art_candidates/main_menu_ink_plate/candidate/mi_b_v3/plate_paper_1920x1080.png
docs/art_candidates/main_menu_ink_plate/candidate/mi_b_v3/plate_distant_ink_1920x1080.png
docs/art_candidates/main_menu_ink_plate/candidate/ink_cloud_motif_alpha_2048.png
docs/art_candidates/main_menu_ink_plate/references/hwangyeokjeon_ink_cloud_user_source_2048.jpg
docs/mi_cd_ink_plate_ambient_report_20260910.md
godot/scripts/ui/main_menu_ambient.gd
godot/scripts/ui/main_menu_ambient_projection.gd
godot/scripts/ui/main_menu_ambient_mask_data.gd
godot/tools/bake_main_menu_hwangyeokjeon_artwork.py
godot/tools/bake_main_menu_ambient_masks.gd
godot/tools/bake_main_menu_ambient_vignette.gd
godot/tools/run_main_menu_ink_plate_import.ps1
godot/tools/loading_ink_menu_vulkan_qa.gd
godot/tools/loading_ink_menu_vulkan_qa.gd.uid
godot/tests/main_menu_hwangyeokjeon_artwork_smoke.gd
godot/tests/main_menu_ambient_mask_data_smoke.gd
godot/tests/main_menu_ambient_projection_smoke.gd
godot/tests/main_menu_ambient_vignette_smoke.gd
godot/tests/main_menu_ambient_visual_smoke.gd
godot/tests/main_menu_flow_smoke.gd
godot/assets/ui/main_menu/lingpia_main_menu_bg_logo.png
godot/assets/ui/main_menu/lingpia_main_menu_bg_logo.png.import
godot/assets/ui/main_menu/lingpia_main_menu_bg_no_logo.png
godot/assets/ui/main_menu/lingpia_main_menu_bg_no_logo.png.import
godot/assets/ui/main_menu/main_menu_fog_left.png
godot/assets/ui/main_menu/main_menu_fog_left.png.import
godot/assets/ui/main_menu/main_menu_fog_right.png
godot/assets/ui/main_menu/main_menu_fog_right.png.import
godot/assets/ui/main_menu/main_menu_fog_lower.png
godot/assets/ui/main_menu/main_menu_fog_lower.png.import
godot/assets/ui/main_menu/main_menu_hwangyeokjeon_artwork_manifest.json
godot/assets/ui/main_menu/main_menu_ambient_masks.res
godot/assets/ui/main_menu/main_menu_ambient_vignette.res
```

위 GDScript의 기존 `.uid`들은 HEAD에 있다. 수정한 Vulkan QA의 누락 `.uid`는
이번 실제 임포트에서 생성되어 동반 목록에 포함했다. 같은 임포트로 생성된
`loading_ink_menu_handoff_smoke.gd.uid`는 별도 MT-A 후속 메타데이터이며 이 목록에
자동 편입하지 않았다.

tracked 텍스트 diff를 헝크별로 검토했다. ambient 3개 소유자, 베이커 3개,
스모크 6개, 매니페스트의 변경은 MI-C·MI-D 계약에 속한다. `main_menu_flow_smoke.gd`는
기존 대문 발광 기대값 3개만 off로 바꾼 2헝크이며, Vulkan QA의 3헝크는 자동 녹화
중 입력 격리와 reveal 유효성 검사다. 나머지는 베이커 산출물이다.

`main_menu_scene.gd`, `main_menu_start_transition_state.gd`와 그 스모크의 기존
캐릭터 선택 전환 WIP는 제외했다. `godot_port_architecture.md`와
`godot_module_ownership_ledger.md`도 사용자 지시대로 수정하지 않았다.

## HEAD 고정 차등 게이트

검증 트리는 `C:\codex_gate_trees\mi_cd_e593a5e_20260910`, 고정 HEAD는
`e593a5e4bad266b34077b6cec9736ee5b68bad77`다. `PreviewCreate`에서
80GiB 잔여 기준을 통과했고 `GIT_LFS_SKIP_SMUDGE=1`, detached HEAD,
import-cache 미복사로 생성·lifecycle 등록했다.

정적 함수 결손 RED로 검출력을 먼저 증명한 뒤, 같은 고정 트리에서 순수 HEAD
대조군과 후보 전량 32경로를 각각 스캔했다. 보고서 1경로는 문서 검증 면제 대상으로
런타임 오버레이에서 제외했다. main-menu-flow 계약 및 QA 입력 보호까지 포함한
**최종 GDScript 12개** 모두 `checked 12/12`, `gd_warning_scan: done`에 도달했다.

- [HEAD 대조군](../tmp/mi_cd_gate_control_final.log): wrapper exit 1, 오류 signature **13종**.
- [전체 후보](../tmp/mi_cd_gate_candidate_final.log): wrapper exit 1, 오류 signature **13종**.
- [전문·발생 경로 차등 결과](../tmp/mi_cd_gate_differential_final.json):
  **후보 고유 오류 0건**, 차등 비교 스크립트 exit 0. `.godot/imported`는 없다.

두 wrapper의 RED는 빈 import-cache/LFS 포인터에 따른 동일한 기준선 오류다.
오류 전문과 발생 소스 경로를 비교하고 줄 번호만 정규화했다. 이 차등 GREEN과
실물 임포트가 있는 본 작업 트리의 스모크·경고·로드·Vulkan GREEN을 구분한다.

작업 중 main HEAD가 `12f399c101cc3523451e236fbf91fb388b8d8570`으로 이동했지만,
고정 HEAD와의 변경은 작업 외 문서 1개뿐임을 확인했다. 착지 완료나 최신 HEAD의
클린 실창 실행을 주장하지 않는다.

## 착지 전 LFS 누락 보완

검토자가 지적한 대로 `main_menu_ink_plate`에는 LFS 규칙이 없었다. 수정 전 PNG와
원본 JPG 모두 `filter: unspecified`를 직접 확인했다. `.gitattributes`에 이 디렉터리의
`**/*.png`, `**/*.jpg` 두 규칙을 추가했다. 기존 규칙은 변경하지 않았다.

[LFS 필터 검증](../tmp/mi_cd_lfs_gate.json): PNG 50장과 JPG 1장, 총 **51장** 모두
`filter/diff/merge=lfs`, `text=unset`이다. 스테이징 없이 `git hash-object --path`
필터를 실제로 실행했고, 각 결과가 원본 SHA-256·바이트 크기를 담은 표준 LFS
포인터의 Git blob 해시와 일치했다. 검증 후 index 경로 수는 **0**이다.

[현재 아트 이력 목록](../tmp/mi_cd_art_history_inventory.json)은 디스크 **86개**,
45,098,229바이트다. 그중 Git 일반 추적 대상은 **74개**이며 나머지 **12개는
무시 규칙이 적용된 QA 로그**다. 전체 이력 포함 여부는 별도 결정 대상으로 남겼고,
현재 후보 목록에는 승인 판 두 장·상운 알파·정본 베이커가 해시를 읽는 원본 JPG를
유지했다. 아트 이력 전체를 스테이징하거나 커밋하지 않았다.

이번 보완은 Git 저장 방식과 보고서만 변경했다. 최초 검증 후보의 나머지 32경로는
SHA-256이 모두 동일하여 기존 런타임 게이트를 재사용했다. LFS 보완 확인 시 main HEAD는
`23dbaac5d8b00ea11a9b3a5aa9367d435ac95a64`다. 위 고정 HEAD 게이트 결과를 이 새 HEAD의
클린 트리 실행 결과로 해석하지 않는다.
