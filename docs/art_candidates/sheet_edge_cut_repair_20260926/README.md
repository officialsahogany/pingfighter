# 시트 원본 프레임 잘림 복구 (2026-09-26, 2차 2026-09-27)

사용자 요청: "세린이 대쉬할때 모션중에 보라색 먼지자국같은이펙트가 발생하는데 이게 사각형 박스안에 잘려보이는느낌이있어,
이번에 만든 스테이지6 (바위로된 보스) 도 그렇고 이런 문제가있던데 이걸 해결해주고 앞으로 시트제작시 이런 잘림현상이
나타나지않게해줘"

2차 계기(2026-09-27): 1차 적용 뒤 실게임 스크린샷(세린 활주 복귀 먼지 더미와 대시 잔상)과 함께 "어떤거같음".
본체와 잔상 모두 먼지 더미 오른쪽 끝이 여전히 흐린 세로 벽으로 보였다.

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

| 시트 | 잘린 것 | 바뀐 칸 | 원본 프레임 끝선 | 모양 |
|---|---|---|---|---|
| 세린 활주 왼쪽 `serin_rear_dash_slide_left_p2p_v1` | 먼지 줄기 끝 | 4, 6, 7 | 오른쪽 135 | taper |
| 세린 활주 오른쪽 `serin_rear_dash_slide_right_p2p_v1` | 머리채 끝 | 2, 4, 5, 6 | 왼쪽 23 | wave |
| 세린 활주 복귀 왼쪽 `serin_rear_dash_recover_left_p2p_v1` | 먼지 더미 | 1~6 | 오른쪽 135 | taper |
| 세린 날아차기 오른쪽 `serin_rear_flying_kick_right_p2p_v1` | 머리채 끝 | 4~7 | 왼쪽 23 | wave |
| 세린 던지기 `serin_rear_throw_p2p_v1` | 머리채 끝 | 2, 3 | 왼쪽 23 | wave |
| 세린 방패차기 왼쪽 `serin_rear_attack_left_kick_p2p_v2` | 머리채 끝 | 7~12 | 오른쪽 135 | wave |
| 호란 활주 복귀 오른쪽 `horan_rear_dash_recover_right_p2p_v1` | 먼지 | 1~5 | 왼쪽 24 | taper |
| 한미량 활주 복귀 왼쪽 `hanmiryang_rear_cloud_dash_recover_left_p2p_v1` | 구름 조각 | 3, 4 | 오른쪽 131 | taper |
| 한미량 활주 복귀 오른쪽 `hanmiryang_rear_cloud_dash_recover_right_p2p_v1` | 구름 꼬리 | 1~5 | 왼쪽 26 | taper |
| 대장장이 슬라이딩 태클 오른쪽 `blacksmith_dash_slide_tackle_rear_right_hold_v4` | 먼지 구름 | 2, 3, 5, 6 | 왼쪽 4 | taper |
| 대장장이 슬라이딩 태클 왼쪽(거울) | 먼지 구름 | 2, 3, 5, 6 | 오른쪽 155 | taper |
| 돌무지 장군 대시 `dolmuji_dash_autosprite_v1` (2026-10-05 칠한 치비 고프레임으로 바꾸며 지움) | 좌우 먼지 구름 | 3, 4, 5 | 10 / 372 | taper |
| 돌무지 장군 공격 `dolmuji_attack_autosprite_v1` (2026-10-05 칠한 치비 고프레임으로 바꾸며 지움) | 먼지 구름, 파편 | 4, 5 | 10 / 372 | taper |
| 돌무지 장군 승리 `dolmuji_victory_autosprite_v1` (2026-10-05 칠한 치비 고프레임으로 바꾸며 지움) | 빛줄기(좌우·셀 위쪽) | 2 | 10 / 372 / 셀 위 | wave |
| 묵선 공격 `mukseon_attack_autosprite_v1` (2026-10-05 칠한 치비 고프레임으로 바꾸며 지움) | 날아가는 창 | 5 | 오른쪽 369 | wave |

