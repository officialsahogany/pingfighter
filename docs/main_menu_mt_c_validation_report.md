# MT-C 타이틀 분리 렌더 검증 (2026-09-10)

요청 범위 구현 완료. 커밋·스테이징 없음. 현재 작업 트리의 후보 검증이며 착지 검증은 아니다.
착수/검증 기준 HEAD: `606a8058d60166bc67fee3db621090e0335e1732`.
마지막 확인 HEAD: `47dad0993b9a896cd127e3c6a5772b3ceebddaff`.
공유 작업 중 다른 작업의 N3/M4 인계 문서 2개만 추가 커밋되었다.
두 SHA 사이에서 MT-C의 런타임·테스트·QA 경로 차이는 0건이다.
브랜치: `fix/plaza-lingpet-egg-full-roster-test`.

## 변경과 보존

- `main_menu.tscn`의 Background와 AmbientLayer 사이에 `TitleLayer`를 추가했다.
  `main_menu_title_layer.gd`가 1.25초 알파 성장과 완료 신호를 소유한다.
- 메뉴 Background는 no_logo 판을 사용하고, reveal의 배경 경로는 같은 판을
  가리키는 TitleLayer 상수에서 파생한다. 런타임에서 logo 판을 다시 그리지 않는다.
- MT-B 상운 전환 완료 → 먹 호스트 해제 → 타이틀 등장 → 기존
  `reveal_finished` 전달 순서다. 입력과 앰비언트/글린트 해제는 이 신호를 공유한다.
  직접 메뉴 재진입은 즉시 완료 상태가 되며, 중간 종료는 시계·재질·텍스처 참조를 해제한다.
- 베이커 확인 결과 no_logo에는 금테도 없다. 셰이더가 no_logo → 기존 금테 →
  기존 타이틀 순서로 합성하고, 소스 텍셀별 8bit 반올림 후 필터링한다.
  타이틀 RGB와 전체 캔버스 좌표를 유지하며 알파만 아래에서 위로 성장시킨다.
- logo/no_logo 두 판, 금테·타이틀 PNG, 매니페스트, 베이커, 기존 글자 마스크는
  변경하지 않았다. 해당 경로 `git diff --quiet` exit 0.
  글자 마스크의 타이틀 알파 >= 0.10 계약과 두 판 크기 동일성 검사는 그대로다.
- `main_menu_scene.gd`의 기존 캐릭터 선택 준비 대기 WIP는 보존했다.
  이 파일에서 MT-C 수정은 배경 경로 한 줄이다. 소유권 문서 두 파일도 기존
  다른 작업 헝크를 유지하고 MT-C 소유권 설명만 추가했다.

## 직접 실행한 픽셀 증거

Godot 4.6.2, Vulkan Mobile, RTX 5070. 프레임버퍼는 실제 1920×1080이다.
완료 아트 비교는 동일 실창에서 UI/앰비언트를 숨기고 분리 레이어와 기존 구운
판을 번갈아 렌더했다. 픽셀 계수 전 RGB8 캡처를 RGBA8로 정규화한다.

| 검사 | 결과 |
| --- | --- |
| 타이틀 알파 bbox | `(684,57)-(1327,290)` 유지 |
| 매니페스트 title_target_box | `[688,58,1232,284]` 유지 |
| 완료 아트 vs 구운 판 | 차이 **0픽셀** |
| 부팅의 2020×1246 논리 해상도/EXPAND 투영 | 차이 **0픽셀** |
| 등장 중간 글린트 기여 | **0픽셀** |
| 글린트 억제 해제 반증 | **7,428픽셀**, engine/wrapper exit **1** |
| TitleLayer 1px 이동 반증 | **1,600,880픽셀**, engine/wrapper exit **1** |
| 반증 후 원래 상태 | 0 / 0 / 0픽셀, engine/wrapper exit **0** |

