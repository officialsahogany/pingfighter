# 호란 남은 화기 3종 · 무공 구슬 5 · HUD 틀 · 현장 이펙트 환격전 리디자인 (배치 3·4, Codex 지시문, 2026-09-23)

기준선: 본 트리 최신 HEAD. 배치 1(`371fbd4ec`·`19b2b2a32`)과 배치 2(`e563dd8b2`·`5f214c27e`)가 착지했고,
호란이 옛 캐릭터·옛 구슬로 되돌아가던 연결 4곳도 수리했다(`ee780d435`).
이 지시문은 **비트맵 + `.import` + 경로 상수·오버레이 표 줄 교체 + 승인된 테스트 기대값**만 만든다.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 격리 트리에서 배치마다 브랜치를 만들어 커밋하고
SHA 를 보고하라(배치 3 = `codex/commando-hwangyeok-batch3-20260923`, 배치 4 =
`codex/commando-hwangyeok-batch4-20260923`). 착지는 관제탑.** 배치 3 을 끝내고 보고한 뒤 배치 4 로 간다.
` M godot/assets/**` LFS 유령 M 은 커밋에 넣지 않는다(`read-tree -u`·`checkout`·`sparse-checkout reapply` 금지).

## 왜

사용자 질문(2026-09-23) "호란의 모든 시트가 환격전 스타일로 교체되었나?" → 전수 조사 결과 아직 현대식이
남아 있다: 벽력완구(바주카)·질려포통(볼링 트랩)·화조뢰(자폭 드론)의 조준 오버레이·HUD 아이콘·HUD 시트,
무공 구슬 5개(해동청·재장약·벽력완구·질려포통·화조뢰), 청록 금속 SF HUD 화기 틀, 질려포통 현장 이펙트(붉은
SF 집게 기계), 신기화전 호출 연출(스텔스 폭격기 + 현대식 폭탄). 사용자 지시 "너가 맞다고 생각되는 순서대로".

## 이번 범위 밖(관제탑이 한다 — 만들지 말 것)

- 호란 몸 동작 시트(뿔피리 호출·승리·패배)는 관제탑이 AutoSprite 회화 파이프라인으로 만든다.
- 벽력완구 발사·질려포통 설치·화조뢰 조종은 옛 몸 시트를 버리고 **조준 자세 + 이번 오버레이**로 바꾼다
  (런타임 전환은 관제탑). 그래서 이번 오버레이가 그 순간의 무기 그림이 된다.
- 벽력완구 탄(비격진천뢰)과 현장 화조뢰(불새 연)는 절차 드로잉이라 관제탑이 다시 그린다.

## 공통 아트 방향 (`docs/art/art_direction.md` + 배치 1 지시문의 팔레트·명암 그대로)

`docs/commando_hwangyeok_firearm_redesign_codex_directive_2026_09_22.md` 의 **공통 아트 방향·팔레트·
20px 가독성 계약**을 그대로 따른다(청동 `#b08a3e`→`#6d5320`, 흑칠 `#3a2718`→`#5a4028`, 무쇠 `#3c4048`→
`#6b7079`, 진사 `#b8312f`, 금사 `#c9a24a`, 화승 불씨 `#ff8a3c`, 한지 `#e9dcc0`, 광원 왼쪽 위, 외곽선 금지).
배치 1·2 의 총 5자루와 한 벌로 보여야 한다(같은 재질·같은 붓질). 플라스틱·프로펠러·렌즈·발광선·금속 SF 판 금지.

## 무기 3종 디자인 명세

방향은 배치 1 과 같다: **입(발사구)이 위, 손잡이가 아래, 축이 캔버스 세로 중심선과 정확히 평행.**

### 1. 벽력완구 (`bazooka`, 霹靂碗口) — 위로 쏘아 올리는 사발 입 완구

- 짧고 굵은 청동 **완구(臼砲)**: 입이 **사발처럼 둥글게 벌어진** 몸통, 무쇠 테 2줄 + 죽절띠 2줄.
- 사발 입 안에 **검은 무쇠 공(비격진천뢰)** 윗부분이 보이고, 공 꼭대기에서 **화승 심지**가 주황으로 탄다.
- 아래는 흑칠 나무 받침 손잡이. 런타임이 이 무기를 **수직 발사**(위로 쏘아 올림)하므로 위를 향한 모습이
  발사 자세 그대로다.
