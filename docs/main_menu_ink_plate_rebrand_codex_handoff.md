# 메인메뉴 먹 판(ink plate) 리브랜드 — Codex 인계 지시문

발행 2026-09-10. 관제탑 Claude. 수행 Codex.
사용자 결정: 메인메뉴 배경을 밤 대문 판에서 한지+먹 판으로 전환한다.

## 0. 결정 배경

현재 메인메뉴 판은 `main_menu_hwangyeokjeon_gate_plate_r7_v3`(밤·달·등롱·안개
한옥 대문)이다. 사용자가 손으로 그린 먹 상운(祥雲) 그림을 새 정체성으로
제안했고, 목업 대조에서 금색 타이틀 락업이 한지 크림색 위에서 잘 읽히는 것을
확인했다.

정본 소스는 사용자 원본이며 imagegen 으로 재생성하지 않는다. 마른 붓 갈라짐
(비백), 튄 먹방울, 종이 스밈 경계는 imagegen 이 재현하지 못하고 그것이 이
그림의 값이다. imagegen 은 **뒤에 깔 판과 원경만** 만든다.

## 1. 정본 소스

- 사용자 원본: `docs/art_candidates/main_menu_ink_plate/references/hwangyeokjeon_ink_cloud_user_source_2048.jpg`
- 크기 2048x2048 RGB JPEG, 242,198 바이트
- sha256 `F336DD800C3AE007BD731BE3E7A41FC8DCC2E228B44E6BCBD52045F59D87B603`
- 내용: 흰 캔버스 위 검은 먹 상운 한 획. 여백 약 65%.

## 2. 최종 레이어 레시피 (뒤에서 앞으로)

1. `plate_paper` — 한지 바탕. imagegen 생성.
2. `plate_distant_ink` — 원경 옅은 먹산 실루엣 + 하단 먹 안개 띠. imagegen 생성.
3. `ink_cloud_motif` — 사용자 원본 상운. 알파 추출본. **생성 금지, 추출만.**
4. `title_lockup` — 기존 `main_menu_hwangyeokjeon_title_lockup_a.png` 그대로.
5. 테두리 — 기존 금테를 먹선으로 교체할지는 사용자 결정 대기(6절).

## 3. 현재 소비 체인 (건드리면 같이 깨지는 것들)

전부 소스 공간 1920x1080 기준이다.

| 자산 / 상수 | 경로 | 역할 |
| --- | --- | --- |
| `lingpia_main_menu_bg_logo.png` | 1920x1080 RGB | 런타임 배경 정본. `main_menu_scene.gd:25`, `main_menu_reveal_effect.gd:24` |
| `lingpia_main_menu_bg_no_logo.png` | 1920x1080 RGB | 마스크 베이커 입력 |
| `main_menu_hwangyeokjeon_title_lockup_a.png` | 1920x1080 RGBA, 내용 bbox (684,57)-(1327,290) | 글자 마스크 입력 |
| `main_menu_hwangyeokjeon_gold_frame_layer.png` | 1920x1080 RGBA | 금테 |
| `main_menu_fog_left/right/lower.png` | 각 960x540 RGBA | 흐르는 안개. 주기 43/51/61초, base alpha 0.30/0.29/0.36, overscan 1.045/1.045/1.055 |
| `main_menu_ambient_masks.res` | 베이크 산출물 | 글자 글린트 마스크 + 대문 이음새 마스크 |
| `main_menu_ambient_vignette.res` | 256x256 베이크 | 검정 비네트, FALLOFF_START 0.45 |
| 베이커 | `godot/tools/bake_main_menu_ambient_masks.gd`, `bake_main_menu_ambient_vignette.gd` | 재베이크 진입점 |
| 투영 상수 | `godot/scripts/ui/main_menu_ambient_projection.gd` | `BACKGROUND_SOURCE_SIZE`, `LOGO_GLINT_SOURCE_RECT`, `LOGO_ORB_EFFECT_SOURCE_RECT`, `LOGO_ORB_SOURCE_CENTER` |
| 매니페스트 | `godot/assets/ui/main_menu/main_menu_hwangyeokjeon_artwork_manifest.json` | schema_version 7, `plate_source`, `plate_sha256`, `title_target_box` [688,58,1232,284] |

## 4. ★확정 함정 — 백색 판이 세로 발광 기둥을 만든다

`main_menu_ambient_projection.gd:165` `is_logo_orb_effect_color()` 의 첫 분기다.

```
var bright_neutral_core := center_distance_x <= 18.0 and luma >= 0.62 and chroma <= 0.24
```

이 술어는 판이 어두운 대문일 때 **대문 가운데 푸른 흰 영기 이음새**만 잡으라고
쓰였다. 한지 판은 luma 약 0.99, chroma 약 0.0 이라 이 조건이 **x 중심 ±18px,
y 300~1080 전 구간에서 무조건 참**이 된다.

결과: 마스크가 화면 정중앙에 세로 36px 짜리 통짜 기둥이 되고, 대문이 사라진
판 위에서 앰비언트가 그 기둥을 숨쉬듯 발광시킨다. 아트만 갈아끼우고 이걸 두면
한지 한가운데 정체불명의 빛 막대가 뜬다.

조치는 배치 MI-D 에 있다. 마스크 베이크 결과 개수만 보고 통과 판정하지 말 것.
개수는 오히려 **늘어난다**.

반대로 **글자 마스크는 안전하다.** `_build_letter_mask()` 는 판이 아니라 타이틀
레이어 알파(>= 0.10)로만 만들어지므로 판을 바꿔도 로고 글린트는 살아남는다.

## 5. 배치

### 배치 MI-A — 상운 문양 알파 추출 (imagegen 아님)

- 입력: 1절 사용자 원본.
- 작업: 종이 흰색을 알파로 빼고 먹만 남긴다. 캔버스 올 무늬와 JPEG 잡티 제거.
  비백(붓 갈라진 틈)과 튄 먹방울은 **반드시 보존**한다. 이게 이 그림의 값이다.
- 임계로 딱 잘라 이진화하지 말 것. 먹 가장자리의 반투명 스밈이 살아야 한다.
- 산출물: `docs/art_candidates/main_menu_ink_plate/candidate/ink_cloud_motif_alpha_2048.png` (2048x2048 RGBA)
- 수용 기준: 어두운 배경과 밝은 배경 두 장 위에서 흰 테두리 후광 0, 잘린 먹방울 0.
  `qa/` 에 두 프리뷰 첨부.

### 배치 MI-B — 한지 판 + 원경 먹 (Codex imagegen)

