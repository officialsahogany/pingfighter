# 호란 화기 5종 환격전 리디자인 (imagegen, Codex 지시문, 2026-09-22)

기준선: 본 트리 최신 HEAD. 관제탑이 **조준 뼈대와 오버레이 등록부를 먼저 착지**했다
(`3c24f9ffc` 이후). 이 지시문은 **비트맵 + `.import` + 등록부 2곳의 줄 추가**만 만든다.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 격리 트리에서 브랜치
`codex/commando-hwangyeok-firearms-20260922` 를 만들어 커밋하고 SHA 를 보고하라. 착지는 관제탑.**
` M godot/assets/**` LFS 유령 M 은 커밋에 넣지 않는다(`read-tree -u`·`checkout`·
`sparse-checkout reapply` 금지).

## 왜

사용자 지시(2026-09-22): "단총통, 삼안속총, 연주총통, 투망총통, 신기화전 모두 환격전
컨셉으로 리디자인해야 함 — 무기 디자인들은 전부 다 아직 링피아 스타일의 현대식이라."
이름은 이미 조선 화기인데 그림은 글록·베레타·AK-47·SF 네트건·스텔스 폭격기다.
호란의 인게임 시트는 회화 조선풍으로 갈아끼웠으니(`3c24f9ffc`) 손에 들리는 무기만 남았다.

## 공통 아트 방향 (`docs/art/art_direction.md` 준수)

조선 요괴 판타지 + 부드러운 핸드페인티드 + 큰 색면 + 게임 가독성.

- **정체성 축**: 조선 총통(銃筒) 계열. 놋쇠·청동 포신 + **죽절(대나무 마디) 보강띠** +
  흑칠 목재 + 붉은 실끈과 술 + 화승(불 붙은 심지). 죽절띠는 조선 총통을 한눈에 읽히게
  하는 특징이니 모든 총통에 넣는다. 조준경·피카티니 레일·탄창·플라스틱·SF 발광선 금지.
- **팔레트**: 청동 `#b08a3e`(밝은 면) → `#6d5320`(그늘), 녹청 얼룩 `#6f8f72` 소량,
  흑칠 목재 `#3a2718` → `#5a4028`, 무쇠 `#3c4048` → `#6b7079`, 진사 실끈 `#b8312f`,
  금사 매듭 `#c9a24a`, 화승 불씨 `#ff8a3c`, 한지 `#e9dcc0`.
- **명암**: 광원은 왼쪽 위 하나. 큰 색면 2~3개 + 부드러운 경계. 외곽선(검은 스트로크)
  두르지 말 것 — 실루엣은 명도 차로 세운다.

### ★ 20px 가독성 계약 (조준 오버레이에만 해당, 가장 중요)

조준 오버레이는 인게임에서 **세로 19~50 화면 픽셀**로 그려진다(760 창에서 단총통 ≈ 19px).
그 크기에서 살아남는 것만 그린다.

- 덩어리 3개 이하: 포신 / 목재 / 포인트 색. 나사·각인·잔 장식·글자 금지.
- 호란의 몸은 **주황 호피 + 상아색**이다. 무기는 **짙은 무쇠·흑칠**을 주조로 해서 몸 위에서
  떠 보여야 한다. 밝은 놋쇠 하이라이트는 **한쪽 모서리 한 줄**만.
- 무기별 실루엣이 **축소해도 서로 구별**돼야 한다: 단총통=짧은 막대, 삼안속총=세 구멍 뭉치,
  연주총통=긴 막대+드럼 혹, 투망총통=위가 넓은 나팔, 신기화전=부챗살.
- 제출 전 자기 검사: 각 오버레이를 **세로 20px 로 축소**해 나란히 붙여 보고 5개가 서로
  구별되는지 확인, 그 축소 스트립을 `docs/art_candidates/commando_hwangyeok_firearms_20260922/`
  에 같이 커밋한다.

## 무기 5종 디자인 명세

방향은 전부 **총구가 위, 손잡이가 아래, 수직축 정렬**(런타임이 조준 각만큼 돌린다).
좌우 기울기 금지 — 옛 `weapons_b2_perspective` 스프라이트는 투망총통이 22° 기울어 있어
조준이 어긋났다. 새 아트는 포신 축이 캔버스 세로 중심선과 정확히 평행해야 한다.

### 1. 단총통 (`pistol`, 기본 화기) — 짧은 화승 단총

