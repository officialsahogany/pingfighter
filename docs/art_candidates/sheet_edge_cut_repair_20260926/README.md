# 시트 원본 프레임 잘림 복구 (2026-09-26)

사용자 요청: "세린이 대쉬할때 모션중에 보라색 먼지자국같은이펙트가 발생하는데 이게 사각형 박스안에 잘려보이는느낌이있어,
이번에 만든 스테이지6 (바위로된 보스) 도 그렇고 이런 문제가있던데 이걸 해결해주고 앞으로 시트제작시 이런 잘림현상이
나타나지않게해줘"

## 원인

- AutoSprite 는 동작을 512px 고정 영상 프레임 안에 그린다. 먼지, 파편, 빛줄기, 속도선, 머리채가 프레임 밖으로 나가면
  그 선에서 곧게 잘린다.
- 포장 스크립트는 프레임 전체를 고정 변환 하나로 셀 안에 놓는다. 그래서 잘린 선이 셀 안쪽의 고정 위치에 곧은 세로선으로
  남는다(세린 오른쪽 계열 x=23/137, 왼쪽 계열 x=25/135, 돌무지 장군 x=10/372).
- 포장 스크립트의 검사(`edge=0`, `edge_touch_frames: []`, 셀 모서리 알파)는 셀 테두리만 보므로 이 결함을 그대로
  통과시켰다(공허 통과).
- 원본 프레임 실측: 세린 활주 홀드 원본은 오른쪽 끝 접촉이 28~57줄, 활주 복귀는 36~135줄이었다. 돌무지 장군 대시·공격
  원본은 좌우 접촉이 최대 129줄이었다.

## 복구한 시트 15장

| 시트 | 잘린 것 | 바뀐 칸 | 원본 프레임 끝선 |
|---|---|---|---|
| 세린 활주 왼쪽 `serin_rear_dash_slide_left_p2p_v1` | 먼지 줄기 끝 | 4, 6, 7 | 오른쪽 135 |
| 세린 활주 오른쪽 `serin_rear_dash_slide_right_p2p_v1` | 머리채 끝 | 2, 4, 5, 6 | 왼쪽 23 |
| 세린 활주 복귀 왼쪽 `serin_rear_dash_recover_left_p2p_v1` | 먼지 더미 | 1~6 | 오른쪽 135 |
| 세린 날아차기 오른쪽 `serin_rear_flying_kick_right_p2p_v1` | 머리채 끝 | 4~7 | 왼쪽 23 |
| 세린 던지기 `serin_rear_throw_p2p_v1` | 머리채 끝 | 2, 3 | 왼쪽 23 |
| 세린 방패차기 왼쪽 `serin_rear_attack_left_kick_p2p_v2` | 머리채 끝 | 7~12 | 오른쪽 135 |
| 호란 활주 복귀 오른쪽 `horan_rear_dash_recover_right_p2p_v1` | 먼지 | 1~5 | 왼쪽 24 |
| 한미량 활주 복귀 왼쪽 `hanmiryang_rear_cloud_dash_recover_left_p2p_v1` | 구름 조각 | 3, 4 | 오른쪽 131 |
| 한미량 활주 복귀 오른쪽 `hanmiryang_rear_cloud_dash_recover_right_p2p_v1` | 구름 꼬리 | 1~5 | 왼쪽 26 |
| 대장장이 슬라이딩 태클 오른쪽 `blacksmith_dash_slide_tackle_rear_right_hold_v4` | 먼지 구름 | 2, 3, 5, 6 | 왼쪽 4 |
| 대장장이 슬라이딩 태클 왼쪽(거울) | 먼지 구름 | 2, 3, 5, 6 | 오른쪽 155 |
| 돌무지 장군 대시 `dolmuji_dash_autosprite_v1` | 좌우 먼지 구름 | 3, 4, 5 | 10 / 372 |
| 돌무지 장군 공격 `dolmuji_attack_autosprite_v1` | 먼지 구름, 파편 | 4, 5 | 10 / 372 |
| 돌무지 장군 승리 `dolmuji_victory_autosprite_v1` | 빛줄기(좌우·셀 위쪽) | 2 | 10 / 372 / 셀 위 |
| 묵선 공격 `mukseon_attack_autosprite_v1` | 날아가는 창 | 5 | 오른쪽 369 |

정확한 끝선·방향·칸은 `repair_jobs.json`, 전후 sha256 은 각 매니페스트의 `edge_cut_repair_20260926` 블록에 있다.

## 방식

