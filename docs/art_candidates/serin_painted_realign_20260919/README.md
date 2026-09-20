# 세린(viper 런타임) 인게임 회화 계열 재정렬 (2026-09-19)

사용자 지시: "세린도 지금 일러스트 확인해보고 지금 한미량 스타일로 만들어줘".
`docs/art/art_direction.md`(9/17) 기준, 한미량 회화 재정렬(363ea1de8)과 같은
언어(뒷모습 치비, 부드러운 회화, 160px 셀)로 세린 코어 시트를 교체했다.
정체성은 캐논 황역 산적 세린 6항목 락(얼굴/보라 눈, 흑자색 높은 포니테일과
장식, 모피 어깨 망토와 금 문장, 흑·짙은 자주 무협 의상, 보라 밧줄 허리띠와
술, 단검 한 자루)을 따른다. 구 `viper_subculture_*` 플러그슈트/제트팩 캐니스터
비주얼은 폐기 컨셉(메모리 2026-08-14)이라 계승하지 않는다.

## 정지 마스터 → 캐릭터

- 캐논 전신 스틸(`viper_serin_hwangyeok_bandit_fullbody_5head_reference_verticalkick_max97_autosprite_v19_still_safe.png`)을
  AutoSprite 캐릭터로 업로드(`cmu8jtkz70001l73d7x3czevq`) → `generate_pose` 로
  "치비 2.5등신·뒷모습 20도·회화" 앵커 2안 생성 → A안(`cmu8jucwg000iuwmwk6dyj88g`)
  채택 → 새 캐릭터 `Serin Chibi Rear Stand v1`(`cmu8jwitu0006wlsfvbkaajk8`)의
  베이스로 재업로드. 이후 모든 포즈/모션은 이 치비 베이스에서 파생.
- Gemini/FLUX/imagegen 미사용. 스타일 변환도 AutoSprite pose 생성으로 해결됐다.

## 산출물 (160px 셀, 4x2=8f, 몸 100px / 발 y≈152 = 기존 viper 계약)

| 상태 | 파일 | 구성 |
|---|---|---|
| 대기 | `serin_rear_idle_p2p_v1_4x2_160.png` | anchor→anchor 호흡 루프 |
| 달리기 좌/우 | `serin_rear_run_{left,right}_p2p_v1_4x2_160.png` | `Run L/R Midstride` 포즈 기준 루프(완전한 보행 주기) |
| 옆차기 좌/우 | `serin_rear_attack_{left,right}_kick_p2p_v1_4x2_160.png` | anchor→Kick Impact→anchor 보간 3+5f, 피크 f1~f3 / f2~f4 |
| 올려차기 좌/우 | `serin_rear_up_kick_{left,right}_p2p_v1_4x2_160.png` | anchor→Up Kick Peak→anchor 4+4f |

패킹: 방향 계열별 단일 고정 변환(우 계열=우 앵커 alpha 높이 100, 좌 계열=좌
앵커 100), 발 기준선 y=152. 세그먼트 ID·sha256 은
`godot/assets/sprites/characters/viper/serin_rear_painted_p2p_v1_manifest.json`.

QA: 셀 가장자리/모서리 alpha 0, 흰 프린지 5~7%, 얼굴 노출 픽셀 ≤4(모든
프레임 뒷모습), 반려=anchor→anchor 달리기 루프(주기마다 정지 2프레임).

## 배선

- `battle_viper_sprite_paths.gd` idle/walk/attack/up_kick 7경로 교체.
  `viper_skill_runtime.gd` 홀로그램 공격 시트(잔상 복제)도 동일 시트로.
- `player_sprite_body_insets.gd` 재생성.
- 씰: `viper_player_sprite_port_smoke` 에 회화 매니페스트 레그 추가(생산 경로
  resource_path·승인 sha256·linear 샘플링). 반증: walk_left 경로를 도트로
  되돌리면 RED. `wall_leap_facing_smoke` 리터럴 경로 갱신.