- 최종 규격 1920x1080. imagegen 출력 후 정확히 이 크기로 맞춘다.
- **레이어 분리 산출**을 요구한다. 합본 한 장만 주면 반려다.
  - `plate_paper_1920x1080.png` (RGB) — 한지 바탕만
  - `plate_distant_ink_1920x1080.png` (RGBA) — 원경 먹산·안개만
  - `plate_composite_preview_1920x1080.png` — 확인용 합본
- 색: 한지 크림 `#F2EDE1` ~ `#FAF6EC`. 먹은 `#1A1A1A` ~ `#4A4A4A` 농담만.
  채도 낮게. **금색 금지** — 화면에서 금은 타이틀 락업 하나만 쓴다.
- 구도 제약
  - 타이틀 상자 (688,58)-(1232,284) 는 저대비 여백으로 비운다.
  - 화면 중앙대(대략 y 480~810)는 **비운다.** 사용자 상운이 얹힐 자리다.
  - 원경 먹산은 하단 30~35% 에만. 실루엣은 옅게, 농도 20~35%.
- **금지**: imagegen 이 굵고 매끈한 가짜 붓 획을 중앙에 그리는 것. 사용자 원본과
  충돌한다. 프롬프트에 명시적으로 배제하고, 나오면 재생성한다.

프롬프트 초안(수정 가능, 화풍 레퍼런스로 1절 원본 첨부):

> Traditional Korean hanji paper background, cream ivory paper with subtle
> fiber texture. Distant faint sumi-e mountain silhouettes along the bottom
> third only, very light ink wash, 20-35% opacity. Soft ink mist band at the
> very bottom. Upper 60% is empty paper. Center of the frame is empty paper.
> No bold brush strokes. No calligraphy. No gold. No characters or figures.
> Muted, quiet, lots of negative space. 16:9.

### 배치 MI-C — 판 합성과 베이크 갱신

- MI-A + MI-B 를 3절 레시피대로 합성해 두 판을 다시 만든다.
  - `lingpia_main_menu_bg_no_logo.png` (타이틀 제외)
  - `lingpia_main_menu_bg_logo.png` (타이틀 포함)
  - 둘 다 정확히 1920x1080, 픽셀 정렬 동일.
- 상운 배치: 원본 2048 정사각에서 알파 bbox 를 재서 화면 중앙대에 앉힌다.
  목업에서 폭 1.5배 확대가 보기 좋았으나 확대 시 붓 가장자리 뭉갬을 실측하고,
  뭉개지면 벡터화나 업스케일을 먼저 처리한다.
- 매니페스트 갱신: `schema_version` 8, `plate_source`/`plate_sha256` 를 새 판으로,
  `environment_layers` 를 먹 판 어휘로 교체, `mood_reference` 를 1절 원본으로.
- 재베이크: `bake_main_menu_ambient_masks.gd`, `bake_main_menu_ambient_vignette.gd`.
- 락스텝: `main_menu_hwangyeokjeon_artwork_smoke.gd` 가 매니페스트 필드와 해시를
  잡고 있다. 같이 갱신하고 같이 돌린다.

### 배치 MI-D — 앰비언트 레이어 재작성 (밝은 판용)

`main_menu_ambient.gd` 의 6개 레이어는 전부 어두운 판 전제다. 하나씩 판정한다.

1. **대문 이음새 / orb** — 4절 함정. 대문이 없으므로 **비활성화 또는 재타겟**이
   원칙이다. `bright_neutral_core` 분기를 백색 판에서 참이 되지 않게 고치거나,
   레이어 자체를 끈다. 어느 쪽이든 **끈 상태가 기본값이어야** 한다.
   반증 레그: 새 판으로 마스크를 베이크했을 때 orb 마스크 참 픽셀이 기둥 형태로
   나오지 않음을 단언한다. 개수 증가만 보고 통과시키지 말 것.
2. **색 드리프트** — `COLOR_DRIFT_TINT_COOL/WARM` 이 자정 인디고와 시안이다.
   한지를 푸르게 물들인다. 담묵 회청 계열로 바꾸고 alpha 재조정.
3. **하늘 반짝임 24점** — 흰/금 점광이라 흰 종이에서 안 보인다. 제거하거나
   먹 티끌로 바꾼다.
4. **까마귀 실루엣** — 밝은 판에서 오히려 잘 읽힌다. 유지 권장.
5. **영기 티끌** — 흰 상승 입자. 밝은 판에서 무의미. 제거 또는 먹빛으로.
6. **비네트** — 베이커가 순검정 `Color(0,0,0,amount)` 를 굽는다. 흰 종이에
   검정 비네트는 때 탄 가장자리로 보인다. 옅은 세피아 갈색으로 바꾸고 강도
   `VIGNETTE_BASE_STRENGTH` 0.22 를 재조정한 뒤 재베이크.
7. **안개 3장** — 960x540 흰 발광 안개다. 흰 종이 위에서 사라진다. 먹 안개로
   재생성하거나 텍스처를 어둡게 다시 굽는다. 주기와 drift 상수는 유지한다.

### 배치 MI-E — 크롬과 글씨 (사용자 결정 후)

- 금테 프레임을 먹선 테두리로 바꿀지, 금테를 유지할지는 6절 결정 대기.
- 버튼과 터치 프롬프트는 현재 흰 글씨 전제다(`main_menu_scene.gd:468` 부근).
  밝은 판에서는 어두운 먹 글씨 변형이 필요하다.
- `.claude/rules/godot-ui-vfx-quality.md` UI-007(버튼 통일 사양)과 충돌하지 않게
  할 것. 메인메뉴만 다른 버튼 계열로 갈라지면 안 된다.

## 6. 사용자 결정 대기

1. 금테 프레임 유지 대 먹선 테두리 교체.
2. 상운 확대 배율. 목업 3번(폭 약 1.5배)이 후보다.
3. 로딩에서 메뉴로 넘어오는 리빌 연출을 먹 번짐으로 바꿀지 여부.
   `main_menu_reveal_effect.gd` 가 같은 텍스처를 쓴다.

## 7. 게이트

배치마다 아래를 전부 통과해야 한다.

- `godot/tools/run_headless_load_check.ps1`
- `godot/tools/run_warning_scan.ps1` (touched-file 집중 모드)
- `git diff --check`
- 스모크: `main_menu_ambient_mask_data_smoke.gd`, `main_menu_ambient_vignette_smoke.gd`,
  `main_menu_ambient_projection_smoke.gd`, `main_menu_ambient_visual_smoke.gd`,
  `main_menu_hwangyeokjeon_artwork_smoke.gd`, `main_menu_flow_smoke.gd`
