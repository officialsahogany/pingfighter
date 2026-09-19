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

## 남은 것 (도트 잔존, 후속 교체 대상)

hover 좌/우(제트팩 체공 = 환격전 시각 언어 미정), wall cling/flight, flying
kick, tumble, blade fire, throw, stun, confusion, venom edge dash/strike,
victory, defeat. 코어 이동/공격 중에는 회화만 보이지만 스킬 발동 시 도트가
섞여 보인다.