정확한 끝선·방향·칸·모양은 `repair_jobs.json`, 원본과 최종 sha256 은 각 매니페스트의 `edge_cut_repair_20260926`
블록에 있다. 입력은 항상 원본 AutoSprite 시트다(1차 결과 위에 덧대지 않았다).

## 방식

- `tools/sprite_sheet_edge_cuts.py repair --shape wave|taper` 는 원본 프레임 끝선에 닿은 효과와 머리카락만 선 쪽으로
  녹인다. 띠 밖 픽셀은 원본과 바이트가 같다.
- `wave`: 좁은 물결 페이드(160칸 10~16px, 384칸 23~38px). 머리채 끝, 빛줄기, 날아가는 창처럼 가는 것에 쓴다.
- `taper`: 먼지 더미·구름처럼 높이가 큰 덩어리. 녹는 깊이가 잘린 길이의 1.5배(최대 셀의 25%)이고, 땅에 붙은 잘림은
  위쪽으로 갈수록 깊어진다(바닥 60%, 꼭대기 100%). 덩어리가 끝에서 비스듬히 흩어지며 사라진다.
- 2차 판단 근거: 1차 `wave` 는 선에서 16px 안쪽만 녹여 원본 시트 확대에서는 괜찮았지만, 게임 배율(약 2배)에서 높이
  28줄짜리 먼지 더미 끝은 "흐린 세로 벽"으로 남았고 대시 잔상이 그 벽을 두 번 보여줬다
  (`serin_dash_recover_left_original_round1_round2.png`: 원본 | 1차 | 2차).
- 2차에서 시험 후 버린 모양: 종 모양(`bell`, 경사 끝이 뾰족한 산봉우리처럼 기하학적), 둥근 끝(`round`, 구름답지만 줄
  단위로 깎는 방식이라 가는 가로 부스러기와 틈이 남음). 1차에서 버린 방식: 넓은 선형 페이드(밝은 먼지가 어두운 배경에서
  회색 안개), 노이즈 문턱 깎기(구멍 얼룩), 흐림 문턱 둥글리기(먼지 소실·몸 윤곽 번짐).
- 녹이는 과정에서 떨어져 나온 작은 조각(띠 안에만 있는 셀 면적 0.08% 이하 덩어리, 알파 8 이상)은 지운다. 원래부터 따로
  있던 파편은 띠 밖 픽셀을 가지므로 남는다.
- 알파 8 미만 정리는 실제로 녹인 픽셀에만 건다(셀 전체에 걸면 띠 밖 희미한 픽셀이 지워져 알파>0 실측 벽 기준 여백이
  바뀐다). 최종 여백 변화: 대장장이 태클 벽 쪽 1px -> 7px, 호란 복귀 오른쪽·세린 던지기·한미량 복귀 오른쪽 +2px,
  세린 복귀 왼쪽 +1px. 모두 새 그림의 실측값이다.
- 보스 시트는 VRAM 압축(BPTC/ASTC 고품질)이다. BPTC 디코드 평균 오차는 1.6~1.8 이고 풀어낸 대시 #4 칸에서도 녹인
  끝이 그대로 남는다(`dolmuji_dash4_bptc_decoded_before_after.png`).
- 에디터가 열려 있어 본 트리에서는 헤드리스 임포트를 하지 않았다. 스크래치 프로젝트에서 임포트하고 캐시(.ctex/.md5)를
  먼저, PNG를 마지막에 넣었다. .import 사이드카는 바뀌지 않았다.

## 3차: 세린 좌우 활주 먼지 대칭 (2026-09-27)

사용자 질문: "근데 왜 왼쪽활주는 보라색 먼지더미가 생기고 오른쪽 활주는 보라색먼지더미가없어"

