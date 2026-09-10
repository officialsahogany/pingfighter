# MT-B 연기 → 상운 마스크 모프 검증

2026-09-10. 미커밋 후보. 기준 HEAD `bf763d0d8b909df31f1d923a365c575fefb4e108`.
작업 트리 `D:/main/bosspong`, 브랜치 `fix/plaza-lingpet-egg-full-roster-test`.
착지/커밋/스테이징은 수행하지 않았다.

## 구현과 소유권

- `loading_ink_haze_host.gd`의 기존 plain-clipped 가산 셰이더에 마스크 유니폼을 추가했다.
  메뉴는 MT-A와 같은 `boot_lightweight=true`의 L1 두 레이어만 사용한다.
  입자·수렴·새 상운 렌더 노드는 없다. 스크롤·위치·배율·위상 전달은 그대로다.
- `main_menu_reveal_effect.gd`가 기존 시각 시계로 두 알파를 조절한다.
  2.20초 중 62%까지 마스크 바깥과 검은 배경을 걷어내고, 64%부터 끝까지
  상운 내부의 연기를 걷어낸다. 클립 종단선만 상운 전체 높이를 포함하도록 늘린다.
- 마지막에는 연기 호스트를 해제하고 리빌을 숨긴다. 판에 구워진 상운을 다시
  그리지 않는다. `reveal_finished`와 입력·앰비언트 잠금 해제 계약을 유지한다.
- 베이커의 상운 배치 리터럴을 제거했다. 판, 마스크, 아트워크 씰이 모두 기존
  매니페스트의 `ink_cloud.target_rect`를 소비한다. 런타임은 여기서 베이크한
  `main_menu_ink_cloud_mask.tres`의 좌표를 캔버스 → 실제 프레임버퍼로 투영한다.
  JSON이나 `docs/`를 내보내기 런타임에서 읽지 않는다.
- 원본 `candidate/ink_cloud_motif_alpha_2048.png`의 알파만 마스크 채널로 읽는다.
  판과 동일한 crop/Lanczos 결과를 `main_menu_ink_cloud_mask.png`로 오프라인 준비한다.
  1000×462 RGBA8, 디코드 약 1.77 MiB, 파일 153,565바이트, Lossless import.
  메뉴 첫 프레임에서는 boot prewarm 캐시만 받으며 이미지 디코드·리사이즈가 없다.

재생성: `py -3.12 godot/tools/bake_main_menu_hwangyeokjeon_artwork.py --ink-cloud-mask-only`.
전체 판 베이크도 같은 마스크와 좌표 리소스를 함께 생산한다.

## 직접 실행한 검증

| 검사 | 결과 |
| --- | --- |
| loading_ink_menu_handoff_smoke | PASS, 생산 boot 종료 → 씬 교체 → 리빌 ready, 위상 8.033333 동일, 중간 마스크/입력 잠금/호스트 해제/직접 재진입 검사 |
| loading_ink_haze_host_smoke | PASS, 기존 boot/battle clipped 프로파일 회귀 |
| main_menu_hwangyeokjeon_artwork_smoke | PASS, 판 레시피와 타이틀·매니페스트 씰 |
| ambient mask_data / vignette / projection / visual | 4 PASS; headless visual은 픽셀 증거로 세지 않음 |
| menu_flow_bgm_handoff / boot_menu_exit_ownership | 2 PASS |
| main_menu_flow | 독립 APPDATA에서 PASS; 기존 사용자 저장 상태에서는 아래 baseline 충돌 |
| touched warning scan | 6 scripts, wrapper exit 0, `gd_warning_scan: done`, 경고 0 |
| headless load | wrapper exit 0, `Godot headless load check passed.` |
| 베이커 픽셀 대조 | 마스크 알파 = 착지 원본 crop/Lanczos 정확 일치; 변경 베이커의 no_logo 판 = 착지 PNG 정확 일치 |
| 실제 Vulkan | RTX 5070 / Forward Mobile, framebuffer 1920×1080, logical 2215×1246, wrapper exit 0 / serious errors 0 |
| RGB 반증 | 셰이더 `.a`를 임시 `.r`로 바꾸면 RGB 불변식 RED / exit 1 |
| 종료 반증 | 내부 알파 하한 0.2를 임시 주입하면 종료 픽셀 불변식 RED / exit 1 |
| 반증 복원 | 원래 코드 복원 후 Vulkan probe exit 0 / failures 0 |
| scoped diff check | PASS. 기존 판 PNG 두 장과 매니페스트에는 변경 없음 |

