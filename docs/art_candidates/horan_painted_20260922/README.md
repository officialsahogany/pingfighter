# 호란(commando 런타임) 회화 재정렬 + 트윈스틱 조준 뼈대 (2026-09-22)

사용자 지시: "호란도 세린, 한미량과 동일한 방식으로 시트를 제작하면 좋겠구먼" →
"단총통·삼안속총·연주총통·투망총통·신기화전 같은 조준형 화기류들을 마우스로
방향을 정하고 클릭하면 발사되는 방식으로 바꾸려고 하는데, 마우스의 방향에 따라서
호란이 해당 마우스 방향으로 조준하고 있는 모습으로 바꿀 수 있나?" → 결정
"1. 트윈스틱식 2. 이동 중에도 조준 자세 3. 뼈대 먼저".

`docs/art/art_direction.md`(9/17) 기준, 한미량(363ea1de8)·세린(5def48ad6) 회화
재정렬과 같은 언어(뒷모습 치비, 부드러운 회화, 160px 셀, 몸 100px / 발 y≈152)로
호란 코어 시트를 교체했다. 정체성은 캐릭터 선택 정본 스틸(금발 쌍둥이 올림머리와
땋은 머리·붉은 술, 호랑이 가죽 망토, 호피 상의, 상아색 소매, 검은 치마와 술·허리
주머니, 검은 교차 각반과 짚신, 짧은 화승 단총통)을 따른다. 구 `commando_subculture_*`
베레모/배낭 비주얼은 계승하지 않는다.

## 정지 마스터 → 캐릭터

- 캐릭터 선택 정본 스틸 `godot/assets/ui/character_live2d/horan_fullbody_reload_calm194_v3_still.png`
  → AutoSprite 캐릭터 `Horan Sangun Fullbody Still 20260922`(`cmuc52ih0000nbabstnawn03t`)
  → `generate_pose` "Chibi Rear Stand A/B"(3등신 치비, 뒷모습 20도) → A안 채택 →
  `Horan Chibi Rear Stand v1`(`cmuc55um80005m0neglb8i6vn`)로 재업로드. 이후 21개
  포즈·모든 루프는 이 치비 베이스에서 파생. Gemini/FLUX/imagegen 미사용.

## 뼈대 설계 (사용자 결정 3항)

- **몸 시트는 전부 빈 그립.** 무기는 `commando_weapon_aim_hand_cannon_v1.png`
  한 장(조준 포즈에서 잘라낸 단총통, 위를 향함)을 프레임별 그립 앵커에서 마우스
  각만큼 돌려 얹는다(`draw_primitive` 4점 쿼드, GRT-061/066). 5종 화기의 환격전
  리디자인(현재 링피아풍 현대식)은 뒤 단계 = 코덱스 imagegen 레인. 삼안속총·투망총통·
  신기화전은 그때까지 옛 b2v2 원근 스프라이트를 오버레이로 쓴다.
- **띠 3개 × 대기/걷기(좌·우) = 조준 시트 9장.** `commando_aim_state` 가 물리
  틱마다 뷰포트 마우스를 전장 좌표로 옮겨 각(0=위, ±80 클램프)과 띠(left/center/right,
  히스테리시스 18°/12°)를 잡고, 발사 기하와 draw 컨텍스트가 같은 스냅샷을 읽는다
  (표시 = 물리). 포인터가 없는 곳(모바일·헤드리스·패드)은 옛 보스 자동 조준 + 정면 띠.
- **가운데 띠는 오버레이를 몸 뒤에** 그려 총열만 어깨 위로 보인다(뒷모습 정면 조준은
  양손이 몸통에 가린다). 옆 띠는 뻗은 팔 끝(주먹 실측 앵커) 앞에 그린다.
- 발사: 좌클릭 → 24프레임 지연 뒤 격발(옛 계약 유지). 격발 순간의 스냅샷 방향으로
  발사체가 나가고(총구 = 오버레이 끝점), 사후 18프레임 반동이 오버레이를 총구 반대로
  최대 5px 민다. 옛 `commando_subculture_pistol_fire_sheet` 등 조준형 화기 발사
  시트는 조준 시트가 로드된 경로에서 꺼진다(벽력완구·질려포통·화조뢰 시트는 종전대로).

## 산출물 (160px 셀, 4x2=8f, `godot/assets/sprites/characters/commando/painted/`)