- 원인: 좌우 활주는 한쪽을 뒤집은 것이 아니라 AutoSprite 영상을 따로 만든 것이다. 두 기준 포즈(Slide Tackle
  Left/Right) 모두 먼지와 보라 속도선이 그려져 있었지만, 오른쪽 먼지는 옅은 회백색이라 흰 배경과 함께 배경 제거에서
  지워졌다. 원본 프레임(`seg_slide_R_hold`)부터 먼지가 없다. 왼쪽 먼지는 짙은 흰색과 보라 줄이라 남았다.
- "보라색"으로 보이는 이유: 활주 복귀 동안 게임이 캐릭터 전체를 어둡게 칠해서, 흰 먼지 더미도 보라빛으로 보인다.
- 처리(`dust_transplant.py`): 왼쪽 프레임의 먼지층(하반신 띠에서 가장 큰 밝은 덩어리, 몸은 복사하지 않음)을 좌우
  반전해 오른쪽 프레임의 몸 뒤에 깐다. 위치는 기준 프레임 하나의 하반신 윤곽이 가장 잘 겹치는 오프셋(활주 #7 기준
  dx=-5·dy=-3, 복귀 #0 기준 dx=-7·dy=-3)을 전 프레임에 고정으로 써서 먼지가 땅에 붙어 떨리지 않는다. 먼지 밖 픽셀은
  바이트가 같다.
- 대상: 활주 오른쪽 #3~#7(왼쪽 #3~#7에서), 활주 복귀 오른쪽 #0~#5(왼쪽 #0~#5에서). 매니페스트
  `dash_dust_parity_20260927` 블록에 원본·결과 sha256 과 오프셋을 기록했다.
- 벽 기준 여백: 먼지가 뒤로 뻗는 쪽 여백이 활주 오른쪽 23px -> 20px, 복귀 오른쪽 26px -> 19px 로 줄었다(먼지가 벽
  기둥 위로 그려지지 않게 하는 실측값).
- 검증: `viper_player_sprite_port_smoke`·`player_sprite_wall_slide_smoke` PASS, 헤드리스 로드·경고 스캔,
  Vulkan 실창에서 좌우 활주 홀드 모두 먼지 줄기 확인(`vulkan_760x750_serin_dash_dust_parity.png`), 비교판
  `serin_dash_right_dust_parity.png`(왼쪽 원본 칸 | 오른쪽 이전 | 오른쪽 먼지 추가).

## 손대지 않은 몸·소품 잘림 (재생성 후보)

녹이면 몸이나 무기가 투명해지므로 복구에서 뺐다. 고치려면 여백을 더 둔 원화로 해당 동작을 AutoSprite 에서 다시 만들어야
한다.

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
- 반증: 이전 세린 매니페스트로 되돌리면 `viper_player_sprite_port_smoke` 가 복구한 여섯 장에서 `approved bytes` 로
  RED(1차·2차 모두 확인)
- 헤드리스 로드 검사, 경고 스캔(`player_sprite_body_insets.gd`), `git diff --check` 통과
- Vulkan 실창 760x750: `run_serin_painted_windowed_qa.ps1` 21캡처 통과(`vulkan_760x750_serin_dash_after.png`)
- 비교판: `serin_dash_recover_left_original_round1_round2.png`, `serin_dash_slide_left_original_round1_round2.png`,
  `dolmuji_dash_original_round1_round2.png`, `dolmuji_attack_original_round1_round2.png`(모두 원본 | 1차 | 2차, 게임
  바닥색 위)

## 재발 방지

- `.claude/skills/sprite-generation/SKILL.md` §2.3.4: 효과가 많은 동작은 원화를 프레임의 약 60% 이하로 두고, 포장 전에
  `tools/sprite_sheet_edge_cuts.py native 512` 원본 프레임 게이트를 통과해야 한다. 매니페스트에 프레임 배치를 기록하고,
  몸·소품 잘림은 재생성, 효과·머리카락 잘림만 기록과 함께 복구하며, 복구 결과는 게임 배율·실제 배경·잔상까지 본다.
- `.claude/skills/sprite-generation/checklists.md` §0.2 게이트 표, `prompts/dash.md` 의 프레임 안 효과 조항.