- 실창 QA: `tools/run_serin_painted_windowed_qa.ps1` + `tests/serin_painted_windowed_qa.gd`
  (본 씬 760x750 Vulkan, 세린 선택, idle/run L/R/attack L/R 5캡처, 그린 시트가
  `serin_rear_` 계열인지 단언).

## 스킬 패스 (2026-09-19 2차, 사용자 "나머지 시트들도 다 제작해봐")

17장 전량 AutoSprite 포즈→포즈 보간(같은 세린 회화 캐릭터, turbo, removeBg
ultra), 패밀리 고정 변환(우향=idle 앵커 0.2247, 좌향=좌 앵커 0.2174), 시트별
frame-0 바닥 앵커, 셀 가장자리 알파 0 게이트. 비트맵 소스는 `.git/lfs` 로
착지. 매니페스트 `serin_rear_painted_p2p_v1_manifest.json` 24장으로 확장.

| 시트 | 포즈/루프 | 앵커 |
|---|---|---|
| hover L/R | 제트팩 하드웨어 없이 부유 + 보라 바람결 (환격전 체공 시각 언어, 사용자 결정 대기) | 바닥 y=135 |
| wall cling L/R | 벽 스트립은 저채도 열 마스크로 후처리 제거 | y=152 |
| wall flight L/R, flying kick L/R | 포즈→포즈 루프 8f | 152 / 킥 147·150 |
| tumble | 웅크림 루프, 중심 y=80 | 중심 |
| blade fire | B1 anchor→release f2,3,5,6,7 + B2 release→anchor f0,2,6 | 152 |
| throw | T1 windup→release f0,2,4,5,6,7 + T2 f2,5 | 152 |
| stun / confusion | 금별 흔들림 / 보라 ? 흔들림 루프 | 152 |
| venom edge dash | anchor→launch 8f (로드만 되고 어떤 렌더러도 그리지 않음) | 133 |
| venom edge strike | **정면** 자세 루프 + X 베기 (보스 위치에서 그려짐) | 152 |
| victory (정면) / defeat | 49f AutoSprite 상한 → 64f nearest 리샘플, 8x8 | 152 |

### 배선·씰

- `battle_viper_sprite_paths.gd` 17경로, `battle_pso_prewarmer.gd` hover 2경로.
- `player_sprite_body_insets.gd` 재생성(플라잉킥 L (0.194,0.150) / R (0.144,0.144),
  잔차 25/23 > 6 → 프레임별 앵커 없음).
- `viper_player_sprite_port_smoke` 매니페스트 레그: `player_victory_sheet` /
  `player_defeat_sheet` 는 모든 캐릭터가 같은 키를 덮어쓰므로 viper 선택 배틀 로드
  (`load_all({selected_character_type: viper, include_all_characters: false,
  include_result_sheets: true})`) 에서 읽는다. 반증: victory 경로를 도트로 되돌리면 RED.
- `player_sprite_wall_slide_smoke` 9번 레그: 옛 "플라잉킥 인셋 0(셀 오버행)" 픽스처
  전제가 회화 시트에서 깨지므로, 등재 인셋 기준 "벽 안쪽 + 벽선에 정확히 닿음"
  일반 계약으로 강화. 반증: 플라잉킥 슬라이드를 절반으로 줄이면 12레그 RED
  (인셋 표만 바꾸면 슬라이드·판정이 같은 표를 읽어 GREEN = 표 오류는 이 레그의
  대상이 아님).
- 실창 QA 확장: hover(제트팩 입력 18틱), wall cling/flying kick/wall flight
  (marshal phase 1/2/0 포크), tumble/blade fire(blade_motion phase 0/2 포크).
  phase 2 는 킥 대상이 없으면 한 틱 안에 끝나므로 틱 없이 캡처. 11캡처 전부
  `serin_rear_` 시트. `vulkan_760x750_skill_poses_3x.png` =
  idle/hover/wall cling/flying kick/wall flight/tumble/blade fire 크롭.