| 상태 | 파일 | 구성 |
|---|---|---|
| 조준 대기 좌/중/우 | `horan_rear_aim_idle_{left,center,right}_p2p_v1_4x2_160.png` | 포즈→같은 포즈 호흡 홀드 (center 는 팔 안정 프레임 부분집합) |
| 조준 걷기 (걷기 방향 × 띠) | `horan_rear_aim_walk_{left,right}_{left,center,right}_p2p_v1_4x2_160.png` | 트레드밀 루프(다리만 교차, 팔 고정) |
| 활주 좌/우 | `horan_rear_dash_sprint_{left,right}_p2p_v1_4x2_160.png` | 빈손 사냥꾼 스프린트 런지: 진입 3f + 런지 홀드 5f (0→7 뒤 7 홀드, 55%) |
| 활주 후딜 복귀 좌/우 | `horan_rear_dash_recover_{left,right}_p2p_v1_4x2_160.png` | 런지 → 조준 자세 0→7 순재생 |
| 공 타격 | `horan_rear_attack_club_strike_p2p_v1_4x2_160.png` | 빈손 곤봉 스윙(우측 강타, 좌측은 미러), 임팩트 프레임 2 |
| 임시 무기 오버레이 | `commando_weapon_aim_hand_cannon_v1.png` | 66x190, 셀 12x34 · 피벗 (6,31) · 총구 (6,1) |

세그먼트 ID·sha256·프레임별 앵커 블록은 `horan_rear_painted_p2p_v1_manifest.json`.

QA: 셀 가장자리 알파 0, 모든 프레임 뒷모습. 반려·재생성: "screen-left 로 side-step"
프롬프트는 3번 연속 정면으로 돌아섰다 → "treads in place on a treadmill, no travel,
no turning" 으로 해결(좌 걷기 3장 v4, 우-우 v5). 대기 center v1 은 팔이 흘러
안정 프레임 부분집합으로.

## 배선

- `battle_commando_sprite_paths.gd` 15경로, `battle_resources.gd` 스펙(옛 공격
  시트는 `commando_player_legacy_attack_sheet` 로 보존), `commando_aim_state.gd`
  (레지스트리 카탈로그·컨트롤 deps·draw-scene deps·부트 워밍업/프리웜 키 1:1),
  `commando_aim_anchor_table.gd`(앵커 = `tools/author_commando_aim_anchors.py`
  생성, `--check` 로 표류 검출), `battle_scene_actor_update_driver._sample_commando_aim`
  (컨트롤러 이전에 config.commando_aim_snapshot), `commando_firearm_origin_geometry`
  (포인터 방향 발사·지연 발사 갱신 키), `battle_draw_actor_commando_context.build_aim_context`,
  `stage1_player_sprite_renderer`(조준 분기 + 오버레이 쿼드 + 활주 홀드 계약 soldier).
- `player_sprite_body_insets.gd` 재생성(오버레이는 EXPECTED_SKIPS).
- 씰: `commando_twin_stick_aim_smoke`(각·띠·스냅샷·발사 기하·draw 컨텍스트·렌더러·
  오버레이 쿼드·활주 계약·배선, CI/pre-push 등록), `commando_pistol_fire_sheet_smoke`·
  `commando_attack_sheet_smoke`·`commando_weapon_fire_sheet_smoke`·
  `commando_radio_call_sheet_smoke` 에 조준 경로 레그(옛 경로는 조준 시트를 뺀
  텍스처로 유지). 반증 6종(기하 무시·렌더러 분기·활주 우선·드라이버 스냅샷·권총 게이트·
  오버레이 쿼드) 각각 RED 확인 뒤 복원.
- 실창 QA: `tools/run_horan_twin_stick_windowed_qa.ps1` + `tests/horan_twin_stick_windowed_qa.gd`
  (본 씬 760x750 Vulkan, 호란 선택, 21캡처: 조준 대기 3띠·걷기 3·발사 준비/반동·
  활주 진입/홀드·복귀 3·타격 2; 발사체가 포인터 방향으로 나가는지, 오버레이가 총구
  주변에서만 픽셀을 바꾸는지(무오버레이 캡처 차분) 단언). `vulkan_760x750_contact_16legs_3x.png`.

## 다음 단계 (미착수)

- 5종 화기 환격전 리디자인 오버레이 + 스킬 구슬 아이콘(코덱스 imagegen), 그때
  `WEAPON_OVERLAYS` 치수/피벗만 갱신.
- 벽력완구·질려포통·화조뢰 전용 시트, 승리/패배, 무전 호출 시트 회화 교체.
- 발사 준비(24f 지연) 중 시각 신호(현재 반동만), 곤봉 타격 중 무기 앵커.

## 2차: 무전 호출·승리·패배 (2026-09-23)