- 투망총통(나팔 입 + 그물)과 구별: 이쪽은 **입이 둥근 사발 + 안에 검은 공 + 몸통이 뚱뚱하고 짧다.**

### 2. 질려포통 (`bowling_trap`, 蒺藜砲筒) — 가시 단지 포통

- 배가 부른 **흑갈 옹기 단지**에 무쇠 테, 어깨에 **마름쇠(질려) 가시 고리**가 빙 둘러 솟는다.
- 단지 입은 위, 입 옆에서 **화승 심지** 한 가닥. 손에 드는 쪽(아래)에 **새끼줄 손잡이 매듭**.
- 현장에서는 땅에 놓여 공을 **입으로 받아 가시 턱으로 물었다가(포획) 연기와 함께 위로 쏘아 올린다(발사)**
  — 배치 4 의 설치물·포획·발사 시트가 같은 단지다.

### 3. 화조뢰 (`suicide_drone`, 火鳥雷) — 불새 연

- 대나무 살에 붉은·주황 **한지를 바른 새 모양 연(鳶)**. 날개를 활짝 편 정면 실루엣, 부리가 위.
- 몸통 가운데 **한지 노끈으로 감은 화약통**, 꼬리 깃 끝에 불꽃 한 점.
- 손에 드는 쪽(아래)은 **꼬리 막대**. 날개 끝·깃 끝에 진사·금사 포인트.
- 날개 폭이 넓어 다른 무기와 실루엣이 확실히 갈린다(가로로 가장 넓은 무기).

## 배치 3 — 조준 오버레이 3 · 무공 구슬 5 · HUD 아이콘 3 · HUD 시트 3 · HUD 화기 틀 1

### 3-A. 조준 오버레이

디렉터리: `godot/assets/sprites/characters/commando/weapons_hwangyeok/` · 캔버스 = 셀 치수 × 16 ·
**앵커는 관제탑이 고정했다. 치수를 바꾸지 말 것.**

| 무기 | 파일 | 캔버스(px) | 그립 피벗(px) | 발사구 중심(px) | 셀 단위(draw/pivot/muzzle) |
| --- | --- | --- | --- | --- | --- |
| 벽력완구 | `commando_weapon_aim_byeokryeok_wangu_v1.png` | **448 x 800** | (224, 672) | (224, 64) | (28,50) / (14,42) / (14,4) |
| 질려포통 | `commando_weapon_aim_jillyeo_potong_v1.png` | **416 x 512** | (208, 448) | (208, 64) | (26,32) / (13,28) / (13,4) |
| 화조뢰 | `commando_weapon_aim_hwajo_roe_v1.png` | **704 x 640** | (352, 576) | (352, 48) | (44,40) / (22,36) / (22,3) |

- 그립 피벗 = 호란의 두 주먹이 닫히는 자리(피벗 ±24px 안에는 손에 가려질 부분만). 발사구 중심 = 탄·불꽃이
  나가는 점. 사방 최소 16px 투명 여백, 흰 프린지 금지.
- 20px 가독성: 배치 1 의 5종 + 이번 3종 = **8종을 세로 20px 로 축소해 나란히** 붙인 스트립을 커밋하고
  8개가 서로 구별되는지 확인한다.

### 3-B. 무공 구슬 5종

디렉터리: `godot/assets/sprites/skills/` · **1254 x 1254** 투명 PNG · 스타일 정본 = 배치 1 구슬 4종
(`commando_*_skill_orb_hwangyeok_v1.png`, 얇은 금 링 하나 + 짙은 남빛 먹 배경 + 부드러운 빛).