- 실창 미캡처(경로 씰만): throw, stun, confusion, venom edge strike, victory, defeat.

## 피드백 패스 v2 (2026-09-20, 사용자 3건)

1. **제자리 시트가 약간 오른쪽을 본다** → `Idle Straight Rear` 포즈(등을 카메라에
   정면으로) + 같은 포즈→같은 포즈 3초 "locked-off" 호흡 루프. 첫 시도(기본 길이,
   느슨한 프롬프트)는 턴어라운드(정면 노출 5/8)로 반려. 패밀리 스케일 기준은 v1 idle
   앵커 그대로(다른 시트와 크기 연속). → `serin_rear_idle_p2p_v2_4x2_160.png`
2. **체공 중 좌우 이동해도 항상 우측을 본다** → v1 hover_left 원화가 우향이었다
   (런타임 picker `player_walk_direction` 은 정상, 실창에서 좌 입력 시 left 시트 선택
   확인). 새 포즈 `Hover Left Jaw`(왼 턱/귀 노출·포니테일 우측 = 좌 킥 앵커 방향)
   + 부유 루프. "turned toward the viewer's LEFT" 표현은 두 번 실패, "왼 턱/귀가
   보이고 포니테일은 이미지 오른쪽" 식의 구체 기술로 통과.
   → `serin_rear_hover_left_p2p_v2_4x2_160.png`
3. **월영참/혈영참 검기 발사 후 회전 디테일 부족** → 런타임은 텀블 시트를 회전시키지
   않으므로(`viper_blade_spin_angle_degrees` 미사용) 회전은 시트가 들고 있어야 한다.
   `Tumble Full Spin`(Tumble Curl→Tumble Curl, 360° 공중제비) 을 24f 로 재추출해
   단조 프레임 [0,5,8,10,12,14,16,19] 8장 → 8프레임 전부 다른 각도.
   → `serin_rear_tumble_p2p_v2_4x2_160.png`

3-v3 (사용자 재지적 "360도 도는 느낌이 아님, 이전 세린 시트 참고"): 원인은 **런타임이
텀블 스프라이트를 이미 회전시킨다**는 것(`viper_skill_context_builder` →
`player_sprite_rotation_degrees = blade_spin_angle`, 일반 2회전/암흑 3회전, 렌더러
`_draw_rotated_texture_region`). v2 처럼 시트에 공중제비를 구우면 두 회전이 싸운다.
옛 도트 시트가 잘 읽힌 이유 = 매 프레임 (80,80) 중심의 **고정된 조밀한 공**(66x80)이라
런타임 회전이 깨끗한 원운동으로 보였기 때문. v3 = `Tumble Ball Tight` 포즈 + locked-off
홀드 루프(머리카락 끝/술만 흔들림) 를 frame-0 bbox 중심이 (80,80) 에 오는 고정 변환으로
패킹(67x75, 중심 79/80). `tumble_v3_runtime_spin_sim_2x.png` = 45° 스텝 런타임 회전
시뮬. 실창 하네스는 `blade_spin_angle = PI/3` 을 포크해 그린 각도 60° 를 단언.
→ `serin_rear_tumble_p2p_v3_4x2_160.png` (v2 삭제)

3-blade_fire v2 (사용자 명확화 "검기 발사 후 축회전, 발사 전 다람쥐 회전 말고"): 3번의
진짜 대상은 **발사 후(phase 2) blade_fire 시트**였다. 옛 도트 blade_fire 는 공중에서
세로축으로 한 바퀴 도는 턴어라운드(뒤→옆→앞→옆→뒤)인데 v1 은 서서 던지는 동작.
v2 = Blade Throw Release→같은 포즈, "세로축 1회전 피겨 스핀" 프롬프트로 24f 재추출 후
단조 8프레임 [1,5,7,10,12,14,16,19] (60ms 루프 = 480ms 에 1회전, phase 2 66/90프레임
동안 2~3회전 = 옛 시트와 같은 리듬). 발 앵커 y=152 (점프는 런타임).
`blade_fire_v2_yaw_spin_2x.png`. → `serin_rear_blade_fire_p2p_v2_4x2_160.png` (v1 삭제)
텀블 v3(발사 전 공)은 유지: 옛 시트와 같은 중심 고정 공 구조.

