# 환격전화 잔여 비트맵 4배치: 6·7층 초식 카드 · 7·8층 전장 그림 · 전투 진입 배경 · 아이템 아이콘 (Codex 지시문, 2026-09-25)

기준선: 이 지시문을 실은 커밋 이후 본 트리 최신 HEAD. 배치는 서로 독립이라 병행해도 된다.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 배치마다 격리 트리에서 브랜치
`codex/hwangyeok-bitmap-<배치>-20260925` 를 만들어 커밋하고 SHA 를 보고하라. 착지는 관제탑.**
` M godot/assets/**` LFS 유령 M 은 커밋에 넣지 않는다(`read-tree -u`·`checkout`·`sparse-checkout reapply` 금지).
이 지시문은 **비트맵 + `.import` + 경로 상수 줄 + 그 경로를 박아 둔 테스트의 기대값**만 만든다.

## 왜

사용자 결정: 2026-09-24 "나머지 1,2,3은다 필요성을 느낌"(환격전화 잔여 감사), 2026-09-25 "너가 추천해준것들 마음에듬"
(6~8층 보스 개념 C안: 돌무지 장군 · 묵선 · 우두옥졸), 2026-09-25 "할건 너가 하고, 지시문은 작성하고".

관제탑(Claude)이 절차 그림·문구·배선은 이미 착지했다. 보스 몸 시트 `f3752f77a`, 보스·초식 이름 `5a5e7a39e`,
6층 돌 그림 `9e10ebbb7`, 착지 인트로 문구·색 `52d101c51`, 7층 먹 분신 `a628bf4a5`, 세린 쌍영분신 `81216409d`,
6층 크리스탈 실드 `946679a4f`, 7층 구름장막·바람 기운 `1a54a6387`. 남은 옛 VR·서양·네온 흔적은 **그림 파일 안에** 있다.
이 지시문은 그 그림만 다시 만든다.

## 범위 밖 (만들지 말 것)

- 렌더러·런타임·셰이더·게임플레이 상수, 절차 FX. 이미 끝났거나 관제탑 몫이다.
- 수호령 외형(쾅쇠·보얀소·곡두·불미르·업구렁이): 다른 레인의 Live2D 작업(`docs/art_candidates/guardian_live2d_max_20260925/`)
  이 진행 중이고 정체성 변경은 사용자 결정이다.
- 6층 바탕 그림: 다른 레인의 용궁 바닥 WIP 가 있다. 8층 `대지강타` 카드: 초식 구현 전이다.
- 7층 묵선 전투 전 영상, 레거시 결과 화면 시트, 바나나·비누(이름부터 사용자 결정).
- 옛 자산 삭제. 새 파일을 만들고 참조만 옮긴다. 호환 식별자(`tetriser`·`akamu`·`minotaur`·`stage6_tetro_drop` 등) 이름 바꾸기 금지.

## 공통 아트 방향

`docs/art/art_direction.md` 를 먼저 읽는다: 부드러운 손그림 조선 민속, 큰 색 덩어리, 절제된 디테일, 게임 가독성.
**금지: 네온·홀로그램·RGB 분리·회로선·테트리스 블록·로봇·서양 신전(이오니아 기둥·월계관·메안더 무늬)·닌자 소녀·글자·숫자.**
광원 왼쪽 위, 외곽선 대신 명암. 보스 정체성은 `docs/sprites/stage6_8_hwangyeok_bosses.md` 의 정체성 고정과
몸 시트(`godot/assets/sprites/bosses/stage6_dolmuji/`, `stage7_mukseon/`, `stage8_udu_okjol/` 의 `*_idle_autosprite_v1.png`
0번 칸)를 그대로 따른다.