| 초식 | 파일 | 주제 | 초식 색 |
| --- | --- | --- | --- |
| 해동청 | `commando_supply_drop_skill_orb_hwangyeok_v1.png` | 흰 매(해동청)가 발톱에 붉은 보자기 궤짝을 채 간다 | `#64c864` |
| 재장약 | `commando_emergency_supply_skill_orb_hwangyeok_v1.png` | 한지로 싼 화약 약통 다발 + 붉은 매듭 | `#ff6464` |
| 벽력완구 | `commando_bazooka_skill_orb_hwangyeok_v1.png` | 사발 입 완구 + 불꼬리 달고 솟는 비격진천뢰 | `#dc7846` |
| 질려포통 | `commando_bowling_trap_skill_orb_hwangyeok_v1.png` | 마름쇠 가시 단지 + 연기 한 줄 | `#c85050` |
| 화조뢰 | `commando_suicide_drone_skill_orb_hwangyeok_v1.png` | 날개 편 불새 연 + 꼬리 불꽃 | `#ff6432` |

두꺼운 금속 베젤·별 장식·레이더 격자·렌즈 플레어 금지(옛 구슬의 요소).

### 3-C. HUD 아이콘 3 + HUD 시트 3

디렉터리: `godot/assets/sprites/hud/` · 아이콘은 배치 2 와 같은 **3/4 비스듬한 구도**, 배경·글자·테두리 없음.

| 무기 | 아이콘 **512x512** | 시트 |
| --- | --- | --- |
| 벽력완구 | `commando_bazooka_firearm_icon_hwangyeok_v1.png` | `commando_bazooka_firearm_fire_recoil_sheet_hwangyeok_v1.png` **2048x2048** (4x4, 셀 512) |
| 질려포통 | `commando_bowling_trap_firearm_icon_hwangyeok_v1.png` | `commando_bowling_trap_firearm_install_sheet_hwangyeok_v1.png` **2048x2048** (4x4, 셀 512) |
| 화조뢰 | `commando_suicide_drone_firearm_icon_hwangyeok_v1.png` | `commando_suicide_drone_firearm_hover_sheet_hwangyeok_v1.png` **1024x1024** (4x4, 셀 256) |

크기 상한은 배치 2 와 같다(4096 금지, Real-ESRGAN 금지). 프레임 의미는
`scripts/hud/commando_firearm_selector_renderer.gd` 의 기존 상수를 그대로 따른다(렌더러 수정 금지):

- **벽력완구 반동**: 발사 창 전체에 걸쳐 `진행률 x 16` 으로 넘긴다. f0~f3 사발 입을 치켜듦(공 장전) →
  **f4 격발**(공이 불꽃과 함께 위로 튀어나감) → f5~f14 연기가 위로 풀리며 흩어짐 → **f15 = f0**(다시 장전된 모습,
  아이콘과 이어짐). 완구는 셀 안에서 같은 축·같은 자리(반동 회전 굽지 말 것). 렌더러가 아이콘을
  `BAZOOKA_HUD_PICTURE_SCALE 1.16`, 시트를 `BAZOOKA_FIRE_RECOIL_DRAW_SCALE 1.42` 로 그리므로 **시트 속 완구는
  아이콘의 1.16/1.42 배 크기**로 그려야 화면에서 같은 크기다(배치 2 연주총통·투망총통과 같은 역산).
- **질려포통 설치**: 16프레임 한 번 재생. f0 = 아이콘과 같은 단지 → 땅에 내려놓음 → 심지에 불이 붙음 → 어깨
  가시가 튀어나와 무장 완료(f15 에서 정지). `BOWLING_TRAP_HUD_INSTALL_DRAW_SCALE 1.12`,
  `BOWLING_TRAP_HUD_PICTURE_SCALE 1.20`, 움직임 피벗 `(0.5, 0.62)`.
- **화조뢰 대기 비행**: 70ms 간격 16프레임 **반복**. 날개를 천천히 두 번 퍼덕이며 제자리 비행, 꼬리 불꽃이 흔들림.
  **f15 → f0 이음새가 끊기지 않게.** `SUICIDE_DRONE_HUD_HOVER_DRAW_SCALE 1.12`, 세로 오프셋 비율 0.06.

### 3-D. HUD 화기 틀

`godot/assets/ui/commando_firearm_hud_frame_hwangyeok_v1.png` · **272 x 448** (기존 `commando_firearm_hud_frame_v1.png`
와 같은 캔버스). 렌더러가 틀 위에 제목 글자·화기 그림·탄 칸을 **고정 상대 위치**에 그리므로 **제목 띠·그림 창·탄 트레이의
위치와 크기를 v1 과 ±2px 안에서 맞춘다**(v1 위에 겹친 차분 보드를 커밋). 재질만 바꾼다: 청록 금속·시안 발광 → **옻칠한
짙은 청록 나무 + 얇은 금선 + 모서리 놋쇠 장식**, 그림 창 안은 짙은 먹색(아이콘이 떠 보이게). 전체가 60~110px 로
줄어드니 잔 장식 금지.