v1 3장은 삭제, 매니페스트 path/sha 갱신, 인셋 표 재생성. 실창 QA 하네스에
hover_left/hover_right(체공+좌/우 입력, 기대 시트 접두 단언) 2캡처 추가 → 13캡처.
`vulkan_760x750_feedback_v2_3x.png` = idle / hover_left / hover_right / tumble 크롭.

## 월담야습 / 검기파 피드백 (2026-09-20, 사용자 2건)

1. **월담야습 잠입 중 좌우 이동이 정지 포즈로 미끄러짐** → 원인: 런타임이 배틀
   `player_speed` 를 0 으로 보고하고 `current_pos` 를 직접 움직이므로 공용
   `player_actor_animation_state` 의 이동거리 오도미터가 서고, draw 컨텍스트의
   `player_speed=lateral_motion_dir` 로 걷기 시트만 골라져 0 프레임이 미끄러짐.
   수리 = `viper_skill_wall_leap_runtime` 이 같은 규칙(최고속도x60x0.10 px 예산, 멈추면
   0, 벽에 막혀 이동 0 이면 정지)으로 `walk_frame` 을 굴려 `player_sprite_frame` 으로
   덮어쓴다. 씰 `wall_leap_facing_smoke` 걷기 사이클 레그(40프레임에 4프레임 이상·정지 0·
   벽 밀기 0). 반증: 프레임을 0 고정하면 RED.
2. **월담야습 좌클릭 검기 / 검기파 참격이 발차기 모션** → 둘 다 공용 `player_hit_*`
   경로로 기본 타격(옆차기) 시트를 그리고 있었다(옛 도트도 동일). 새 변형 키
   `player_hit_variant = "viper_slash"` 를 두 런타임의 draw 컨텍스트가 싣고, 라우터
   `_get_player_directional_attack_texture` 가 그때만 칼 시트(`viper_slash_left/right_sheet`,
   없으면 발차기 폴백)를 고른다. 시트 = `serin_rear_slash_{left,right}_p2p_v1_4x2_160.png`
   (Rear Left Anchor/Original → Slash Impact 포즈 → 앵커, 임팩트 = 프레임 3 =
   `SLASH_IMPACT_FRAME` 계약, SR2 f1~3 보라 글리치 프레임은 제외). 경로 상수·
   battle_resources 스펙/캐시·draw 컨텍스트·월담야습 프리웜(칼+발차기 둘 다)·매니페스트
   26장·인셋 표. 씰: `wall_leap_facing_smoke`(변형 플래그·칼 시트 해석·발차기 시트 배제)·
   `viper_ricochet_slash_smoke` leg15(변형 플래그). 반증: 플래그 제거 시 RED 8건.
   실창 QA 하네스에 월담야습 SLASH 포크 좌/우 캡처 추가(15캡처).
   `slash_left_right_v1_2x.png`.

## 기본 옆차기 16f 파워 킥 v2 (2026-09-20, 사용자 "윗발차기는 좋고 옆차기를 더 고프레임·역동적·힘차게")

- 새 포즈 Kick L/R Chamber(무릎 접어 코일) + Kick L/R Power Peak(점프 옆차기, 상체 기울임,
  보라 속도선). 세그먼트 3개/방향(앵커→챔버, 챔버→피크, 피크→앵커) 8f 씩 → 단조 16프레임:
  L = L1[1,2,7](L1 f3~6 은 정면 노출 턴어라운드라 제외) + L2[1,3,4,5,6,7] + L3[0,1,2,3,4,5,7],
  R = R1[2,5,7] + R2[1,2,3,4,6,7] + R3[0,1,2,3,4,5,7]. 피크 = 인덱스 8. 발 앵커 y=152
  (점프 프레임은 프레임-0 기준 고정 변환이라 자연히 떠오른다).
