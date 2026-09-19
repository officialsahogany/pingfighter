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
| 대시 좌/우 | `hanmiryang_rear_cloud_dash_*` (8/10 v5 판을 정본으로 커밋) | 기존 |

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

## 알려진 점

- 오른쪽 내리치기는 스냅보다 호를 그리는 스윙. 더 날카롭게 원하면 R2 구간만
  재생성.
- 왼쪽 공격 f4 머리 숙임 프레임 1개(160px 에서 거의 안 보임).
- 걷기 in/out(정자세↔기울기) 세그먼트도 생성해 둠(미사용, 방향 전환 액센트 후보).