### 배치 3 배선 (이것만 고친다)

1. `godot/scripts/resources/battle_commando_sprite_paths.gd`: 오버레이 경로 상수 3줄 + `COMMANDO_WEAPON_AIM_OVERLAY_PATHS`
   에 키 3줄(`commando_weapon_aim_byeokryeok_wangu` · `..._jillyeo_potong` · `..._hwajo_roe`).
2. `godot/scripts/characters/commando_aim_anchor_table.gd` `WEAPON_OVERLAYS` 의 `bazooka` · `bowling_trap` · `suicide_drone`
   3항목을 위 표의 texture_key · draw_size · pivot · muzzle 로 교체(옛 b2v2 키는 지우지 말고 참조만 끊는다).
3. `godot/scripts/resources/battle_skill_icon_paths.gd` `COMMANDO_SKILL_ICON_PATHS` 의 5줄 경로 교체
   (퍽 카드는 이 표를 참조하므로 따로 고칠 곳 없음).
4. `godot/scripts/hud/commando_firearm_selector_assets.gd`: 벽력완구 아이콘·반동 시트, 질려포통 아이콘·설치 시트,
   화조뢰 아이콘·대기 시트, HUD 틀 경로 = 7줄 교체.
5. `tools/measure_player_sprite_body_insets.py` `EXPECTED_SKIPS` 에 새 오버레이 3장을 넣고
   `godot/scripts/resources/player_sprite_body_insets.gd` 를 재생성(배치 1 교훈: 빠뜨리면 `player_sprite_wall_slide_smoke` RED).
6. `godot/scripts/ui/character_select_data.gd` 호란 `skill_icon_paths` 의 해동청 구슬 1줄(선택 화면 미리보기).
   `commando_resource_sprite_smoke` 가 "구슬 소비처 = 전투 등록부"를 검사하므로 빠뜨리면 RED.
7. **승인된 테스트 기대값 갱신**(경로·크기·오버레이 치수만, 동작 검사는 그대로):
   `godot/tests/commando_twin_stick_aim_smoke.gd`(“bazooka 는 b2v2 유지” 레그를 새 키·치수로),
   `godot/tests/commando_firearm_selector_renderer_smoke.gd`(3종 경로·크기, HUD 틀 경로).

## 배치 4 — 질려포통 현장 3 · 신기화전 호출 2 (배치 3 보고 뒤)

디렉터리: `godot/assets/sprites/effects/` · 런타임 상수(그리기 크기·소스 사각)는 **바꾸지 않는다**, 아트가 맞춘다.

| 용도 | 파일 | 캔버스 | 계약 |
| --- | --- | --- | --- |
| 질려포통 설치물 | `commando_bowling_trap_installed_hwangyeok_v1.png` | 512x512 | 바닥선 y≈474, 가운데 x=256, 폭 약 400(v1 과 같은 자리·크기). 심지 불 켜진 무장 단지 |
| 질려포통 포획 | `commando_bowling_trap_capture_sheet_hwangyeok_v1.png` | 2048x2048 4x4 (셀 512) | v1 과 **같은 프레임에서 같은 사건**(공이 들어오는 칸·물리는 칸). 흰 공이 단지 입에 떨어지고 가시 턱이 오므라들어 문다 |
| 질려포통 발사 | `commando_bowling_trap_launch_sheet_hwangyeok_v1.png` | 2048x2048 4x4 (셀 512) | v1 과 같은 사건 타이밍. 단지가 들썩이며 흰 연기와 불꽃 속에 공을 위로 쏘아 올림 |
| 신기화전 편대 | `commando_fire_support_volley_hwangyeok_v1.png` | 1024x512 | **주제를 소스 사각 `(270,41)` 크기 `483x430` 안에 꽉 채우고 밖은 비움**(렌더러 `SUPPORT_AIRCRAFT_SOURCE_RECT`). 오른쪽으로 나는 **대신기전 3발 편대**(붉은 한지 깃, 약통, 불꼬리가 왼쪽으로). 90x80 으로 줄어든다 |
| 신기화전 발화통 | `commando_fire_support_fire_canister_hwangyeok_v1.png` | 512x256 | 이미지 **오른쪽이 앞(코)**, 렌더러가 전체 이미지를 비율 약 1.51:1 사각에 늘여 그리므로 **가로 2:1 캔버스에서 25% 넓게** 그려 압축돼도 둥근 통으로 보이게. 한지와 새끼줄로 감은 화약통 + 무쇠 뚜껑 + 왼쪽으로 끌리는 불꼬리 |