- 런타임 계약: 세린 기본 타격 4x4 16f — `battle_draw_actor_context`(rows 4 / hit_frame_count 16),
  `battle_update_effects_sprite_context_builder`(16), `viper_skill_runtime` 홀로그램 잔상
  16f + v2 경로. 칼 시트(월담야습/검기파)는 4x2 8f 유지(자기 컨텍스트가 frame 0..7 만 냄,
  같은 160px 셀·4열 슬라이스라 안전). 타격 길이 0.40s 그대로 → 25ms/프레임.
- 씰: `viper_player_sprite_port_smoke`(640x640·16), `viper_shadow_step_port_smoke`(잔상 4x4
  마지막 셀 (480,480)), `viper_shadow_step_angled_kick_smoke`(UV 16셀), `wall_leap_facing_smoke`
  경로. 덤: `stage1_dalji_result_sprite_smoke` 의 한미량 경로 상수가 9/19 회화 착지 뒤 낡아
  RED 였던 것(걷기 v2·공격 시트) 갱신.
- 실창 QA: attack_left/right 캡처가 v2 4x4 시트 셀 3(챔버) 로 그려짐. `attack_kick_v2_16f_2x.png`.
- 롤백 = v1 4x2 시트 복원 + 위 세 상수(rows 2 / 8 / 홀로그램 8) 되돌리기.

## 옆차기 접촉 타이밍 (2026-09-20, 사용자 "빠른 공은 맞고 난 뒤에 늦게 찬다, 항상 맞을 때쯤 맞춰서")

- 원인 두 가지: (a) 선행 재생 `_get_anticipatory_start_frame` 은 한미량 16f/0.36s 용 고정 표라
  세린 16f/0.40s 파워 킥에선 임팩트(8)가 접촉보다 3프레임 이르거나(느린 공) 아예 못 걸리고,
  (b) 선행 창(220px)을 한 프레임에 건너뛰는 빠른 공은 접촉 트리거가 0 프레임부터 재생해
  임팩트가 접촉 0.2s 뒤에 나온다.
- 수리: 스프라이트 컨텍스트에 `player_hit_impact_frame`(세린 = 8, 미선언 = 0) 선언 →
  `player_actor_animation_state` 가 (1) 선행 재생 시작 프레임을 "접촉 예상 프레임에 임팩트가
  오도록" 역산(`_get_impact_aligned_start_frame`, 시트 프레임/게임 프레임 = count/(duration·60)),
  (2) 새 `trigger_contact_hit`: 선행 없이 접촉하면 임팩트 프레임부터, 선행이 뒤처져 있으면
  임팩트로 스냅, 앞서 있으면 되감지 않음. 파사드 `trigger_player_hit`(패들 바운스 라우터·
  파워 스매시 공용) 이 접촉 트리거로 간다. 임팩트 미선언 캐릭터(한미량 등)는 옛 동작 그대로.
- 씰 `viper_kick_contact_timing_smoke`(CI/pre-push 등재): 4/10/20/40px/f 낙하 공에서 접촉 직전
  프레임이 임팩트±2·접촉 시 임팩트, 320px/f 선행 건너뛰기 → 임팩트부터, 뒤처진 선행 스냅,
  앞선 follow-through 비되감기, 미선언 0 프레임, 파사드 경로. 반증: 옛 표 + 직접 trigger_hit
  이면 느린 공 11프레임(이름)·빠른 공 0프레임(늦음) RED.

## 활주 = 슬라이딩 태클 시트 (2026-09-20, 사용자 "축구 태클 자세, 최대한 마지막까지 길게")