- `tools/sprite_sheet_edge_cuts.py repair` 로 원본 프레임 끝선에 닿은 효과와 머리카락만, 선 쪽으로 좁은 물결 페이드를 건다.
  폭은 잘린 길이에 비례해 160칸 10~16px, 384칸 23~38px 이다. 띠 밖 픽셀은 원본과 바이트가 같다(바뀐 픽셀의 선으로부터
  최대 거리 160칸 17px, 384칸 39px).
- 시험 후 버린 방식: 넓은 선형 페이드(밝은 먼지가 어두운 배경에서 회색 안개가 됨), 노이즈 문턱 깎기(구멍 뚫린 얼룩),
  흐림 문턱 둥글리기(먼지가 통째로 사라지고 가까운 몸 윤곽까지 번짐).
- 1차 적용에서 알파 8 미만 정리를 셀 전체에 걸었더니, 띠 밖 희미한 픽셀이 지워져 플레이어 벽 기준 여백(알파>0 실측)이
  바뀌었다. 되돌린 뒤 정리를 실제로 곱해진 픽셀에만 걸었다. 최종 여백 변화는 대장장이 슬라이딩 태클 두 장뿐이다(먼지가
  셀 경계 1px까지 번지던 희미한 픽셀이 사라져 벽 쪽 여백 1px에서 4px).
- 보스 시트는 VRAM 압축(BPTC/ASTC 고품질)이다. BPTC 디코드 평균 오차는 1.6~1.8 이고, 풀어낸 대시 #4 칸에서도 페이드가
  그대로 남는다(`dolmuji_dash4_bptc_decoded_before_after.png`).
- 에디터가 열려 있어 본 트리에서는 헤드리스 임포트를 하지 않았다. 스크래치 프로젝트에서 임포트하고 캐시(.ctex/.md5)를
  먼저, PNG를 마지막에 넣었다. .import 사이드카는 바뀌지 않았다.

## 손대지 않은 몸·소품 잘림 (재생성 후보)

페이드로 풀면 몸이나 무기가 투명해지므로 이번 복구에서 뺐다. 고치려면 여백을 더 둔 원화로 해당 동작을 AutoSprite 에서
다시 만들어야 한다.

- 호란 활주 복귀 왼쪽 #1~#3: 머리 뭉치와 몸 왼쪽이 원본 프레임 밖(왼쪽 24)
- 세린 올려차기 왼쪽 #5: 차는 다리(왼쪽 25)
- 세린 활주 오른쪽 #5: 뻗은 발끝(오른쪽 137)
- 세린 발차기·칼 던지기: 단검 끝 3~4줄, 발차기 칸의 머리 윗부분(원본 프레임 위쪽 끝)
- 한미량 방패 공격 #5, #10, #11 의 철퇴 머리와 방패, 활주 복귀 오른쪽 철퇴(오른쪽 132), 복귀 왼쪽 #2 방패
- 우두옥졸 승리 #2: 창끝이 셀 위쪽 경계에서 잘림

## 검증

- 집중 스모크 7종 PASS: `viper_player_sprite_port_smoke`, `smasher_cloud_promotion_smoke`,
  `blacksmith_player_sprite_port_smoke`, `player_sprite_wall_slide_smoke`, `commando_resource_sprite_smoke`,
  `stage6_visual_shell_prewarm_smoke`, `stage7_akamu_sprite_runtime_smoke`
- 반증: 편집 전 세린 매니페스트로 되돌리면 `viper_player_sprite_port_smoke` 가 복구한 여섯 장에서 `approved bytes` 로 RED
- 헤드리스 로드 검사, 경고 스캔(`player_sprite_body_insets.gd`), `git diff --check` 통과
- Vulkan 실창 760x750: `run_serin_painted_windowed_qa.ps1` 21캡처 통과, 활주 홀드 칸에서 먼지 끝이 곧은 선 없이
  사라지는 것을 확인(`vulkan_760x750_serin_dash_after.png`)

## 재발 방지

- `.claude/skills/sprite-generation/SKILL.md` §2.3.4: 효과가 많은 동작은 원화를 프레임의 약 60% 이하로 두고, 포장 전에
  `tools/sprite_sheet_edge_cuts.py native 512` 원본 프레임 게이트를 통과해야 한다. 매니페스트에 프레임 배치를 기록하고,
  몸·소품 잘림은 재생성, 효과·머리카락 잘림만 기록과 함께 복구한다.
- `.claude/skills/sprite-generation/checklists.md` §0.2 게이트 표, `prompts/dash.md` 의 프레임 안 효과 조항.