- 짧은 청동 포신이 전체 길이의 55%, **죽절띠 3줄**. 총구는 살짝 벌어진 입.
- 아래는 흑칠 나무 손잡이, 끝에 **진사 실끈 술** 한 가닥.
- 포신 오른쪽에 **화승 심지**가 한 가닥 늘어지고 끝이 주황으로 빛난다(점 하나 크기).
- 호란의 인게임 시트가 이미 이 총을 들고 있으니(`assets/sprites/characters/commando/painted/
  commando_weapon_aim_hand_cannon_v1.png`) 실루엣을 승계하되 회화 품질만 올린다.

### 2. 삼안속총 (`commando_pistol`) — 삼안총, 즉시 격발·연사 2배

- **청동 총열 3개가 삼각형(위 1 · 아래 2)으로 뭉친 클로버 단면**. 위에서 보이는
  **구멍 세 개**가 이 무기의 정체성 — 총구 면을 살짝 위로 눕혀 세 구멍이 다 보이게.
- 총열은 단총통보다 짧고 굵다. 무쇠 링으로 한 번 묶임, 죽절띠 2줄.
- 손잡이는 단총통과 같은 흑칠 목재, 술은 **남색** 끈(단총통과 구별).

### 3. 연주총통 (`ak47`) — 연발 총통, 지속시간 동안 연사

- 긴 청동 포신(전체 70%), **죽절띠 5줄**로 촘촘.
- 포신 아래 **회전 약실 드럼**(원통, 옆면에 약실 구멍 5~6개가 보임) — 연사의 시각 근거.
- 짧은 흑칠 개머리가 손잡이 아래로 내려오고, 포신에 **진사 끈이 나선으로** 감긴다.
- 총구 끝에 옅은 그을음.

### 4. 투망총통 (`net_gun`) — 그물 총통

- **위 1/3이 나팔처럼 활짝 벌어진 총구**. 실루엣 최상단이 가장 넓다.
- 나팔 입 안에 **접힌 삼끈 그물**이 물려 있고 **납추 4개**가 입 가장자리에 걸쳐 보인다.
- 몸통은 짧고 굵은 무쇠 통, 죽절띠 2줄, 아래 흑칠 손잡이.
- 포인트 색은 그물의 **연녹빛 삼끈**(스킬 색 `#64b464`).

### 5. 신기화전 (`fire_support`) — 신기전 화차 호출

호출용이라 "총"이 아니다. 손에 드는 것은 **소신기전 발사 틀**.

- 작은 **나무 격자 틀**에 **화살 7발이 부채처럼 살짝 벌어져** 꽂혀 있다.
- 화살 깃은 붉은 한지, 촉 아래 약통은 한지 노끈으로 감김. 틀 아래 짧은 손잡이 + 점화 심지.
- 실루엣 최상단은 **부챗살** — 멀리서도 "여러 발"이 읽힌다.
- 포인트 색은 주황 `#ff6432`(스킬 색): 깃 끝과 심지 불.

## 배치 1 — 조준 오버레이 5 + 구슬 아이콘 4 (먼저)

### 1-A. 조준 오버레이 (인게임에서 호란 손에 그려지는 실물)

디렉터리: `godot/assets/sprites/characters/commando/weapons_hwangyeok/`

**앵커는 관제탑이 고정했다. 아트가 앵커에 맞춰야 하고, 치수를 바꾸면 안 된다.**
캔버스는 셀 치수의 정확히 16배다(1 셀 px = 16 소스 px).

| 무기 | 파일 | 캔버스(px) | 그립 피벗(px) | 총구 중심(px) |
| --- | --- | --- | --- | --- |
| 단총통 | `commando_weapon_aim_dan_chongtong_v1.png` | **224 x 544** | (112, 480) | (112, 32) |
| 삼안속총 | `commando_weapon_aim_saman_sokchong_v1.png` | **288 x 512** | (144, 448) | (144, 32) |
| 연주총통 | `commando_weapon_aim_yeonju_chongtong_v1.png` | **320 x 832** | (160, 720) | (160, 32) |
| 투망총통 | `commando_weapon_aim_tumang_chongtong_v1.png` | **416 x 640** | (208, 560) | (208, 48) |
| 신기화전 | `commando_weapon_aim_singi_hwajeon_v1.png` | **480 x 704** | (240, 624) | (240, 48) |