- 실창 Vulkan 캡처. 로딩에서 메인메뉴 진입 직후 1장, 앰비언트 1주기 뒤 1장.
  `.claude/rules/godot-ui-vfx-quality.md` UI-009 시각 적합성 통과가 필요하다.
- ★캡처 축소 공허 GREEN 주의. 논리 해상도와 실제 프레임버퍼 배율을 기록할 것.

## 8. 완료 정의

아트 방향만으로는 완료가 아니다. 판 교체, 마스크·비네트 재베이크, 앰비언트
7개 레이어 판정, 매니페스트 락스텝, 실창 캡처까지가 한 단위다. 반쪽 착지는
GRT-031 사례가 된다.

---

# 9. 배치 MT — 로딩에서 메뉴로 이어지는 먹 연기 (2026-09-10 추가)

사용자 제안. 로딩화면의 피어오르는 연기가 끊기지 않고 메뉴로 이어지며,
걷히는 연기가 그대로 상운이 되는 연출.

## 9.1 현재 상태

**로딩 연기는 이미 먹이다.** `godot/scripts/core/loading_ink_haze_host.gd`
(702줄)가 3겹 먹 레이어를 그린다.

- `hwangyeok_ink_body_l1_v1.png` 1024x1024, `hwangyeok_ink_tendril_l2_v1.png`
  1024x1024, `hwangyeok_ink_wisp_l3_v1.png` 512x512
- `INK_COLOR` `(0.30, 0.32, 0.38)` 회청 먹
- 발원 `L1_SOURCE_TOP_RATIO` 0.45 ~ `L1_SOURCE_FULL_RATIO` 0.60, 소멸선
  `COMPOSITION_TERMINAL_RATIO` 0.66
- 부트 경로는 `boot_lightweight=true` 로 별도 프로파일을 쓴다
  (`BOOT_COPY_PROTECTION_BUFFER_PX` 12, 배틀 경로는 24)

**메뉴 리빌은 별개 연출이다.** `main_menu_reveal_effect.gd` 는 크림색
`HAZE_COLOR (0.96, 0.92, 0.84)` 헤이즈가 걷히며 화면이 줌·팬에서 또렷해지는
"기억의 파노라마" 2.5초짜리다. 차가운 먹이 따뜻한 크림으로 바뀌는 지점이
지금의 이음매다.

**씬은 하드 전환이다.** `boot_flow_scene.gd:277` `change_scene_to_file()`.
연기 호스트는 `_release_loading_ink_haze_host()` 로 파괴된다.

## 9.2 ★이어붙이기가 쉬운 이유

`resolve_stage(elapsed_sec, force_settled)` 는 **`elapsed` 하나의 순수
함수**다. 모든 스크롤·흔들림·호흡 위상이 거기서 파생된다.

즉 씬 경계 너머로 넘길 상태는 사실상 **float 하나**다. 파티클 배열도, 난수
상태도 넘길 필요가 없다.

그리고 `show_loading()` 에 **`fade_alpha` 매개변수가 이미 있다.** 짙어지고
걷히는 레버가 이미 존재한다. 새로 만들 필요가 없다.

## 배치 MT-A — 연기 연속 (판 교체와 독립, 지금 착수 가능)

대문 판을 유지해도 성립한다. MI 배치를 기다릴 필요가 없다.

작업

1. 로딩 막바지에 `fade_alpha` 를 올려 연기를 짙게 하고 화면을 덮는다.
   연기 자체가 씬 전환 커버가 된다.
2. 전환 시점의 `loading_elapsed` 와 시각 시계를 씬 간 전달한다.
   `change_scene_to_file()` 은 상태를 넘기지 않으므로 전달 매개체가 필요하다.
   `LoadingInkHazeHost` 의 static 변수나 작은 전용 핸드오프 모듈을 쓴다.
   `SceneTree.set_meta` 는 소유자가 불분명하니 쓰지 않는다.
3. 메뉴 씬에서 `LoadingInkHazeHost` 를 만들고 이어받은 elapsed 로
   `show_loading()` 을 계속 호출하며 `fade_alpha` 를 1 에서 0 으로 내린다.
4. `main_menu_reveal_effect.gd` 크림 헤이즈 리빌을 끈다(9.3 결정 대기).
5. 메뉴 프리웜에 `LoadingInkHazeHost.prewarm_assets(true)` 를 등록한다.

★이음매 점프를 만드는 원인 네 가지. 전부 명시적으로 맞춰야 한다.

- **시각 시계 스톨 흡수.** `_resolve_visual_elapsed()` 가
  `MAX_VISUAL_STEP_SECONDS` 1/30 로 스텝을 캡하고 `VISUAL_CATCHUP_RATE` 1.5 로
  따라잡는다. 씬 전환은 구조적으로 긴 프레임이라, 이어받은 뒤 `_reset_visual_clock()`
  이 돌면 연기가 잠깐 굼떠진다. 시각 시계를 **이어받은 값으로 시드**할 것.
- **프로파일 불일치.** 메뉴 쪽도 반드시 `boot_lightweight=true` 로 호출한다.
  false 로 부르면 보호선 버퍼가 12 에서 24 로 바뀌어 구도가 전환 순간 튄다.
- **view_size 불일치.** boot_flow 와 main_menu 의 `view_size` 해상이 다르면
  `_composition_scale` 과 소멸선이 달라져 점프한다. `prefer_live_viewport`
  인자를 양쪽에서 같게 둘 것.
- **호스트 이중 잔존.** GRT-062 형제 사례다. 옛 호스트 teardown 과 새 호스트
  생성 순서를 정하고, 전환 직후 프레임에 두 호스트가 동시에 그려지지 않음을
  단언한다.

이미 처리된 것

- GRT-039 는 이 클래스가 `_init()` 에서 `physics_interpolation_mode` 를 OFF 로
  두어 **이미 봉인되어 있다.** 같은 클래스를 재사용하면 상속된다. 다른 호스트를
  새로 만들 때만 다시 문제가 된다.

수용 기준

- 전환 전후 두 프레임의 `get_debug_state()` 에서 위상 값이 연속임을 단언한다.
  구조 단언만으로 끝내지 말고 실창 캡처로 이음매를 눈으로 확인한다.
- 전환 프레임 스톨을 측정한다. GRT-042 대로 메뉴 진입 프레임에 먹 텍스처
  콜드 로드가 얹히면 안 된다.
- 반증 레그: 핸드오프를 제거하면 위상이 0 으로 리셋되어 단언이 RED 가 되어야
  한다. 이게 없으면 공허 GREEN 이다.

## 배치 MT-B — 연기가 상운이 된다 (MI-A 와 MI-C 이후)

작업

