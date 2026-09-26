# 홍련 생동감 정면 시트 후보 (2026-09-26)

사용자 요청: "홍련 시트가 지금좀 부자연스러운데, 환묘연묘처럼 좀 생동감있고 자연스럽게 다시한번 만들어볼래?"

같은 날 앞서 만든 조선풍 정면 시트(`hongryun_joseon_front_pixel_20260926/`)의 디자인(쌍머리·붉은 댕기·이마 문양·붉은 눈·교차 저고리·자주 치마·검은 바지·손바닥 불꽃)은 그대로 두고, 움직임과 런타임 연출을 환묘 연묘(3층) 방식으로 다시 만들었다.

## 부자연스러웠던 원인

1. 걷기가 `iso_walk_down`(카메라 쪽으로 걸어오는 동작)이라, 좌우로 이동하는 보스가 제자리에서 앞으로 걷는 발놀림만 보였다. 몸·머리카락·소매는 거의 움직이지 않았다.
2. 기준 원화가 칸의 88%를 채워 AutoSprite가 몸을 크게 움직일 여백이 없었다. 연묘 기준 자세는 약 63%다.
3. 포즈마다 그리는 크기가 달라(걷기 110, 공격 146, 돌진 128) 동작이 바뀔 때 몸이 커졌다 작아졌다 했다.
4. 왼쪽으로 갈 때 시트 전체를 좌우 반전해 불꽃 든 손이 순간적으로 바뀌었고, 방향 전환 모션과 정지 모션이 없었다.

## 제작

- 기준: 조선풍 정면 원화를 1024 캔버스에 64% 크기로 줄여 새 캐릭터로 올림(`hongryun_lively_identity_upload_v1.png`, AutoSprite `cmuidieos000hixmuy0ou8x96`).
- 공통 첫 자세: `generate_pose` "Front Step Anchor"(`cmuidj0770003evm7owosown0`, `hongryun_front_step_anchor_v1.png`). 정면, 한쪽 무릎을 든 걸음 자세. 모든 모션이 이 자세에서 시작한다(연묘와 같은 방식).
- 모든 모션은 AutoSprite turbo, 첫 프레임 고정, 512px 32프레임 원본이다(`raw/`). 런타임 시트는 그중 8프레임을 골라 4x2로 다시 배치했을 뿐 그리거나 보간한 프레임은 없다.
- 기본 템플릿(`raw_prompt` 끔)은 방향을 말하지 않아도 몸을 오른쪽 3/4로 돌려 버렸다. 정면을 유지해야 하는 걷기·정지·던지기는 `raw_prompt`로 생성했다.

| 역할 | 원본 take | AutoSprite 시트 | 사용 프레임 | 런타임 |
| --- | --- | --- | --- | --- |
| 걷기(좌우 공용) | `march_b_raw` | `cmuidrkas000d2cll0fngyt67` | 2,4,6,7,9,10,12,14 | `stage5_hongryun_boss_walk_lively_v1_4x2.png` |
| 정지 | `idle_raw` | `cmuidwah20006ccja330nph3c` | 6,8,10,12,20,22,24,26 | `..._idle_lively_v1_4x2.png` |
| 공 접촉 | `strike_frontal` | `cmuidr8r400012cllj1lfq92e` | 8,9,11,13,14,15,16,17 | `..._hit_lively_v1_4x2.png` |
| 화염구 시전 | `throw_raw` | `cmuidwaoc0008kpld1m6egcnn` | 16,17,18,19,20,22,24,27 | `..._attack_lively_v1_4x2.png` |
| 오른쪽 돌진 | `dash_right` | `cmuidm5oo001113y7cs0ep9s3` | 6,7,8,9,12,22,28,30 | `..._dash_right_lively_v1_4x2.png` |
| 왼쪽 돌진 | `dash_left_retry` | `cmuidrc3000052cllvamkc48f` | 4,7,8,11,14,18,21,22 | `..._dash_left_lively_v1_4x2.png` |
| 방향 전환 | `twirl` | `cmuidm4cu000612c0y8b0p8te` | 5,6,8,10,12,14,18,22 | `..._turn_lively_v1_4x2.png` |

위 표는 첫 착지(b7835061e) 당시의 32프레임 번호와 v1 파일이다. 지금 런타임은 같은 프레임을 풀컬러로 다시 뽑은 `..._lively_v2_4x2.png`이고, 재내보내기 시트 ID와 native 프레임 번호는 `hongryun_lively_runtime_manifest_v2.json`에 있다(아래 "풀컬러 재포장").