- 돌무지 장군: 이끼 낀 돌을 쌓은 몸, 넓적한 돌 갓 머리에 호박빛 눈 틈, 새끼줄 허리띠에 오색 천·붉은 고추, 돌덩이 팔.
- 묵선: 겹친 검은 도포, 진홍 허리띠, 아래 얼굴 가린 검은 복면, 긴 진홍 댕기를 단 높은 검은 머리, 무쇠 부채(철선).
- 우두옥졸: 검은 소머리, 휜 뿔, 놋 코뚜레, 붉은 술 단 작은 검은 원통 모자, 붉은 소매 위 검은 조끼, 붉은 오랏줄 허리띠, 긴 창.

## 임포트 (모든 배치 공통)

- 카드·배경: **VRAM 압축(BPTC 고품질, 밉맵 없음)**. 프로젝트 `textures/vram_compression/import_etc2_astc=true` 이므로
  `.import` 의 `imported_formats` 에 `"s3tc_bptc"`·`"etc2_astc"` 둘 다, `dest_files` 에 `.bptc.ctex`·`.astc.ctex` 둘 다.
  아이콘은 **기존 아이콘 `.import` 와 같은 설정**을 복사한다. 격리 트리의 `project.godot` 가 본 트리와 같은지 먼저 확인.
- UID 새로 발급. 헤드리스 `--import` 는 격리 트리에서만.

---

## 배치 A: 6·7층 보스 초식 카드 8장

지금 카드: 6층은 네온 테트리스 그림(분홍 돼지 로봇 포함), 7층은 옛 아카무 리고(붉은 머리 닌자 소녀).
규격(`stage7_akamu_skillcard_art_smoke` 계약): **가로 1024px 이상, 세로 256px 이상, 가로세로비 3.0~4.2**. 권장 **2048x640**.
**불투명 RGB**(옛 카드와 같음), 테두리·글자 없는 전면 그림. 카드 렌더러가 가운데 기준으로 잘라 쓰니 **주제는 가운데 가로 60%
안**에. 화풍은 착지된 카드(`stage5_hongryun_fireball_skillcard_imagegen_v1.png`, `stage1_dalji_whip_skillcard_imagegen_v1.png`)와
나란히 놓아 어울려야 한다(그 둘의 액자·글자는 따라 하지 않는다).

디렉터리 `godot/assets/sprites/hud/`:

| 새 파일 | 초식 (id) | 그림 |
|---|---|---|
| `stage6_dolmuji_rockfall_skillcard_hwangyeok_v1.png` | 낙석 (`stage6_tetro_drop`) | 돌무지 장군이 두 팔을 들고, 이끼 낀 돌덩이들이 공중에서 맞물려 떨어진다. 흙먼지, 해 질 녘 |
| `stage6_dolmuji_stone_shield_skillcard_hwangyeok_v1.png` | 돌방패 (`stage6_guard`) | 장군 양옆에 다듬은 판석이 가로로 늘어서 방패가 된다. 판석 틈에 옅은 금빛 |
| `stage6_dolmuji_stone_wall_skillcard_hwangyeok_v1.png` | 돌담 (`stage6_wall`) | 좁은 길 양쪽으로 막돌 돌담이 솟는다. 장군은 뒤쪽 |
| `stage6_dolmuji_great_general_skillcard_hwangyeok_v1.png` | 천하대장군 (`stage6_super`) | 장군이 장승처럼 우뚝 커진다. 먹구름 하늘, 금 간 틈으로 금빛이 새는 빛돌 조각들이 둘레를 돈다. **글자·한자 금지(새김 자국만)** |
| `stage7_mukseon_shadow_clone_skillcard_hwangyeok_v1.png` | 그림자분신 (`stage7_clone`) | 묵선이 2~4 개의 먹 그림자로 갈라진다. 그림자마다 진홍 테 빛, 먹물 번지는 연기 |
| `stage7_mukseon_throwing_star_skillcard_hwangyeok_v1.png` | 표창 (`stage7_shuriken`) | 무쇠 부채를 펼치며 네 갈래 무쇠 표창 3~4개를 던진다. 궤적은 먹 번짐 |
| `stage7_mukseon_cloud_veil_skillcard_hwangyeok_v1.png` | 구름장막 (`stage7_cloud`) | 부채에서 먹빛 연기구름이 어두운 도장에 퍼지고 진홍 불티가 튄다 |
| `stage7_mukseon_wind_guard_skillcard_hwangyeok_v1.png` | 극정호신 (`stage7_superspeed`) | 주황·진홍 바람 기운을 두른 묵선이 잔상을 남기며 돌진한다(게임의 극정호신 주황과 한 벌) |