걷히는 동안 상운 알파를 **마스크로** 써서, 마스크 안쪽 연기는 알파를
유지하고 바깥쪽만 걷히게 한다. 연기가 사라지고 나면 상운 모양만 남고, 거기서
실제 상운 텍스처로 크로스페이드한다.

- 마스크 소스는 MI-A 산출물 `ink_cloud_motif_alpha_2048.png`.
- 셰이더는 기존 `_get_plain_clipped_shader()` 계열에 마스크 유니폼을 더한다.
  새 머티리얼 계보를 만들지 않는다.
- 입자 수렴 방식은 쓰지 않는다. 비싸고 결과가 안 붙는다.

수용 기준

- 크로스페이드 구간에서 상운 실루엣이 두 번 겹쳐 보이지 않을 것.
- 마스크 좌표는 MI-C 가 판에 앉힌 상운의 최종 화면 위치와 **같은 값에서 파생**
  되어야 한다. 리터럴 재입력 금지. 어긋나면 연기가 엉뚱한 자리에 뭉친다.
- 실창 캡처를 모프 시작·중간·완료 세 장 첨부한다.

## 9.3 사용자 결정 대기

- `main_menu_reveal_effect.gd` 의 "기억의 파노라마" 리빌 폐기 승인.
  연기 연속과 양립하지 않는다. 관제탑 의견은 폐기 찬성.

## 9.4 게이트

7절 공통 게이트에 더해 아래를 요구한다.

- `main_menu_flow_smoke.gd`, `menu_flow_bgm_handoff_smoke.gd`
  (전환 타이밍이 BGM 핸드오프와 맞물린다)
- `boot_menu_exit_ownership_smoke.gd`
- 로딩 먹 안개 관련 기존 스모크 전량
- 실창 1판. 부팅에서 메인메뉴까지 끊지 않고 녹화해 이음매를 확인한다.

## 배치 MT-C — 타이틀이 먹으로 번져 나타난다 (MT-B 이후)

연출 5단계의 마지막이다. 상운이 자리잡은 뒤 타이틀 락업이 먹 번짐으로
떠오른다.

### ★전제 — 지금은 구조적으로 불가능하다

**타이틀은 런타임에서 그려지지 않는다.** `main_menu.tscn` 은 `Background`
TextureRect 한 장이고, 그 텍스처가 타이틀이 이미 구워진
`lingpia_main_menu_bg_logo.png` 다. `main_menu_hwangyeokjeon_title_lockup_a.png`
는 `godot/tools/bake_main_menu_ambient_masks.gd` 의 입력으로만 쓰이며 런타임
참조가 0건이다.

따라서 타이틀만 따로 등장시키려면 **판과 타이틀을 분리 렌더로 바꿔야 한다.**

전환 작업

1. `main_menu.tscn` 에 타이틀 레이어 노드를 추가한다. `Background` 위,
   `AmbientLayer` 아래.
2. `main_menu_scene.gd:25` `MAIN_MENU_BACKGROUND_PATH` 를
   `lingpia_main_menu_bg_no_logo.png` 로 바꾼다.
3. `main_menu_reveal_effect.gd:24` `TEXTURE_PATH` 도 같이 판정한다. 여기가
   logo 판으로 남으면 리빌에 타이틀이 이미 보였다가 다시 등장하는 이중 노출이
   된다. MT-A 에서 리빌을 껐다면 이 상수는 죽은 참조가 되므로 함께 정리한다.
4. **베이커 입력은 건드리지 않는다.** `bake_main_menu_ambient_masks.gd` 는
   logo 판과 no_logo 판 두 장을 모두 요구하고 크기 동일성을 검사한다. 두 판은
   계속 생산해야 한다.

### ★함정 — 등장 중 로고 글린트가 먼저 반짝인다

앰비언트의 로고 글린트는 `LOGO_GLINT_SOURCE_RECT` 소스 좌표에 그려지고,
글자 마스크는 타이틀 레이어 알파로 미리 구워져 있다. 타이틀이 아직 번져
올라오는 중인데 글린트는 **최종 위치에서 이미 반짝인다.**

등장이 끝날 때까지 글린트를 억제하고, 억제 해제 시점을 등장 완료와 같은
신호에서 파생시킬 것. 별도 타이머로 맞추면 어긋난다.

### 연출

- 먹이 종이에 스미듯 아래에서 위로, 혹은 획 순서대로 번져 나타난다.
- 디졸브 게이팅 패턴을 따른다. 실루엣이 덜 형성된 구간에서 발광이나 글린트를
  먼저 켜지 않는다.
- 금색 락업이므로 번짐 자체는 먹빛이 아니라 **알파 성장**으로 표현한다.
  금색을 먹색으로 물들였다가 되돌리면 색이 탁해진다.

### 수용 기준

- 분리 렌더 전환 후 픽셀 대조. 등장 완료 상태가 기존 구운 판과 동일해야 한다.
  타이틀 위치가 1px 이라도 밀리면 실패다. 매니페스트 `title_target_box`
  [688,58,1232,284] 와 타이틀 레이어 내용 bbox (684,57)-(1327,290) 를 기준으로
  검증한다.
- 등장 중간 프레임에서 글린트 발광 픽셀이 0 임을 단언한다.
- 반증 레그: 글린트 억제를 제거하면 중간 프레임 발광이 검출되어 RED 가 되어야
  한다.
- 실창 캡처 세 장. 등장 시작, 중간, 완료.

### 게이트

9.4 공통에 더해 `main_menu_ambient_mask_data_smoke.gd` 와
`main_menu_hwangyeokjeon_artwork_smoke.gd` 를 반드시 포함한다. 판 경로 상수를
바꾸므로 두 스모크가 직접 영향권이다.

---

# 10. 배치 MI-B v2 — 한지 판 수정 요구 (2026-09-10)

MI-A 는 통과. MI-B 는 조건부 통과이며 아래 4건을 고쳐 재제출한다.

수치는 전부 관제탑이 후보 파일에서 독립 재측정한 값이다. Codex 보고 수치
(원경 최대 알파 34.90%, 타이틀 상자 0, 중앙대 0, 금색 0픽셀, 종이 색역)는
전부 일치했다. 아래는 제약 위반이 아니라 **합성 결과 판정**이다.

## 10.1 ★버튼 자리 충돌 (최우선)

`main_menu.tscn` 의 `ButtonStack` 은 하단 앵커 `offset_top -124`,
`offset_bottom -50` 이다. 소스공간 1920x1080 기준 **y 956~1030** 이다.

그 띠의 원경 먹 알파가 **평균 0.171, 최대 0.349** 로 화면 전체 평균 0.024 의
약 7배다. 가장 짙은 자리에 정확히 버튼이 앉는다. `OnlineButton` 글씨색이
`(0.86, 0.97, 1)` 연한 시안이라 크림 바탕과 회색 산 위에서 읽히지 않는다.