- 투명 PNG, 포신 축 = 캔버스 세로 중심선(x = 캔버스폭/2), 총구가 **위**.
- **그립 피벗 = 호란의 두 주먹이 닫히는 자리**다. 그 지점이 손 한가운데 오도록 총을 배치한다
  (피벗 위로 포신, 아래로 개머리/손잡이 끝). 피벗 ±24px 안에는 손에 가려질 부분만 둔다.
- **총구 중심 = 발사 기하의 총구**다. 그 좌표에서 불꽃·탄환이 나간다. 총구 입이 그 점을 덮어야 한다.
- 사방 최소 16px 투명 여백. 알파 가장자리 흰 프린지 금지(어두운 배경 위에 얹힌다).

### 1-B. 무공 구슬 아이콘 4종

디렉터리: `godot/assets/sprites/skills/` · 크기 **1254 x 1254** · 투명 PNG

| 무기 | 파일 |
| --- | --- |
| 삼안속총 | `commando_pistol_skill_orb_hwangyeok_v1.png` |
| 연주총통 | `commando_ak47_skill_orb_hwangyeok_v1.png` |
| 투망총통 | `commando_net_gun_skill_orb_hwangyeok_v1.png` |
| 신기화전 | `commando_fire_support_skill_orb_hwangyeok_v1.png` |

- **스타일 정본은 `*_skill_orb_watercolor_unified_v1.png` 계열**
  (`soul_summon_art` / `dalji_vision_chain_top` / `cheongringwi_vision_dragon_torrent`):
  원형, **얇은 금 링 하나**, 안쪽은 짙은 남빛 먹 배경에 주제가 부드러운 빛으로 떠오른다.
  현행 화기 구슬의 두꺼운 금속 베젤·별 장식·레이더 격자·렌즈 플레어는 **버린다**.
- 구도: 무기를 **비스듬히 한 자루**(오버레이와 달리 여기선 3/4 각도 허용), 아래에 초식 색
  안개 한 줄. 스킬 색 = 삼안속총 `#c8b478` · 연주총통 `#6e8755` · 투망총통 `#64b464` ·
  신기화전 `#ff6432`.
- 단총통은 기본 화기라 구슬이 없다 — 만들지 말 것.

## 배치 2 — HUD 선택기 아이콘 5 + 발사 반동 시트 4 (배치 1 승인 뒤)

아이콘만 바꾸고 반동 시트를 두면 **발사 순간에 현대 총으로 되돌아간다**. 반드시 짝으로.

디렉터리: `godot/assets/sprites/hud/` · 기존 파일과 같은 규격

| 무기 | 아이콘 (1024 x 1024) | 반동 시트 (4x4 16f, 기존과 동일 셀) |
| --- | --- | --- |
| 단총통 | `commando_pistol_firearm_icon_hwangyeok_v1.png` | `commando_pistol_firearm_fire_recoil_sheet_hwangyeok_v1.png` |
| 삼안속총 | `commando_beretta_firearm_icon_hwangyeok_v1.png` | `commando_beretta_firearm_fire_recoil_sheet_hwangyeok_v1.png` |
| 연주총통 | `commando_ak47_firearm_icon_hwangyeok_v1.png` | `commando_ak47_firearm_fire_recoil_sheet_hwangyeok_v1.png` |
| 투망총통 | `commando_net_gun_firearm_icon_hwangyeok_v1.png` | `commando_net_gun_firearm_fire_recoil_sheet_hwangyeok_v1.png` |
| 신기화전 | `commando_fire_support_firearm_icon_hwangyeok_v1.png` | (없음 — 호출이라 반동 시트 미사용) |

파일명의 `beretta`·`ak47` 은 **호환 식별자**다(런타임 상수명과 짝). 이름을 바꾸지 말 것.
반동 시트는 기존 시트와 **프레임 의미가 같아야 한다**: 앞 4프레임 = 들어올림/준비,
5프레임 = 격발 섬광, 이후 = 반동·복귀. 회전 보정 상수
(`AK47_HUD_RECOIL_ROTATION_DEGREES_BY_FRAME` 등)는 기존 값을 그대로 쓸 수 있게 총이
같은 축으로 눕도록 그린다.

## 배선 (이것만 고친다 — `.gd` 3파일, 줄 추가만)

1. `godot/scripts/resources/battle_commando_sprite_paths.gd`
   - 새 오버레이 5개 경로 상수 추가.
   - **`COMMANDO_WEAPON_AIM_OVERLAY_PATHS` 사전에 5줄 추가**
     (`"commando_weapon_aim_dan_chongtong": ...` 등). 로더·프리웜은 이 사전을 그대로 돌므로
     `battle_resources.gd` 는 **건드리지 않는다**.