배선(이 줄만): `godot/scripts/stages/stage6/stage6_tetriser_boss_skill_hud_assets.gd` 경로 상수 4줄,
`godot/scripts/stages/stage7/stage7_akamu_boss_skill_hud_assets.gd` 경로 상수 4줄. 경로를 박아 둔 테스트의 기대값만 갱신
(`stage7_akamu_skillcard_art_smoke` 의 경로 표 등, 동작 검사는 그대로).

게이트: 크기·비율·불투명 검사(JSON), 카드 8장을 **실제 카드 크기(약 120x36px)** 로 줄인 스트립에서 주제가 읽히는지,
`stage7_akamu_skillcard_art_smoke`·`stage7_akamu_skillcard_art_visual_smoke`·`stage6_visual_shell_prewarm_smoke`·
`boss_skill_card_cooldown_contract_smoke`, 6·7층 실전 부트 760x750 Vulkan 캡처(왼쪽 위 카드 레일이 보이게).

---

## 배치 B: 7·8층 전장 그림 3장

### B1. 7층 바닥 네온 선 지우기 (편집)

`godot/assets/sprites/hud/stage7_akamu_center_field_imagegen_v1.png`(1520x1500)의 **청록·자홍 네온 테 선**(마루 이음새와 벽
아래 가장자리를 따라 빛나는 짧은 선들)만 지운 새 파일 `stage7_mukseon_center_field_hwangyeok_v1.png`.
**새로 그리지 말고 편집**한다: 가운데 문양·위쪽 창호·마루결·명암은 그대로, 네온 자리는 어두운 나무 이음새(필요하면 아주
옅은 따뜻한 등불빛)로 메운다. 원본과 픽셀 차이는 네온 자리 둘레로만 나야 한다(차이 마스크 보드 제출).
배선: `godot/scripts/stages/stage7/stage7_akamu_pillar_background.gd` 의 `FIELD_TEXTURE_PATH` 1줄,
`stage7_akamu_pillar_field_art_smoke` 의 `FIELD_PATH` 기대값.

### B2. 8층 기둥 틀: 그리스 신전 → 저승 옥사

`stage8_minotaur_pillar_base_imagegen_v1.png`(1440x1440)는 이오니아식 옥빛 대리석 기둥·월계관 횃불·메안더 테의 신전 틀이다.
새 파일 `stage8_udu_okjol_pillar_base_hwangyeok_v1.png`(1440x1440): **저승 옥사(명부) 문간**. 검붉은 옻칠 나무 기둥,
무쇠 띠를 두른 옥살, 쇠사슬, 푸른빛이 도는 흰 종이 초롱, 검은 기와 처마. 절제된 명부 색(검정·검붉은색·흐린 금).
**구도 계약**: 렌더러가 이 그림의 왼쪽·오른쪽을 화면 양옆 기둥 칸에 잘라 넣고 가운데는 전장이 가린다. 옛 그림처럼
**기둥은 바깥 3분의 1씩**, **가운데는 빈 검은 창**을 옛 그림과 같은 사각(옛 파일에서 검은 창 사각을 재서 보고)으로 둔다.

### B3. 8층 가운데 바닥

`stage8_minotaur_center_field_imagegen_v1.png`(1152x1152)는 검은 대리석 판 + 메안더 띠 2줄 + 네 귀 월계관이다.
새 파일 `stage8_udu_okjol_center_field_hwangyeok_v1.png`(1152x1152): **저승 옥사 마당의 검은 점판암 판석**. 메안더 띠 자리에
빛바랜 **붉은 오랏줄 띠**, 네 귀에는 글자 없는 둥근 저승 인장 새김. 판석 크기·격자 간격은 옛 그림과 비슷하게, 가운데는 공과
보스가 잘 읽히게 조용하게(무늬·밝은 점 금지).