요구: **y 940 아래는 먹 알파 평균 0.06 이하, 최대 0.12 이하.**
산을 지우라는 뜻이 아니라 수묵 어법대로 **아래를 안개로 덮어 밝게** 만들라는
뜻이다. 능선은 그 안개 위로 올라온다.

## 10.2 상운이 붕 뜬다

현재 원경 먹은 y 839~1079 (높이의 78%~100%) 에만 있다. 상운은 화면 중앙대에
앉으므로 둘 사이 y 810~839 구간이 완전히 비어 스티커처럼 읽힌다.

요구: 능선 위쪽으로 **옅은 안개 띠 한 겹**을 더해 상운 하단과 시각적으로 잇는다.
알파 0.03~0.08 의 아주 옅은 층이면 충분하다. 상운이 앉을 중앙대(y 480~810)의
알파 0 제약은 그대로 유지하되, 그 **바로 아래 경계**에서 부드럽게 올라오게 한다.

## 10.3 능선이 대칭 V 자다

중앙이 낮고 좌우 끝이 높은 대칭 구도라 인위적이다. 전통 산수는 비대칭이고
한쪽에 무게가 쏠린다.

**이 결함은 관제탑 지시문 탓이다.** 5절 MI-B 의 "화면 중앙대는 비운다" 를
능선 높이 제약으로 읽을 여지가 있었다. 정정한다 — 중앙대 제약은 **y 480~810
구간의 알파 0** 을 뜻하며, 능선 최고점은 y 839 아래라 애초에 겹치지 않는다.

요구: 능선을 **비대칭**으로 다시 잡는다. 한쪽(좌 또는 우)에 주봉 무게를 싣고
반대쪽은 낮게 흘린다. 좌우 대칭 금지, 중앙 함몰 금지.

## 10.4 한지 질감이 안 읽힌다

측정: 종이 RGB 범위가 R 242~250, G 237~246, B 225~236 으로 밝기 변화 폭이
약 ±4 레벨이다. 화면에서는 매끈한 크림색 면으로 보인다.

여백이 78% 인 판이라 질감이 유일한 볼거리인데 없다.

요구: 한지 섬유 결과 반점을 넣는다. 국소 밝기 변화 폭 **±8~14 레벨**을 목표로
하되 색역(`#F2EDE1` ~ `#FAF6EC`)은 유지한다. 균일 노이즈가 아니라 **방향성 있는
섬유 결**이어야 한다. 확대해서 격자로 반복되면 반려다.

## 10.5 유지할 것

- 원경 먹 최대 알파 34.90% 상한, 먹 색 `#323232`
- 타이틀 상자 (688,58)-(1232,284) 알파 0
- 중앙대 y 480~810 알파 0
- 금색 0픽셀, 굵은 가짜 붓 획 없음
- 레이어 3분할 산출 형식

## 10.6 상운 배율

관제탑 목업 3안 중 **폭 1000px** 안을 후보로 둔다. 상운 crop 원본은
1343x621 이므로 배율 약 0.745 다. 최종 결정은 사용자 승인 대기이며 MI-C 에서
확정한다. MI-B v2 는 상운을 판에 굽지 않는다.

# 11. 배치 MI-B v3 — 잉크 총량 복구 (2026-09-10)

v2 는 요구 4건을 전부 수치로 충족했다. 한지 질감과 비대칭 능선은 **그대로
유지**한다. 버튼 자리 확보도 유지한다. 고칠 것은 하나다.

## 11.1 회귀 — 산이 사라졌다

관제탑 재측정.

| 지표 | v1 | v2 |
| --- | --- | --- |
| 알파 총합 | 49,797 | **9,572** (19%) |
| 피복률(>0.02) | 14.95% | **6.74%** |
| 우반 최대 알파 | 0.349 | **0.149** |

v2 는 왼쪽 아래 봉우리 하나만 흐릿하게 남고 오른쪽이 거의 비었다. 합성하면
v1 보다 더 허전하다. 상운 아래가 통째로 공백이라 상운이 여전히 떠 보인다.

**원인은 10.1 지시다.** "y 940 아래 평균 0.06 이하"를 요구했는데 v1 의 산이
대부분 거기 있었다. "아래를 안개로 덮어 밝게"라고 썼지만 실제로는 산 자체를
5분의 1로 옅게 만드는 결과가 됐다. 그 결과 10.2 의 연결 안개도 이을 대상을
잃었다.

## 11.2 10.5 중앙대 제약 정정

기존 "중앙대 y 480~810 알파 0" 은 상운이 앉을 자리를 비우라는 뜻이었으나,
능선 높이 상한으로도 읽혀 산을 아래로 눌렀다. 아래로 대체한다.

- **상운 자리** = x 440~1480, y 380~880. 이 사각형 안은 알파 0 을 유지한다.
- **좌우 여백** = x 0~440, x 1480~1920. 여기는 **y 700 부터** 먹을 허용한다.
  능선이 이 구간에서 실제 높이를 갖는다.
- 상운 자리 아래(y 880~940)는 중앙에도 먹을 허용한다.

## 11.3 요구

- **알파 총합 25,000~40,000.** v2 의 2.5~4 배, v1 의 50~80%.
- **우반(x>=960) 최대 알파 0.20 이상.** 오른쪽에도 능선이 있어야 한다.
- 좌우 무게는 계속 비대칭으로. v2 의 좌 2.21:1 정도면 좋다. 대칭 금지.
- 능선 최고점은 좌우 여백 구간에서 y 700~780 에 닿는다.
- 연결 안개는 상운 자리 하단 경계(y 880)에서 부드럽게 시작한다.

## 11.4 그대로 유지

- 버튼 보호: **y 940 이하 평균 0.06 이하, 최대 0.12 이하**
- 전체 최대 알파 0.3490 상한, 먹 색 `#323232`
- 타이틀 상자 (688,58)-(1232,284) 알파 0
- 금색 0픽셀, 굵은 가짜 붓 획 없음
- **한지 종이 레이어는 v2 를 그대로 재사용한다.** 다시 만들지 마라.
  색역 확장은 승인한다. `±8~14 명암`과 `8레벨 색역 유지`가 애초에 양립
  불가였고 이는 관제탑 지시문의 모순이었다.
- 레이어 3분할 산출 형식, 상운은 판에 굽지 않는다

# 12. 배치 MI-C — 판 생산과 베이크 갱신 (2026-09-10, MI-B v3 승인 후)

MI-A 통과, MI-B v3 통과. 상운 배율은 **B안 확정**(사용자 결정, 2026-09-10).