프레임 선택 근거:
- 걷기: 한 보폭 주기가 원본 13프레임(2→15, 15번은 2번과 거의 같음)이라 움직임 누적량이 같은 간격이 되도록 8칸을 골랐다. 마지막 칸에서 첫 칸으로 넘어가는 차이도 칸 사이 차이와 같은 크기다.
- 정지: 16~18번의 눈 감기는 8칸 순환에 넣으면 1초마다 깜빡이므로 뺐다.
- 공 접촉: 공용 애니메이션 계약상 5번째 칸(인덱스 4)이 접촉 순간이라 불꽃 폭발 프레임 14번을 그 자리에 두었다.
- 화염구 시전: 게임은 화염구를 먼저 쏘고 그 뒤 0.42초 동안 시전 포즈를 보여 준다. 그래서 두 손을 내민 순간부터 시작하게 했다.
- 돌진: 흙먼지가 칸 끝에 닿는 프레임(오른쪽 16·20, 왼쪽 6)은 쓰지 않았다.
- 방향 전환: 16번은 회색 연기 덩어리가 끼어 있어 뺐다.

탈락 take(`raw/<이름>_contact.png` 32칸 축소판만 보존, 원본 시트는 AutoSprite 캐릭터에서 다시 받을 수 있음): `walk_right`·`walk_left`·`march_a`·`march_c_loop`(오른쪽/왼쪽 3/4로 돌아감), `idle`·`idle_frontal`(3/4로 돌아감), `swat`(실제 공과 겹치는 축구공 같은 공을 그림), `hurl`(불꽃이 옆으로 날아가 아래로 떨어지는 화염구와 방향이 다름), `dash_left`(왼쪽을 요청했는데 오른쪽으로 돌진). 채택한 7개 take는 원본 시트와 atlas를 `raw/`에 두어 도구가 같은 바이트로 다시 만든다.

`godot/tools/prepare_stage5_hongryun_lively_sprites.py`가 `raw/`에서 시트 7장을 다시 만든다. 셀은 AutoSprite가 둔 자리 그대로 쓰고(프레임마다 다시 가운데 맞추지 않음), 칸 가장자리 18px 안쪽만 부드럽게 투명해지게 해서 불티가 칸 경계에서 잘려 보이지 않게 했다. 결과는 `hongryun_lively_runtime_manifest_v1.json`(해시·알파 경계), `hongryun_lively_motion_contact_v1.png`(전체 56칸)에 있다.

## 런타임 (`stage5_hongryun_boss_actor_renderer.gd`)

- 모든 포즈를 같은 배율(512px 칸 → 140px)과 같은 발 위치(칸 좌표 256,433)로 그린다. 포즈가 바뀌어도 몸 크기가 튀지 않고, 뛰어오르는 프레임은 실제로 떠 보인다. 걷는 몸 높이는 이전과 같은 약 97px이다.
- 발 위치는 이전 시트보다 5px 낮다. 걸을 때 머리가 가장 높이 올라가는 프레임에서도 쌍머리가 위쪽 점수판에 가리지 않는다(1920x1080 실창 확인).
- 좌우 반전을 하지 않는다. 불꽃은 늘 같은 손에 있다. 돌진만 좌우 전용 시트를 쓴다.
- 이동 방향이 0.08초 이상 바뀌면 0.44초 회전(불꽃 띠가 몸을 감는 한 바퀴)을 보여 준다. 돌진·시전·공 접촉 중에 바뀐 방향은 회전 없이 조용히 바꾸고, 회전 도중 돌진이 시작되면 회전을 취소한다.
- 멈추면 걷기 첫 칸에 멈춰 있지 않고 숨쉬기 정지 모션을 돈다.
- 돌진은 공용 `boss_dash_frame`(0~3단계, 앞쪽 4칸만 씀) 대신 `boss_dash_progress`로 8칸 전부를 쓴다.
- 우선순위: 돌진 > 화염구 시전 > 공 접촉 > 방향 전환 > 걷기 > 정지.

## 검증

- 가져오기: 7장 모두 열린 에디터가 BPTC/ASTC 압축, mipmap 없이 가져옴(창 포커스 없이 WM_ACTIVATEAPP 넛지).
- `stage5_hongryun_visual_shell_smoke` 통과. 새로 넣은 검사: 정지 모션, 왼쪽 돌진 시트·진행도, 모든 포즈 같은 배율·같은 칸, 방향 전환 회전, 너무 짧은 반전은 회전하지 않음, 돌진에 가려진 반전과 돌진이 끊은 회전은 나중에 회전이 나오지 않음.
- 반증: 규칙을 하나씩 끈 렌더러 사본 6개(회전 없음, 정지 대신 걷기 첫 칸, 진행도 무시, 돌진 시트 하나, 돌진 중 반전 대기, 돌진이 회전을 못 끊음)가 모두 RED, 원본은 0건.
- 관련 스모크 7종(피격 섬광, 라운드 경계, 잔여 정리, 스크립트 종료, 전환 프리웜, 효과 스프라이트 문맥, 부트 프리웜) 통과. 수정한 스크립트 3개 경고 검사, 헤드리스 로드, `git diff --check` 통과.
- 실창: Vulkan(mobile) 1920x1080에서 실제 F5 진입 후 정지·걷기 4칸·방향 전환·공 접촉 3칸·시전 3칸·좌우 돌진·돌진 뒤 정지를 캡처했다(`hongryun_lively_vulkan_pose_board_v2.png`, 전체 화면 `hongryun_lively_stage5_walk_1920x1080_vulkan.png`). 치명 로그 0건.