배선: `godot/scripts/stages/stage8/stage8_minotaur_pillar_background.gd` 의 `BASE_TEXTURE_PATH`·`FIELD_TEXTURE_PATH` 2줄.

게이트: `stage7_akamu_pillar_field_art_smoke`·`stage8_minotaur_slice1_visual_smoke`·`stage8_minotaur_wiring_smoke`,
7·8층 실전 부트 Vulkan 캡처 1334x750(8층은 양옆 기둥 칸과 가운데 바닥이 한 화면에), B1 차이 마스크.

---

## 배치 C: 전투 진입 착지 배경 3장 (1·2·3층)

매 층 전투 진입 때 도는 착지 줌 인트로(`stage_landing_intro.gd`)의 배경 그림이다. 문구·색은 관제탑이 바꿨다(`52d101c51`).
지금 그림: 1층은 네온 원·홀로그램 등의 **사이버 조선 마을**, 2층은 정글 유적, 3층은 **분홍 네온 하트 방**(바둑판 바닥).
렌더러는 정사각 그림을 화면에 맞춰(`fit`) 그리고 같은 그림을 흐리게 깔며, **가운데에 전장 미리보기가 떠서 줌인**한다.

- 규격: **2048x2048 불투명 RGB**, 위에서 비스듬히 내려다본(부감) 장소 전경, **가운데 약 40%는 전장이 올라앉을 트인 마당**.
- 1층 `stage1_landing_zoom_background_hwangyeok_v1.png` "조선 골목": 해 질 녘 기와지붕 마을, 돌담 골목, 초롱, 가운데 흙마당.
- 2층 `stage2_landing_zoom_background_hwangyeok_v1.png` "봉인된 용소": 안개 낀 골짜기의 깊은 소, 금줄과 부적으로 봉인,
  가운데 평평한 너럭바위.
- 3층 `stage3_landing_zoom_background_hwangyeok_v1.png` "환몽인형각": 꿈결 같은 인형 누각, 한지 창, 매달린 탈·꼭두,
  은은한 초롱빛, 가운데 마룻바닥. 파스텔은 되지만 **분홍 네온 금지**.
- 부제("봉인된 용소"·"환몽인형각")는 다른 레인의 착지 인트로 WIP 와 같다.

배선: `godot/scripts/core/stage_landing_intro.gd` 의 `STAGE_BACKGROUND_PATHS` **1·2·3 세 줄만**(이 파일은 본 트리에 다른 레인
WIP 가 있다. 격리 트리 HEAD 기준 그 세 줄만 바꾼다). `stage_landing_intro_background_smoke`·`tower_landing_background_prewarm_smoke`
의 경로 기대값.

게이트: 두 스모크 + `stage_landing_intro_hwangyeok_copy_smoke`, 1·2·3층 실전 부트에서 착지 인트로 프레임 캡처(0.35·1.05·1.75초).

---

## 배치 D: 아이템 아이콘 12장

`.claude/skills/item-generation/SKILL.md` §3 계약 그대로: **1024 마스터 → 256x256 RGBA 투명**, 받침·판·테두리 없음, 피사체
68~82%, 24·42px 에서 읽힘, 네온·광택·픽셀·글자 금지. `godot/assets/sprites/items/active_item_hq_collection_manifest.json` 갱신.