## 12.1 확정 수치

- 판: `docs/art_candidates/main_menu_ink_plate/candidate/mi_b_v3/` 의
  `plate_paper_1920x1080.png` + `plate_distant_ink_1920x1080.png`
- 상운: `candidate/ink_cloud_motif_alpha_2048.png` 의 알파 bbox
  `(343,777)-(1686,1398)` 를 크롭(1343x621)해 **폭 1000px** 로 축소.
  배율 1000/1343 = 0.74460. 결과 1000x462.
- 배치: 가로 중앙 정렬, **좌상단 (460, 399)**, 세로 중심 y 630.
  차지 범위 y 399~861 로 11.2 보호 사각형(y 380~880) 안에 들어간다.
- 합성 순서: paper -> distant_ink -> ink_cloud -> (title 은 베이커가 얹는다)

## 12.2 ★판 생산은 기존 베이커를 통한다

`godot/tools/bake_main_menu_hwangyeokjeon_artwork.py` (430줄) 가 정본
생산자다. 손으로 합성해 PNG 를 덮어쓰지 마라. 이 베이커가
`lingpia_main_menu_bg_no_logo.png` 와 `lingpia_main_menu_bg_logo.png` 와
매니페스트를 함께 만든다.

베이커 안에 **어두운 대문 판 전제**가 들어 있다. 아래를 재판정하라.

- `_apply_r6_fog_pass(plate)` — 판에 안개를 덧씌운다. 한지에 그대로 걸면
  종이가 탁해진다.
- `_build_fog_alpha` / `_build_moving_fog_layer` — 흐르는 안개 3장을 만든다.
  흰 발광 안개라 밝은 판에서 사라진다. MI-D 와 함께 판정한다.
- `_build_gold_frame_layer` — 금테. 유지 여부는 6절 사용자 결정 대기.
- `schema_version` 이 361행에 7 로 하드코딩되어 있다. **8 로 올린다.**

## 12.3 매니페스트 갱신

- `schema_version` 8
- `plate_source` / `plate_sha256` 를 새 판 소스로
- `environment_layers` 를 먹 판 어휘로 교체 (기존은 등롱·사찰·산봉 항목)
- `mood_reference` 를 사용자 원본
  `docs/art_candidates/main_menu_ink_plate/references/hwangyeokjeon_ink_cloud_user_source_2048.jpg`
  (sha256 `F336DD800C3AE007BD731BE3E7A41FC8DCC2E228B44E6BCBD52045F59D87B603`)
- `title_target_box` [688,58,1232,284] 는 유지
- 상운 배치 좌표를 새 필드로 기록한다. MT-B 가 이 값에서 마스크 좌표를
  파생시켜야 하므로 리터럴 재입력이 금지된다

## 12.4 ★artwork_smoke 락스텝 — 대문 판에 묶인 단언들

`godot/tests/main_menu_hwangyeokjeon_artwork_smoke.gd` 가 아래를 검사한다.
새 판에서 전부 재판정이 필요하다. 임의로 완화하지 말고 새 판 기준으로
의미 있는 값으로 다시 세워라.

- 타이틀 solid 픽셀 25,000~43,000
- `title.get_pixel(1000,140).a >= 0.90`, `(1300,100).a >= 0.50`
- `base` 와 `baked` 의 (1000,140) 색 델타 >= 0.15
- `base` 와 `baked` 의 (540,550) 색 델타 <= 0.02
- **`_mean_sample_delta(base, blank_plate, Rect2i(470,382,180,430), 12) <= 0.02`**
  — 좌측 현판 영역이 승인된 blank 대문 판과 일치하는지 본다. 새 판에는
  현판이 없으므로 이 단언은 성립하지 않는다. 삭제가 아니라 **새 판의 대응
  불변식**으로 교체하라.
- 은퇴 배너 레이어 알파 0 유지

## 12.5 마스크·비네트 재베이크 + ★기둥 함정

`bake_main_menu_ambient_masks.gd`, `bake_main_menu_ambient_vignette.gd` 를
다시 돌린다.

**4절 함정이 여기서 발현한다.** 한지 판은 luma 약 0.99, chroma 약 0.0 이라
`is_logo_orb_effect_color()` 의 `bright_neutral_core` 분기가 화면 중앙 ±18px,
y 300~1080 전 구간에서 참이 된다. orb 마스크가 세로 36px 통짜 기둥이 되고
앰비언트가 그 기둥을 발광시킨다.

베이크 로그의 `letter=%d orb=%d` 개수만 보고 통과 판정하지 마라. **개수는
오히려 늘어난다.** 마스크 참 픽셀의 **형태**를 확인하라.

글자 마스크는 안전하다. 타이틀 레이어 알파(>=0.10)로만 만들어지므로 판 교체와
무관하다.

## 12.6 ★MI-C 와 MI-D 는 한 착지 단위다

판만 바꾸고 앰비언트를 고치지 않으면 라이브 메뉴 한가운데 발광 기둥이 뜬다.
MT-A 에서 얻은 교훈과 같다. 원자 범위는 **판 + 베이크 + 앰비언트 7레이어
재판정**까지다. MI-C 단독 커밋을 금지한다.

## 12.7 게이트

7절 공통에 더해

- `main_menu_hwangyeokjeon_artwork_smoke.gd` (락스텝 갱신 후)
- `main_menu_ambient_mask_data_smoke.gd`, `main_menu_ambient_vignette_smoke.gd`
- `main_menu_ambient_projection_smoke.gd`, `main_menu_ambient_visual_smoke.gd`
- `main_menu_flow_smoke.gd` (`LOGO_BAKED_BACKGROUND_PATH` 소비)
- 실창 Vulkan 캡처. 부팅에서 메인메뉴까지 끊지 않고 1판.
  MT-A 의 먹 연기 연속이 새 판 위에서도 성립하는지 함께 본다
## 12.8 착지 전 HEAD 고정 게이트 트리 차등 스캔

정적 preload 추적으로는 **정적 함수·상수 부재를 못 잡는다.** MT-A 착지에서
`WritheEmberMaterial` 의 정적 함수 둘과 상수 둘이 그렇게 빠질 뻔했다.
아래 절차를 착지 전 축으로 넣는다.

1. `GIT_LFS_SKIP_SMUDGE=1 git worktree add --detach <C: 경로> <HEAD>`
   (약 2.6GB, C: 에 만든다. D: 는 exFAT 라 정션이 안 된다)
2. **검출력을 먼저 증명한다.** 의존 하나를 일부러 빼고
   `./tools/run_warning_scan.ps1 -Paths <파일>` 을 돌려 RED 를 받는다.
   `Parse Error: Static function "..." not found in base` 형태여야 한다.