사용자 질문 "호란의 모든 시트가 환격전 스타일로 교체되었나?" 조사에서 무전 호출·라운드 승리·라운드 패배
시트가 아직 **은퇴한 옛 캐릭터(흰 트윈테일·베레모·배낭)**를 그리고 있었다(보급·재장약·신기화전을 부를 때마다,
라운드가 끝날 때마다 다른 사람으로 바뀌어 보임). 같은 치비 베이스에서 포즈 3개와 같은 포즈로 돌아오는 루프 3개를
만들어 1차와 같은 패밀리 배율(조준 대기 왼쪽 기준 몸 100px, 발 y=152)로 포장했다.

| 시트 | 상태 | 포즈 | 원본 시트 |
| --- | --- | --- | --- |
| `horan_rear_horn_call_p2p_v1_4x2_160.png` | 무전 호출 = 뿔피리(스킬 설명 "뿔피리로 전령매를 부름"), 110ms x 8 반복 | Horn Call Rear | `cmudr26y50005uai66apk7snr` |
| `horan_front_victory_p2p_v1_4x2_160.png` | 라운드 승리 = 정면 주먹 환호(작은 점프) | Victory Front | `cmudr24ff0001uai6iqb1xi1x` |
| `horan_rear_defeat_p2p_v1_4x2_160.png` | 라운드 패배 = 뒷모습 한쪽 무릎 | Defeat Kneel Rear | `cmudr1jix002jzxxzi4utjlz5` |

격자·프레임 수·재생 속도는 옛 시트와 같아(4x2, 8프레임) 런타임 상수는 그대로다.

## 3차: 수련장 사격 (2026-09-24)

사용자 요청 "호란의 수련장 시트 모습은 호란이 오른쪽을 향해 양손에 단총통을 들고 조준하고있고, 수련이펙트는
단총통을 쏴서 총알이 허수아비인형으로 날아가 인형을 맞추는 모션까지". 수련장 대기와 타격은 그때까지 전투의
뒷모습 곤봉 타격 시트를 빌려 쓰고 있었다.

| 시트 | 상태 | 포즈 | 원본 시트 |
| --- | --- | --- | --- |
| `horan_side_training_aim_fire_right_p2p_v1_4x4_160.png` | 수련장 대기(0번 칸 조준)와 사격(1번 칸 발사, 2~5번 칸 반동, 6~15번 칸 다시 겨눔), 45ms x 16 | Aim Right Profile (`cmuf5mv21000puwc4030v7eti`) | `cmuf5uj1l000qohdk99myrb33` |

- 같은 치비 베이스, 첫 프레임과 끝 프레임이 같은 포즈(p2p)라 마지막 칸이 대기 칸으로 이어진다. 1·2차와 같은
  패밀리 배율(조준 대기 왼쪽 기준 몸 100px, 발 y=152), 고정 변환 ox=24 oy=47(칸마다 다시 맞추지 않음).
- 총구 입 = 칸 (124, 90), 0·1번 칸 실측. 총알은 총구 높이 그대로 수평으로 날아가 인형 허리띠(바닥 위 70px,
  인형 비트맵의 몸 앞면 -22px 에서 2px 앞)를 맞힌다. 휘두르기 타격점(가슴, 바닥 위 104px)으로 솟게 하면
  수평 총신과 16° 어긋난다.
- 시간: 딸깍 45ms 뒤 발사(전투 단총통 발사음) → 155ms 비행 → 200ms 명중(탄 명중음, 멈춤 45ms). 휘두르는
  캐릭터의 접촉(360ms)보다 이르다. 발사음 꼬리(1.16s)는 자연 종료에 두고 모달 닫힘·취소·재시작만 끊는다.
- 빛(선 없음, 프리웜 글로우 텍스처만): 총구 불꽃 110ms(주황 번짐 + 앞으로 뻗는 빛 덩이 셋 + 흰 심 + 반짝임),
  화약 연기 520ms(옅은 연기 셋), 철환(전투 단총통 탄과 같은 금빛, 빛 조각 12개 꼬리 + 뜨거운 심).
- 씰: `tower_training_strike_presentation_smoke` 에 타임라인·수평 명중·실제 PNG 총구 실측·인형 비트맵 몸
  앞면·발사음 꼬리 보존·전투 프리웜 등록 레그. 반증 4종(총구 상수·자연 종료 꼬리 절단·비수평 명중·등록 누락)
  각각 RED 확인 뒤 복원.
- 실창: `tools/run_tower_training_strike_visual_qa.ps1` (2020x1246 Vulkan) 호란 레그에 발사·비행 프레임 추가,
  총구 불꽃 994·비행 중 철환 246·앞쪽 번짐 0·명중 뒤 잔상 0. 옛 고정 인형 영역(1070,610)은 도장 재배치 뒤
  무대 아래를 가리켜 뷰 모델의 인형 슬롯으로 바꿨다. `painted_batch3_training_aim_fire_1x.png`.