최종 GREEN: `godot/.godot/codex_logs/mt_c/34752_20260910100334206/`.
글린트 RED: `7700_20260910100214434/`, 이동 RED: `18628_20260910100250112/`
(같은 상위 폴더). 각 폴더의 `pixel_receipts.json`, `godot.log`,
`wrapper_output.log`에 수치와 실제 종료 결과가 보존되어 있다.
1px 반증은 전체 합성 TitleLayer의 이동이므로 타이틀 밖의 종이/금테 차이도 포함한다.

연속 녹화: [boot_to_menu.mp4](../tmp/mt_a_36068_20260910100446048/boot_to_menu.mp4)
(1920×1080, 60fps, 90.35초). 부팅부터 메뉴 앰비언트 64초 관찰까지 이어서 녹화했다.
영상의 전환 구간도 프레임 추출로 확인했다.

- [등장 시작](../tmp/mt_a_36068_20260910100446048/menu_title_start.png)
- [등장 중간](../tmp/mt_a_36068_20260910100446048/menu_title_middle.png)
- [등장 완료](../tmp/mt_a_36068_20260910100446048/menu_title_complete.png)
- [전환 영상 프레임 모음](../tmp/mt_a_36068_20260910100446048/boot_title_contact.png)

연속 QA의 engine/wrapper exit 0, `loading_ink_menu_vulkan_qa: ok`.
부팅/메뉴 위상은 `17.7697025555556`으로 동일하고 이음매 픽셀 평균 차이는 0이다.
MT-B 회귀 검사도 외부 차이 0픽셀, 내부 연기 기여 101,111픽셀,
알파/RGB 반증 및 크로스페이드 끝점 동일성 모두 통과했다.

## 실행 게이트와 한계

다음 11개 스모크의 실제 wrapper exit/terminal을 확인했다. 셰이더 초기 수정 후
영향받은 4개를 재실행해 `PASS=4 FAIL=0`, 나머지 7개는 앞 실행에서 통과했다.
중간 종료 단언을 추가한 boot_menu_exit 소유권 스모크도 별도로 재통과했다.

```text
main_menu_title_reveal_smoke
main_menu_ambient_mask_data_smoke
main_menu_hwangyeokjeon_artwork_smoke
main_menu_ambient_vignette_smoke
main_menu_ambient_projection_smoke
main_menu_ambient_visual_smoke
main_menu_flow_smoke
menu_flow_bgm_handoff_smoke
boot_menu_exit_ownership_smoke
loading_ink_menu_handoff_smoke
loading_ink_haze_host_smoke
```

- `run_headless_load_check.ps1`: exit 0, `Godot headless load check passed.`
- 변경 `.gd` 9개 focused warning scan: 경고 0, 최종 변경 파일 재검사도 exit 0.
- 요청 범위 `git diff --check`: exit 0. 전체 검사에는 이번 작업 밖의 더티 파일인
  `godot/assets/fonts/NanumBrushScript-OFL.txt:2,24`의 trailing whitespace가 남아 있다.
- 일부 빠른 headless title/flow 실행과 연속 영상 QA 종료에 ObjectDB 경고가 있었다.
  `expect-zero-object-leaks`가 있는 boot_menu_exit 검사는 통과했고, title 스모크의
  별도 `--verbose` 재실행에서는 누수 경고가 재현되지 않았다. 간헐 경고 원인은
  기준선/회귀로 확정하지 않았다. 진단 로그:
  `godot/.godot/codex_logs/mt_c_exit_54600_20260910100652714.log.output`.
- 녹화 중 전환 프레임은 473.772ms였다. 캡처 및 다른 검증이 동반된 수치이며
  격리된 성능 인과성 측정이나 성능 개선 증거로 사용하지 않는다.
- 전체 nightly 및 착지용 새 체크아웃 검사는 실행하지 않았다. 커밋 요청이 없으며
  이 보고서는 현재 더티 작업 트리에서 직접 실행한 후보 증거만 기록한다.

재현: `godot/tools/run_main_menu_title_vulkan_qa.ps1`.
반증: 같은 래퍼의 `-RedGlint`, `-RedOffset` (각각 exit 1이 정상적인 검출 결과).
연속 녹화: `godot/tools/run_loading_ink_menu_vulkan_qa.ps1`.