3. 후보 전량을 오버레이하고 착지 대상 `.gd` 전체를 다시 스캔한다.
4. **대조군**: 후보를 하나도 안 얹은 순수 HEAD 파일을 같은 트리에서 스캔한다.
   빈 `.godot/imported` 와 LFS 포인터가 만드는 폰트 `.fontdata` / `.ctex` /
   `main_menu.tscn` ext_resource 오류가 여기서도 똑같이 나온다 = 노이즈.
5. 판정 = **후보 실행에만 있는 오류가 0건인가.** 래퍼 exit code 로는 판정할
   수 없다. 노이즈만으로도 항상 RED 다.

## 12.9 착지 규율

- `godot/tests/` 아래에 이 작업과 무관한 더티가 약 800건 있다. 디렉터리
  단위 스테이징 절대 금지. **정확 경로만 열거**한다.
- 착지 대상 tracked 파일의 더티가 전부 내 것인지 **헝크 단위로 분류**한다.
  MT-A 에서 문서 2개와 캐릭터명 리브랜딩 헝크 2개, 무관 프리셋 헝크 5개가
  이 검사로 걸러졌다.
- 스테이징 직후 `git diff --cached --name-only` 를 의도 집합과 대조한다.
  셸 파이프 실패가 빈 스트림 비교로 통과하는 사고가 있었으니 대조는
  스크립트로 하고 양쪽 개수를 함께 출력한다.
- 자산이 LFS 대상이면 커밋이 2분을 넘는다. **백그라운드로 돌리고** 메시지는
  `-F <파일>` 로 준다. `-F -` 힙독은 stdin 이 안 닫혀 영원히 멈춘다.
- `.png` 를 넣으면 대응 `.import` 를 반드시 동반한다.

# 13. 착지 후 갱신 — MT-B / MT-C / MI-E (2026-09-10)

착지 완료: MT-A `41ae98680`, MI-C+MI-D `fb6bf6347`, 소유권 문서 `bf763d0d8`.

## 13.1 확정된 사실 (앞선 절의 추정을 대체한다)

- 상운 배치 정본은 매니페스트 `ink_cloud` 필드다.
  `source_bbox [343,777,1686,1398]`, `target_rect [460,399,1000,462]`,
  `resample lanczos`. **리터럴 재입력 금지. 이 필드에서 파생시켜라.**
- 대문 이음새는 `main_menu_ambient_projection.gd` 의 `GATE_LIGHT_ENABLED`
  (기본 false) 로 분류·렌더가 모두 꺼져 있다. orb 마스크는 전량 0 이다.
- 메뉴 리빌은 크림 헤이즈가 아니라 먹 연기 위상 수신자다.
  `reveal_finished` 신호와 입력 잠금 계약은 유지되고 있다.
- 금테는 판에 구워진다(`FRAME_INSET_PX = 18`). 사용자 결정으로 **유지**한다.

## 13.2 배치 MT-B 갱신 — 연기가 상운이 된다

9절 MT-B 를 따르되 아래를 확정한다.

- 마스크 소스는 착지된 `docs/art_candidates/main_menu_ink_plate/candidate/ink_cloud_motif_alpha_2048.png`.
- 마스크 화면 좌표는 매니페스트 `ink_cloud.target_rect` 에서 파생한다.
  베이커와 씰이 같은 값을 쓰므로 세 곳이 갈라지면 안 된다.
- 상운 알파는 RGB 가 평면 26 이고 알파만 계조를 갖는다. 마스크로 쓸 때
  RGB 를 보지 말고 알파 채널만 읽어라.
- 크로스페이드 종료 상태는 판에 이미 구워진 상운과 **픽셀 동일**해야 한다.
  판 위에 상운을 한 번 더 그리면 두 겹이 된다.

## 13.3 배치 MT-C 갱신 — 타이틀 먹 번짐

9절 MT-C 를 따르되 아래를 확정한다.

- 분리 렌더 전환 시 `main_menu_scene.gd:25` 와
  `main_menu_reveal_effect.gd:7` 이 모두 `lingpia_main_menu_bg_logo.png` 를
  가리킨다. 두 곳을 함께 판정하라.
- 베이커는 계속 두 판을 생산해야 한다.
  `bake_main_menu_ambient_masks.gd` 가 logo/no_logo 둘 다 요구하고 크기
  동일성을 검사한다.
- 글자 마스크는 타이틀 레이어 알파(>=0.10)로만 만들어지므로 분리 렌더로
  바꿔도 그대로 유효하다.
- 등장 중 글린트 억제는 등장 완료와 **같은 신호에서 파생**시킨다.

## 13.4 배치 MI-E — 버튼과 글씨 (금테 유지 확정)

금테는 유지한다. 고칠 것은 팔레트다.

### 현재 상태 (관제탑 실측)

`main_menu.tscn` 의 `StyleBoxFlat` 이 사이버펑크 시안·암흑 계열이다.

| 상태 | bg | border |
| --- | --- | --- |
| normal | `(0.04,0.06,0.10,0.62)` | `(0.36,0.78,0.98,0.75)` 시안 |
| hover | `(0.08,0.14,0.22,0.85)` | `(0.66,0.92,1.0,1.0)` |
| pressed | `(0.16,0.22,0.32,0.92)` | `(0.85,0.97,1.0,1.0)` |
| focus | 투명 | `(0.72,0.50,1.0,0.95)` 보라 |

`main_menu_touch_start_prompt.gd` 의 프롬프트는 크림
`(0.88,0.82,0.68)` 글씨에 근검정 외곽선 `(0.01,0.03,0.08,0.72)` 이다.
크림 한지 위에서 글자 속이 사라지고 외곽선만 읽힌다.

### 요구

- 버튼 팔레트를 먹·한지 계열로 바꾼다. 시안과 보라를 없앤다.
  금색은 타이틀과 금테가 이미 쓰므로 버튼 강조에 금을 또 쓰지 마라.
- 프롬프트는 먹빛 글씨로 뒤집는다. 크림 글씨 + 검정 외곽선 조합을 유지하면
  안 된다. `HAIRLINE_COLOR (176,141,87)` 은 한지에서 잘 읽히므로 남겨도 된다.
- **UI-008 준수**: hover 를 테두리 색 변경만으로 표시하지 마라. 지금 방식이
  정확히 그 금지 패턴이고, 밝은 판에서는 싸구려 사각형으로 더 드러난다.
  실루엣 안쪽의 밝기·먹 농도 변화나 언더글로로 표현하라.