- 세린에겐 활주 시트 자체가 없었다(도트 시절부터 달리기 시트를 그림; 대시 시트 경로는
  한미량/대장장이만). 새 경로 `viper_player_dash_left/right_sheet`: 경로 상수, battle_resources
  스펙/캐시, draw 컨텍스트(`has_player_directional_dash_sheet` viper 포함), 스프라이트 컨텍스트.
- 시트 = `serin_rear_dash_slide_{left,right}_p2p_v1_4x2_160.png`: 포즈 `Slide Tackle L/R`(엉덩이로
  미끄러지며 앞다리를 땅에 길게, 먼지+보라 속도선) → 진입 세그먼트 앵커→태클 [2,5] + 태클 시작
  [7] + 홀드 루프(locked-off, 먼지만) [0,2,4,6,7]. ★진입 프레임(서 있음)과 슬라이드 프레임은
  바닥선이 달라 세그먼트별 바닥 앵커(슬라이드 시작 프레임을 홀드 그룹에 넣어 y=152).
- 렌더러 홀드 시퀀스를 세린에도 적용: 대시 진행 0~55% 동안 0→7 진입, 이후 대시가 끝날 때까지
  7(태클 완성) 홀드(`VIPER_DASH_SEQUENCE_START_FRAME/HOLD_FRAME/HOLD_START_PROGRESS`).
  한미량 시퀀스(2→5, 66%)는 그대로.
- 씰 `viper_player_sprite_port_smoke` 활주 레그: 시트 로드·좌/우 선택·경과 0/4/8/12 프레임에
  0/3/7/7. 반증: 경로 제외 + 홀드 시퀀스 끄기 → RED 14건. 실창 QA: 대시 상태 포크
  (진입 0%, 홀드 80%) 3캡처, 홀드 셀 (480,160) 단언. `dash_slide_left_right_v1_2x.png`.
- 활주 후딜 복귀(2026-09-20 사용자: "활주가 순식간에 지나가 어떤 모션인지 안 보인다"):
  후딜(`dash_recovering`, 입력 차단·speed 0) 진행의 앞 80% 동안 활주 시트를 7→0 으로
  되감아 태클 자세에서 일어나는 모션을 그리고, 나머지는 0(서 있는 앵커)을 든다.
  렌더러 `_is_dash_recovery_return_active` / `_get_player_dash_recovery_frame`
  (`DASH_RECOVERY_RETURN_END_PROGRESS 0.8`), 한미량과 공용. 씰
  `player_dash_recovery_return_smoke`(세린/한미량 스윕·활주 홀드 셀과 이음새·방향·옛 경로).
- 활주 후딜 전용 복귀 시트 v1(2026-09-20, 사용자 "세린도 대시 후 복귀 동작"):
  `serin_rear_dash_recover_{left,right}_p2p_v1_4x2_160.png`. `Slide Tackle L/R` 포즈 →
  `Rear Left Anchor` / `Original` 앵커 p2p 8f: 뻗은 다리를 거두고 손으로 밀어 웅크렸다가
  일어서며 먼지가 사라진다. 가족 변환(L=seg_L1, R=idle 앵커, 100px) + 밑면 램프(태클 홀드
  밑면 L 154 / R 150 → 서기 152)로 활주 f7→복귀 f0 동일, 복귀 f7 = 활주 진입 앵커.
  렌더러는 전용 시트가 있으면 되감기 대신 0→7 순재생(`player_dash_recover_*_texture`,
  `viper_player_dash_recover_{left,right}_sheet`). 매니페스트 30시트. 씰
  `viper_player_sprite_port_smoke`(로드·컨텍스트 노출), 실창 `run_serin_painted_windowed_qa.ps1`
  21캡처(후딜 0/0.4/0.9 = 복귀 0 셀·중간 셀·(480,160)). `dash_recover_v1_strips.png`,
  `vulkan_760x750_dash_recovery_strip.png`.

## 남은 것

- 체공 시각 언어(제트팩 하드웨어 vs 부유+바람결) 사용자 결정.
- venom edge dash 시트는 렌더러 소비자가 없다(로드만).
- 실플레이 미검증.
