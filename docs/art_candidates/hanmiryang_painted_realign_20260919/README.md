# 한미량 인게임 회화 계열 재정렬 (2026-09-19, 사용자 승인)

`docs/art/art_direction.md`(9/17 확정) 기준으로 한미량 인게임 시트를
도트(`hanmiryang_pixel_*`, NR-ART-1 rev4 9/14)에서 부드러운 회화 계열로
재정렬했다. 정체성(측면 포니테일, 남색/상아/붉은 옷, 왼손 나무 방패,
오른손 청동 법구, 단청 구름)은 유지한다. 도트 시트 파일은 롤백 참조로
저장소에 남기고 런타임 경로에서만 뺐다.

## 생성 경로

- AutoSprite MCP, 잠긴 캐릭터 `HanMiryang Rear Cloud Stand v5`
  (`cms49lc1p004wo8xbjgk6tfrt`). 라이브 대시 시트와 8/10 idle 이 같은 캐릭터라
  화풍 계열이 하나로 묶인다. videoTier `turbo`, removeBg `ultra`, 512px 셀.
- 자유 프롬프트 모션은 4장 전부 실패(오른쪽 공격은 카메라가 정면으로 돌아
  얼굴 노출, 왼쪽은 방패 팔을 안 움직임). 8/10 기록(sprite-generation §8.4
  구름 탑승형 = 분포 밖)과 같은 실패형.
- **키포즈→키포즈 비디오 보간**(`first_frame_pose_id`/`last_frame_pose_id`)으로
  전환하자 통과. 승인 키포즈(SD Rear Right/Left Anchor, Beopgu Windup Right,
  Beopgu Low Impact Right, Shield Bash Left, 신규 Glide Lean Left/Right) 사이를
  8프레임씩 보간해 이어 붙였다. 8/10 의 "키포즈 홀드 나열"과 달리 진짜 중간
  프레임이 있고 카메라/소품이 고정된다.
- 걷기는 anchor→anchor 루프가 정지(8/10 "too subtle" 재현)라 `Glide Lean`
  키포즈를 새로 만들고 lean→lean 루프로 뽑았다. 프레임 간 알파 변화량 5~12
  (정지 루프 0).

## 런타임 산출물 (160px 셀, 모두 `hanmiryang_rear_cloud_` 계열)

| 상태 | 파일 | 구성 |
|---|---|---|
| 대기 | `hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean.png` (8/10 v5 판을 정본으로 커밋) | 8f |
| 걷기 좌/우 | `hanmiryang_rear_cloud_walk_{left,right}_lean_p2p_v2_4x2_160.png` | 8f 루프, 네이티브 좌우(미러 아님). v2=구름 잠금(아래 참조) |
| 공격 좌 | `hanmiryang_rear_cloud_attack_left_shield_bash_p2p_v1_4x4_160.png` | 16f, 방패 최대 돌출 f6~f8, f8~f12 유지 |
| 공격 우 | `hanmiryang_rear_cloud_attack_right_beopgu_smash_p2p_v1_4x4_160.png` | 16f, 최저점 f7, f8~f9 유지 |
| 활주 좌/우 | `hanmiryang_rear_cloud_dash_surf_{left,right}_p2p_v1_4x2_160.png` | 8f, 구름 서핑(아래 "활주 v1 서핑" 참조). 옛 미러 v1 시트는 경로에서만 해제 |

패킹: 단일 고정 변환(안티지터). 기준 프레임 alpha 높이 104px, 바닥 y=129 =
라이브 v5 계약. 걷기 lean 시트는 시트당 상수 오프셋(+7/+8px)으로 구름 바닥을
y=129 에 맞췄다. 프레임0 vs idle 프레임0 bbox 차 1~2px → 전환 팝 없음.
사양/해시/세그먼트 ID 는 `godot/assets/sprites/smasher/hanmiryang_rear_cloud_painted_p2p_v1_manifest.json`.

## 배선

- `battle_smasher_sprite_paths.gd` idle/walk/attack 경로 교체. 회화 시트는
  `smasher_pixel_textures.gd` nearest 게이트 밖(linear). 걷기 0.05s/18px 기본
  카덴스, 대기 0.15s 로 복귀(도트 전용 0.10/0.20 비활성).