- 포획·발사 시트는 HUD(선택기)와 현장이 **같은 파일**을 쓴다.
- 폭발(`support_airstrike_explosion`)은 절차 FX 라 그대로 둔다.

### 배치 4 배선

1. `godot/scripts/stages/stage1/stage1_commando_firearm_assets.gd`: 설치물·포획·발사·편대·발화통 경로 5줄 교체.
2. `godot/scripts/hud/commando_firearm_selector_assets.gd` `BOWLING_TRAP_CAPTURE_SHEET_PATH` 1줄 교체.
3. 경로를 박아 둔 테스트가 있으면 경로 기대값만 갱신(동작 검사 그대로).

## 임포트 (배치 2 교훈 — 반드시)

- 2048 시트·1024 시트·512 아이콘은 배치 2 처럼 **VRAM 압축(BPTC 고품질, 밉맵 없음)**. 구슬·오버레이·HUD 틀은
  배치 1 처럼 무손실.
- 프로젝트 설정 `textures/vram_compression/import_etc2_astc=true` 다. **VRAM 압축 `.import` 는
  `imported_formats` 에 `"s3tc_bptc"` 와 `"etc2_astc"` 둘 다**, `dest_files` 에 `.bptc.ctex`·`.astc.ctex` 둘 다 있어야 한다.
  배치 2 는 BPTC 하나뿐이라 관제탑이 다시 임포트했다. 격리 트리의 `project.godot` 가 본 트리와 같은지 먼저 확인.

## 게이트 (전부 통과해야 보고)

1. 자산 검사: 캔버스·그리드·알파(셀 가장자리 0)·오버레이 피벗/발사구 좌표 1px 이내·호출권·편대 소스 사각 밖 알파 0.
2. `./tools/run_warning_scan.ps1 -Paths` 로 수정한 `.gd` 경고 0, `./tools/run_headless_load_check.ps1` GREEN.
3. `./tools/run_smoke_tests.ps1 -Tests @(...)`: `commando_twin_stick_aim_smoke`, `commando_resource_sprite_smoke`
   (구슬 소비처 = 전투 등록부 레그 포함), `commando_firearm_selector_renderer_smoke`,
   `commando_firearm_pillar_hud_context_smoke`, `commando_base_grip_asset_smoke`, `player_sprite_wall_slide_smoke`.
4. 실창: 배치 2 의 HUD 캡처 하네스로 벽력완구·질려포통·화조뢰 패널(아이콘 → 시트 전 프레임 → 복귀)과 새 HUD 틀을
   760x750 Vulkan 으로 캡처. 배치 4 는 현장 캡처(질려포통 설치·포획·발사, 신기화전 편대·발화통 낙하)를 같은 방식으로.
5. `git diff --check`.

## 증거 커밋 규칙

`docs/art_candidates/commando_hwangyeok_batch3_4_20260923/` 에 요약 보드·스트립·차분 보드·JSON·로그만. **원프레임 캡처
덤프는 합계 2MB 이하**(배치 2 의 호란 QA 원프레임 24장 20MB 는 관제탑이 착지에서 뺐다).

## 금지

- 렌더러·런타임 상수 수정(소스 사각·그리기 배율·프레임 수), 호란 몸 시트 생성, 절차 FX 수정.
- 옛 자산 삭제(참조만 끊는다), 호환 식별자(`bazooka`·`bowling_trap`·`suicide_drone`·`commando_*`) 이름 바꾸기.
- 본 트리 편집·통합·푸시.