- **UI-007 주의**: 이 `StyleBoxFlat` 들은 `main_menu.tscn` 안의 sub_resource
  라 이미 일회용이다. 통일 버튼 사양과 어긋나는 상태를 더 벌리지 말고,
  공용 사양으로 흡수할 수 있으면 그렇게 하되 범위를 넘으면 보고하라.

### 게이트

- `main_menu_flow_smoke.gd`, `main_menu_touch_start_prompt_smoke.gd`,
  `main_menu_quit_confirmation_smoke.gd`
- UI-001 hover/press 씰과 UI-008 반증(실루엣 바깥 사각 모서리 델타 0)
- 실창 캡처 3장: idle / hover / pressed
- 12.8 게이트 트리 차등 스캔, 12.9 착지 규율

# 14. 배치 MT-D — 메뉴에서 캐릭터 선택으로 먹 연기를 내린다 (2026-09-10)

사용자 결정: 한지 판을 유지하고, 밝기 경계는 반전이 아니라 연출로 푼다.

## 14.1 왜 필요한가

관제탑 실측 밝기 궤적이다.

| 화면 | 평균 밝기 |
| --- | --- |
| 로딩 | 2.7 |
| 메뉴 첫 프레임(연기가 덮은 상태) | 2.2 |
| 메뉴 정착(한지) | 226.4 |
| 캐릭터 선택 배경판 | 10 ~ 38 |

로딩에서 메뉴로 오는 경계는 MT-A 가 이미 풀었다. 먹 연기가 검정을 물고 씬을
넘어간 뒤 걷히면서 밝아진다. 밝기 점프가 아니라 연출이다.

풀리지 않은 경계는 **메뉴 -> 캐릭터 선택** 하나뿐이다. 여기는 완충 없이
226 에서 30 으로 떨어진다. MT-A 의 기계를 거울상으로 쓴다.

시작 문구 "문을 두드려 귀문을 연다" 와도 맞는다. 문을 열면 어둠으로 들어간다.

## 14.2 ★확정 결함 — 문 열림 연출이 고아로 남아 있다

`main_menu_scene.gd:598` 이 `start_transition_layer.draw` 에
`_draw_start_transition_layer()` 를 연결해 두고 있고, 그 함수가 지금도
`MainMenuGateTransitionProjection.build_frame()` 을 호출한다. 즉 시작을 누르면
한지 판 위에서

- 근검정 문짝 두 짝(`Color(0.004, 0.008, 0.018, ...)`)이 좌우로 열리고
- 가운데로 푸른 흰 영기 광선이 뻗고
- 마무리로 흰 섬광(`Color(0.90, 0.98, 1.0, ...)`)이 덮인다

대문 판 시절 연출이 그대로 살아 있다. 흰 섬광은 크림 한지에서 보이지도 않는다.
MI-D 는 앰비언트 일곱 레이어만 재판정했고 이 전환 드로잉은 범위 밖이었다.
GRT-041 계열의 "판을 바꿨는데 판 전제 효과가 남았다" 사례다.

MT-D 가 이 연출을 대체하므로 같은 배치에서 함께 정리한다.

## 14.3 요구

### 메뉴 측

1. `_draw_start_transition_layer()` 의 문짝·영기광선·흰섬광 드로잉을 제거하고
   **먹 연기 덮기**로 바꾼다. 연기가 짙어지며 화면이 어두워진다.
2. 씬 전환 직전 프레임에 `LoadingInkHazeHost` 의 단일 소비 static 핸드오프로
   경과시간·시각시계·view size 를 발행한다. MT-A 가 부트에서 하는 것과 같다.
3. `MainMenuGateTransitionProjection` 호출을 끊는다. 모듈과
   `main_menu_gate_transition_projection_smoke.gd` 의 처분(삭제 대 보존)은
   근거와 함께 보고하고 원장에 기록한다. 죽은 호출을 남기지 마라.

### 캐릭터 선택 측

4. 진입 시 같은 호스트를 이어받아 `fade_alpha` 를 내리는 수신부를 만든다.
   `main_menu_reveal_effect.gd` 가 정본 참조 구현이다.
5. 캐릭터 선택에는 지금 진입 리빌이 없다. 새 오너를 만들되 최소 범위로 두고
   기존 `character_select_confirm_intro_state` 계열과 섞지 마라.

## 14.4 ★이 경계 고유의 함정

MT-A 의 네 가지(시각 시계 스톨 흡수, `boot_lightweight` 프로파일, view_size,
호스트 이중 잔존)는 그대로 적용된다. 여기에 하나가 더 붙는다.

**출발이 밝고 도착이 어둡다.** 로딩 경계는 검정에서 검정으로 넘어갔지만 이
경계는 한지 226 에서 시작한다. 먹 연기는 회청색이라

- 메뉴 쪽에서는 크림을 **덮으며 어두워지는** 구간이 필요하다. 연기 알파만으로는
  226 을 3 까지 못 내린다. 덮기 말미에 별도의 어둠 램프가 필요한지 실측하라.
- 캐릭터 선택 쪽에서는 어두운 배경 위라 걷힘이 잘 안 읽힌다. 같은 알파 곡선을
  양쪽에 쓰면 한쪽이 죽는다. **덮기와 걷힘의 곡선을 따로 재고 따로 선언하라.**

판정은 밝기 궤적으로 한다. 메뉴 정착에서 캐릭터 선택 정착까지 프레임별 평균
밝기가 단조로 내려가야 하고, 어느 한 프레임의 낙차가 전체 낙차의 큰 몫을
차지하면 안 된다. 임계는 실측 후 선언하라.

## 14.5 범위 밖

- `main_menu_start_transition_state.gd` 와 그 스모크에 다른 세션의 미착지 WIP
  (`character_select_change_pending`)가 있다. 그 헝크를 착지시키지 말고
  네 변경만 분리해라. 필요하면 HEAD 기준으로 판정하라.
- 캐릭터 선택의 기존 어두운 아트와 VFX 는 건드리지 않는다. 이 배치는 경계만
  다룬다.

## 14.6 게이트

- `main_menu_flow_smoke.gd`, `boot_menu_exit_ownership_smoke.gd`,
  `loading_ink_menu_handoff_smoke.gd`, `main_menu_title_reveal_smoke.gd`
- 캐릭터 선택 진입 관련 기존 스모크 전량
- 핸드오프 제거 반증(위상 0 리셋 RED)과 덮기 제거 반증(밝기 낙차 RED)
- 실창 연속 녹화 1판. **로딩 -> 메뉴 -> 캐릭터 선택까지 끊지 않고** 녹화해
  두 경계를 한 영상에서 본다
- 12.8 게이트 트리 차등 스캔, 12.9 착지 규율