- `player_sprite_body_insets.gd` 재생성(`tools/measure_player_sprite_body_insets.py`).
- `player_sprite_socket_catalog.gd` 재저작(`tools/author_player_sprite_sockets.py`,
  본 트리에 미커밋으로 있던 warm-prop 마스크 판을 함께 커밋).
- 씰: `smasher_pixel_attack_smoke`, `smasher_pixel_motion_smoke`,
  `smasher_cloud_promotion_smoke`(회화 매니페스트), `player_socket_glow_smoke`,
  `player_socket_part_overlay_smoke` 갱신(파일명은 CI 락스텝 유지).
  `smasher_walk_motion_drive_smoke` 는 HEAD 그대로 GREEN(rear_cloud 계열 계약 복원).
- 실창 QA: `run_smasher_cloud_rev4_windowed_qa.ps1` 760x750 Vulkan 6캡처,
  좌우 벽 접촉 0.0000 / 1334.0000. 하네스는 부모 시그니처(-> Image)와 PW-8
  1334 필드에 맞춰 수리(선재 파손).

## 반증

- 공격 좌 경로를 도트로 되돌리면 `smasher_pixel_attack_smoke`,
  `smasher_cloud_promotion_smoke` RED(로그 `smokes_red_counterproof.log`).
- `battle_fx_map_boundary_smoke` RED 12건은 HEAD 텍스트 상태에서도 동일 서명
  (선재, 본 변경과 무관).

## v2 걷기 (2026-09-19 저녁, 사용자 지적: "서 있을 때 구름 하단의 남색 디테일이 이동할 때도 유지되면 좋겠다")

v1 lean 포즈는 프롬프트가 구름 꼬리를 요구해 구름이 납작해지고 남색 밑단이
사라졌다(남색 밑단 픽셀 idle 대비 16~23%). v2 는 `Glide Lean Left/Right CloudLock`
포즈(구름 크기·실루엣·단청 문양·금점·남색 밑단 고정, 꼬리 금지)를 새로 만들고
lean→lean 루프로 뽑았다. 결과: 남색 밑단 81~82%, 구름 폭 77~79(idle 77),
프레임 간 모션 |dA| 7~17, 뒷모습 유지(피부 픽셀 ≤4; 오른쪽 루프 v1 은 f3~f6 에서
고개가 돌아 얼굴이 보여 반려, v2 로 재생성). 기준 오프셋 0(포즈 프레이밍이
anchor 와 일치). 수치 스크립트: `navy_metric.py`, `cloud_metric.py`.

## 활주 v1 서핑 (2026-09-20, 사용자 선택 2번: "구름을 서핑보드처럼 옆으로 타며 방패를 앞세운 돌진")

옛 활주는 정면 걷기 v1 을 미러한 시트라 방향감이 없었다. 새 시트는 `SD Rear
Left/Right Anchor` 를 `first_frame_pose_id`, 서핑 포즈(`pose_surf_left.png`,
`pose_surf_right_v3.png`)를 `last_frame_pose_id` 로 둔 p2p 8f: f0 정면 서기 →
f2 부터 몸을 옆으로 틀고 무릎을 낮춘 서핑 자세 → f7 홀드. 왼쪽은 방패를
앞세우고 구름이 뒤로 꼬리를 길게 끈다. 오른쪽은 AutoSprite 가 방패를 몸 앞으로
가로지르게 두지 못하고 두 번 연속 손을 바꿔 그려(방패가 오른손으로), 법구를
앞세우고 방패는 왼팔에 붙여 뒤를 가리는 구도로 확정(v3). 패킹은 idle 계열과
같은 단일 고정 변환(`seg_L1/seg_R1` 기준, 구름 바닥 y=128, 셀 가장자리 알파 0),
레시피는 `*_pack.json`. 미리보기: `dash_surf_v1_strips.png`(좌/우 8f),
`vulkan_760x750_dash_surf_left_hold.png`(실창 홀드 프레임).