## 착지 범위와 되돌리기

사용자 수락("와 존나맘에든다 개잘만든다", 2026-09-26) 뒤 전투 시트 레인만 착지했다: 새 시트 7장과 `.import`, 렌더러, `battle_boss_sprite_paths.gd`의 5층 전투 경로 5줄, `battle_resources.gd`의 5층 hit 전환 프리웜 2곳, 스모크의 홍련 부분, 이 폴더와 준비 도구.

작업 트리에 남은 것(이번 착지에 넣지 않음): 결과 화면 승리·패배 시트 경로(앞선 조선풍 v1, 미추적 PNG), 앞선 조선풍 시트 PNG들(더 이상 전투에서 쓰지 않음), 같은 파일에 섞인 다른 레인 변경(3층 연묘 경로, 5층 수채 바닥 계약, 결과 정산 프리웜 등).

- 이전 조선풍 렌더러(작업 트리 전용이던 버전): `rollback/stage5_hongryun_boss_actor_renderer.joseon_front_pixel_wip.gd.txt`(HEAD 대비 49줄 차이, 원래 diff 통계와 일치)
- 착지 전 HEAD 렌더러: `rollback/stage5_hongryun_boss_actor_renderer.HEAD.gd.txt`

## 풀컬러 재포장 (2026-09-27, 사용자 수락·착지)

감사 전달 사항(`D:/tmp/art_audit_20260927/boss_sheet_directive_20260927.md`)에 따라, 착지분(b7835061e)의 시트가 AutoSprite 기본 32프레임 내보내기(P 모드, 칸당 225~256색 팔레트, 디더 점무늬)에서 뽑혔던 것을 풀컬러로 다시 포장했다.

- 같은 영상을 `regenerate_spritesheet`(MAX, 압축 없음, 0크레딧)로 다시 받았다(`raw_native/`, 칸당 512px, 56프레임, RGBA).
- 착지분의 프레임 선택을 native 프레임에 이미지로 맞췄다. 56개 선택 모두 32프레임 번호 i → native round(i x 55/31)과 일치했고(일치 차이 최대 0.0012, 다음 후보와 분명히 구분), 알파 경계는 0~1px 차이, 마스크 겹침 99.8% 이상이다. 모션·프레임 선택·발 앵커(256,433)·배율(512→140px)은 바꾸지 않았다.
- 결과: `godot/assets/sprites/stage5/stage5_hongryun_boss_{walk,idle,hit,attack,dash_right,dash_left,turn}_lively_v2_4x2.png`(칸당 28,698~56,278색, 착지분 v1은 225~548색). 도구 `godot/tools/prepare_stage5_hongryun_lively_sprites.py`는 이제 `raw_native/`만 읽고 색 게이트(`boss_sheet_color_gate.py`)를 통과해야 쓴다. P 원본을 가리키면 거부하고, 착지분 v1 시트는 게이트에서 8칸 모두 실패한다.
- 전후 비교: `hongryun_fullcolor_before_after_board_v1.png`. 실제 F5 진입 1920x1080 Vulkan에서 같은 포즈를 v1·v2로 찍었다(v2는 런타임에만 바꿔 끼움). 얼굴 확대에서는 v1의 디더 점무늬가 분명히 사라지고, 실제 게임 크기에서는 보스 영역 픽셀의 6~13%가 바뀌는 작은 정리 수준이다.
- 수락(사용자 2026-09-27 "홍련은 풀컬러 v2로 바꿔 커밋"): 렌더러·`battle_boss_sprite_paths.gd`·스모크의 경로를 v2로 바꾸고 v1 시트 7장은 지웠다. 실제 F5 진입 Vulkan 1920x1080 캡처에서 7포즈 모두 v2 경로로 그려지는 것을 확인했다.
- `raw_native/`(약 55MB)는 올리지 않았다. 역할별 AutoSprite 시트 ID와 native 프레임 번호가 `hongryun_lively_runtime_manifest_v2.json`에 있으니 `regenerate_spritesheet`(frameSize 512, maxFrames 0, compression "none")로 다시 받으면 도구를 그대로 돌릴 수 있다.