| 기존 파일 → 새 파일 (`godot/assets/sprites/items/`) | 아이템 | 그림 |
|---|---|---|
| `doping_potion_icon_hq_v1` → `doping_potion_icon_hwangyeok_v1` | 각성침 | 침통에서 뽑힌 불씨 빛 도는 침 한 대(주사기 금지) |
| `boomerang_icon_hq_v1` → `boomerang_icon_hwangyeok_v1` | 회선표 | 반달처럼 휜 조선식 투척 날, 옻칠 나무 |
| `boomerang_metal_icon_hq_v1` → `boomerang_metal_icon_hwangyeok_v1` | 회선표(무쇠) | 같은 모양, 무쇠 날 |
| `milk_bottle_icon_hq_v1` → `milk_bottle_icon_hwangyeok_v1` | 우유병 | 헝겊 마개를 한 백자 호리병(타락), 유리병 금지 |
| `milk_bottle_field_imagegen_v1` → `milk_bottle_field_hwangyeok_v1` | 우유병(필드) | 같은 호리병, 필드에서 읽히게 실루엣을 조금 크게 |
| `cheddar_cheese_icon_hq_v1` → `cheddar_cheese_icon_hwangyeok_v1` | 유락 | 작은 백자 사발에 담긴 요구르트 같은 유락 |
| `camembert_cheese_icon_hq_v1` → `camembert_cheese_icon_hwangyeok_v1` | 소락 | 옻칠 접시 위 둥근 버터 덩이 같은 소락 |
| `emmental_cheese_icon_hq_v1` → `emmental_cheese_icon_hwangyeok_v1` | 제호 | 작은 청자 잔에 담긴 금빛 기름(제호) |
| `stopwatch_icon_hq_v1` → `stopwatch_icon_hwangyeok_v1` | 요술 회중시계 | 손에 드는 작은 앙부일구(반구형 해시계와 영침), 옅은 요술 빛 |
| `magnet_field_icon_hq_v1` → `magnet_field_icon_hwangyeok_v1` | 흡인진 | 윤도(조선 나침반) 원판과 지남철 바늘, 끌어당기는 소용돌이 |
| `dynamite_icon_hq_v1` → `dynamite_icon_hwangyeok_v1` | 폭렬화통 | 한지·새끼줄로 묶은 대나무 화통 다발과 타는 화승(붉은 다이너마이트 금지) |
| `molotov_icon_hq_v1` → `molotov_icon_hwangyeok_v1` | 열화병 | 불붙은 헝겊 심지를 꽂은 옹기 기름병(유리병 금지) |

유락·소락·제호는 셋이 한눈에 갈리게(그릇 모양·색) 만든다. 배선: `godot/scripts/items/active_item_catalog.gd` 의
`*_ICON_PATH` 상수 12줄(우유병 필드 포함)만. `active_item_hq_icon_collection_smoke` 기대값.

게이트: 256px 알파 검사(네 귀 알파 0, 피사체 비율), 24·42px 스트립 보드, `active_item_hq_icon_collection_smoke`,
`active_item_magnet_field_particles_smoke`, 실전 부트 HUD 슬롯 캡처(아이콘 3개 이상이 실제 슬롯에 들어간 장면).

---

## 모든 배치 공통 게이트

1. 자산 검사 JSON(크기·알파·비율·구도 계약), 화면 크기 스트립 보드.
2. `./tools/run_warning_scan.ps1 -Paths` 로 수정한 `.gd` 경고 0, `./tools/run_headless_load_check.ps1` GREEN.
3. 배치별 스모크를 `./tools/run_smoke_tests.ps1 -Tests @(...)` 로, 종단선 `All Godot smoke tests passed.` 까지.
4. 실창 Vulkan 캡처(배치별 위 목록). `git diff --check`.
5. 측정 레인(`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`)이 있으면 Godot 를 띄우지 말고 기다린다.

## 증거 커밋 규칙

`docs/art_candidates/hwangyeok_bitmap_residue_20260925/<배치>/` 에 보드·스트립·JSON·로그만, 배치당 **2MB 이하**.

## 금지

- 렌더러·런타임·게임플레이 상수·절차 FX 수정, 옛 자산 삭제, 호환 식별자 이름 바꾸기.
- 그림 속 글자·숫자·한자, 네온·홀로그램·서양 신전 모티프.
- 본 트리 편집·통합·푸시.