2. `godot/scripts/characters/commando_aim_anchor_table.gd` `WEAPON_OVERLAYS`
   - 5개 항목의 `texture_key` 를 새 키로 바꾸고 아래 치수로 교체(셀 단위, 위 표의 1/16):

   | 무기 | draw_size | pivot | muzzle |
   | --- | --- | --- | --- |
   | `pistol` | `Vector2(14.0, 34.0)` | `Vector2(7.0, 30.0)` | `Vector2(7.0, 2.0)` |
   | `commando_pistol` | `Vector2(18.0, 32.0)` | `Vector2(9.0, 28.0)` | `Vector2(9.0, 2.0)` |
   | `ak47` | `Vector2(20.0, 52.0)` | `Vector2(10.0, 45.0)` | `Vector2(10.0, 2.0)` |
   | `net_gun` | `Vector2(26.0, 40.0)` | `Vector2(13.0, 35.0)` | `Vector2(13.0, 3.0)` |
   | `fire_support` | `Vector2(30.0, 44.0)` | `Vector2(15.0, 39.0)` | `Vector2(15.0, 3.0)` |

   `bazooka`·`bowling_trap`·`suicide_drone` 은 이번 범위가 아니다 — 옛 b2v2 유지.
3. `godot/scripts/resources/battle_skill_icon_paths.gd` `COMMANDO_SKILL_ICON_PATHS`
   - `commando_pistol` / `ak47` / `net_gun` / `fire_support` 4줄의 경로를 새 구슬로 교체.
   - 배치 2 에서는 `godot/scripts/hud/commando_firearm_selector_assets.gd` 의 아이콘·반동
     경로 상수를 교체.

옛 파일(`weapons_b2_perspective/*`, 옛 구슬·HUD 아이콘)은 **지우지 말 것** — 다른 소비자와
기준선 씰이 참조한다.

## 게이트 (전부 통과해야 보고)

1. `.import` 는 에디터가 만들게 하거나 형제 PNG 의 `.import` 를 복사해 `source_file`/
   `dest_files`/`uid` 를 파일마다 **다르게** 고친다(과거 사고: BOM·해시 복사·중복 uid 3결함).
2. `godot/` 에서 `./tools/run_headless_load_check.ps1`.
3. `./tools/run_warning_scan.ps1 -Paths` 로 만진 `.gd` 3파일.
4. `./tools/run_smoke_tests.ps1 -Tests @("res://tests/commando_twin_stick_aim_smoke.gd",
   "res://tests/commando_resource_sprite_smoke.gd","res://tests/commando_base_grip_asset_smoke.gd",
   "res://tests/commando_firearm_selector_renderer_smoke.gd")`
   — 조준 씰이 **등록부 계약**을 검사한다: 등재한 키는 전부 로드돼야 하고,
   `WEAPON_OVERLAYS` 가 가리키는 `commando_weapon_aim_*` 키는 전부 등재돼야 한다.
   `commando_firearm_selector_renderer_smoke` 는 기준선 RED(리브랜드 카피)라 **같은 실패
   목록인지**만 확인하고, 새 실패가 늘면 수리한다.
5. 실창 확인: `./tools/run_horan_twin_stick_windowed_qa.ps1` (760x750 Vulkan, 21캡처).
   기본 화기(단총통) 경로가 GREEN 이어야 한다. 나머지 4종은 하네스가 무기를 바꾸지 않으니
   `.tmp/horan_twin_stick_*/` 캡처로 단총통만 눈으로 확인하고, 4종은 20px 축소 스트립으로 대체.
6. `git diff --check`.
7. 매니페스트 `godot/assets/sprites/characters/commando/weapons_hwangyeok/
   commando_hwangyeok_firearms_v1_manifest.json`: 파일별 sha256·캔버스·피벗/총구·프롬프트 요지.

## 금지

- 본 트리 편집·통합·푸시. 격리 브랜치에 **커밋**해 SHA 보고(패치 파일 대체 금지).
- 앵커·캔버스 치수 변경, 좌우 기울어진 오버레이, 외곽선 두르기, SF/현대 총기 요소.
- `battle_resources.gd` 편집(등록부 루프가 이미 있다), 옛 자산 삭제.
- Gemini/FLUX 로 최종 아트 생성(imagegen 사용). 그리드·알파·임포트 규칙은 기존 스킬 계약대로.