배선: `battle_smasher_sprite_paths.gd` 활주 경로 교체, 렌더러 홀드 시퀀스
`SMASHER_DASH_SEQUENCE_START_FRAME 0 / HOLD 7`(옛 2→5), 0.66 진행부터 f7 홀드.
`player_sprite_body_insets.gd` 재생성, `player_sprite_socket_catalog.gd` 활주 좌/우
재저작(옛 미러 항목 제거, 좌 f0 foot_l (49,128)), 매니페스트 7시트 72f.
씰: `stage1_dalji_result_sprite_smoke`(늦은 활주 = (480,160) 셀),
`smasher_cloud_promotion_smoke`(72f/7시트), `player_socket_glow_smoke`,
`player_socket_part_overlay_smoke`, `smasher_walk_motion_drive_smoke`,
`player_sprite_wall_slide_smoke`, `smasher_pixel_motion_smoke` GREEN.
반증: 홀드 프레임을 옛 5로 되돌리면 `stage1_dalji_result_sprite_smoke` RED
("late Smasher dash should hold on the final cloud-surf frame (cell 7)").
실창: `tools/run_smasher_surf_dash_windowed_qa.ps1` 760x750 Vulkan 6캡처(대기 →
좌 진입/홀드 → 우 진입/홀드 → 대기 복귀), 홀드 영역 (480,160) 양방향 확인.

후딜 복귀(2026-09-20 사용자: "활주가 순식간에 지나가 어떤 모션인지 안 보인다. 후딜 동안
마지막 활주 자세에서 원래 자세로 되돌아오는 모션"): 활주 종료 즉시 대기로 튀지 않고
후딜(`dash_recovering`, 42f 기본, 입력 차단) 진행 앞 80% 동안 활주 시트를 7→0 으로
되감아 서핑 자세가 풀리며 서는 모션을 그린다(셀당 약 4프레임). 0 프레임이 서 있는
앵커라 대기 시트 인계에 점프가 없다. 후딜 생략(total 0)·연쇄 활주는 옛 동작.
씰 `player_dash_recovery_return_smoke`(CI/pre-push 등록), 반증: 복귀 분기를 끄면 RED 40건.
실창: `run_smasher_surf_dash_windowed_qa.ps1` 9캡처(후딜 0/0.4/0.9 = 홀드 셀·중간 셀·0 셀),
`vulkan_760x750_dash_recovery_strip.png`(홀드→후딜 3단→대기).

후딜 복귀 v1 전용 시트(2026-09-20, 사용자가 되감기를 확인한 뒤 "대시 후 복귀 동작을 하나
제작하는 게 나을 듯"): `hanmiryang_rear_cloud_dash_recover_{left,right}_p2p_v1_4x2_160.png`.
`Cloud Surf Dash Left`/`Right v3` 포즈를 `first_frame_pose_id`, `SD Rear Left/Right Anchor`
를 `last_frame_pose_id` 로 둔 p2p 8f: 서핑 웅크림에서 무릎을 펴고 몸을 뒤로 돌려 서며
구름 꼬리가 접혀 들어간다. 패킹은 가족 고정 배율(L1/R1 앵커)에 구름 밑면만 프레임별
램프(서핑 홀드 밑면 L 128 / R 124 → 대기 지면 130)로 맞춰 두 이음새(서핑 f7→복귀 f0,
복귀 f7→대기 f0)가 bbox 1~2px 안에 든다. 렌더러는 전용 시트가 있으면 후딜 앞 80% 에
0→7 순재생 후 f7(앵커) 유지, 없으면(세린) 활주 시트 되감기 폴백. 소켓 `dash_recover`
좌/우 저작, 인셋 재생성, 매니페스트 9시트 88f. 미리보기 `dash_recover_v1_strips.png`,
실창 `vulkan_760x750_dash_recovery_strip.png`(갱신).

## 알려진 점

- 오른쪽 내리치기는 스냅보다 호를 그리는 스윙. 더 날카롭게 원하면 R2 구간만
  재생성.
- 왼쪽 공격 f4 머리 숙임 프레임 1개(160px 에서 거의 안 보임).
- 걷기 in/out(정자세↔기울기) 세그먼트도 생성해 둠(미사용, 방향 전환 액센트 후보).