Vulkan 정지 프레임 probe는 실제 리빌 소유자와 실제 구운 판을 사용한다.
마스크 사각형 밖 변화 **0픽셀**, 안쪽 연기 변화 **101,111픽셀**.
원본과 같은 알파에 RGB만 반전한 텍스처를 넣어도 프레임버퍼 전체가 동일하다.
크로스페이드 종료 직전(호스트가 아직 존재) 및 종료 후(호스트 해제) 모두
기존 판과 **전체 픽셀 바이트 동일**이다. 판에 상운을 중복 그리는 노드는 없다.
시작·중간·완료 실캡처를 육안 확인했고, 위치 이탈이나 두 실루엣 겹침이 없다.

## 12.8 고정 HEAD 차등 스캔

`C:/codex_gate_trees/mt_b_bf763d0d8_20260910`, detached, 위 기준 HEAD 고정.
LFS skip-smudge, import 캐시 미복사. PreviewCreate 통과: 당시 여유 약 270.35 GiB,
보수적 예상 약 15.51 GiB, 80 GiB reserve 유지. 다른 트리는 변경하지 않았다.

1. 게이트 트리에서 `WritheEmberMaterial.prewarm_screen_clipped()`만 임시로 이름을 바꿨다.
   `Static function "prewarm_screen_clipped()" not found in base "WritheEmberMaterial"`
   두 건과 wrapper exit 1을 확인하고 원복했다.
2. 후보 전량 11개 경로를 오버레이하고 후보 `.gd` 6개를 스캔: exit 0, 오류 0.
3. 같은 트리에서 원래 HEAD 바이트 복원, 신규 후보 파일 제거 후 HEAD `.gd` 5개를
   스캔: exit 0, 오류 0. 신규 probe는 HEAD에 없으므로 대조군 개수에서 제외했다.
4. 후보에만 있는 오류 **0건**. 이번 대상에서는 빈 imported/LFS 포인터 노이즈도 없었다.
   후보를 다시 얹어 검토용으로 보존했다. `.png`와 대응 `.import`는 함께 포함한다.
   이후 생성된 probe `.uid`와 이 문서를 포함한 최종 인계 목록은 13개 경로다.

tracked 변경 7개 파일은 헝크별로 모두 이번 작업에 해당한다. 무관 dirty 문서,
`main_menu_scene.gd`, 다른 테스트·캐릭터명·프리셋 변경은 후보에 포함하지 않는다.
index는 최초와 마지막 모두 비어 있다. HEAD도 동일하다.

## 환경·증거 한계

- 기본 사용자 폴더에서는 기존 타워 저장으로 메뉴가 `이어하기`가 되어
  `main_menu_flow_smoke`의 새 게임 전제가 다섯 단언에서 실패했다. 사용자 저장을
  변경하지 않고 `tmp/mt_b_validation/userdata_flow`를 APPDATA로 준 재실행은 통과했다.
- 전체 `git diff --check`에는 무관한 `godot/assets/fonts/NanumBrushScript-OFL.txt`
  2행·24행의 기존 trailing whitespace가 남아 있다. 작업 범위 검사는 통과했다.
- 연속 녹화 실행의 씬 전환 관측값은 302.833 ms이며 캡처·녹화 부하를 포함한다.
  첫 렌더 이음매 픽셀 평균 차이는 0, 양쪽 시각 위상도 정확히 같다.
- 별도 MeasureOnly 관측값은 171.235 ms지만 실행 시 다른 interactive Godot
  PID 30724/38992가 감지됐다. **무경합 성능 증거나 MT-B의 지연 원인 판정이 아니다.**
  호스트·마스크 캐시 재사용과 기능/픽셀 검증만 확정한다.
- 연속 boot/menu QA와 MeasureOnly 양쪽에서 전체 씬 종료의 ObjectDB leak
  경고가 출력됐다(래퍼 serious 0). MT-B 단독 Vulkan probe에는 이 경고가 없다.
  전체 씬 누수 소유자나 원인은 이번 범위에서 확정하지 않았다.

## 증거 위치

- 전체 로그·파일 목록·베이커 대조: `tmp/mt_b_validation/`
- 연속 부팅 녹화: `tmp/mt_a_56908_20260910092837492/boot_to_menu.mp4`
- 생산 시작/중간/완료: 같은 폴더의 `menu_first.png`, `menu_morph_middle.png`, `menu_settled.png`
- 판 단독 픽셀 대조: 같은 폴더의 `morph_start.png`, `morph_middle.png`,
  `morph_crossfade_end.png`, `morph_complete.png`, `morph_plate_reference.png`, `morph_pixels.json`
- RGB RED / 종료 RED / 복원 GREEN: `tmp/mt_b_validation/pixel_rgb_red.log`,
  `pixel_endpoint_red.log`, `pixel_restored.log`와 각각의 `pixel_*` 폴더

인계 상태: 미커밋 구현 후보. 사용자 지시대로 스테이징·커밋 없음.
