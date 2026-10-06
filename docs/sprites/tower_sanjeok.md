# 탑 산적 스프라이트 계약 (조우 `sanjeok`, 호환 1층 `podo`)

탑 이벤트 조우 "산적"(방망이 산적)의 전투 시트 런타임 계약이다. 보스 기준은 `docs/art/art_direction.md` 의 "보스 캐릭터 기준"과 `docs/sprites/boss_sprite_runtime_contract.md` 의 "High-Frame Boss Standard" 이고, 생성·누끼 규칙은 `.claude/skills/sprite-generation/SKILL.md` 를 따른다. 게임플레이는 1층 `podo` 변형 그대로이고 `sanjeok`·`podo`·`sanjeok_*` 키는 호환 식별자라 이름을 바꾸지 않는다.

- 렌더러: `godot/scripts/tower_ascent/tower_sanjeok_highframe_renderer.gd` (1층 보스 렌더러 `stage1_boss_actor_renderer.gd` 가 `boss_sprite_identity == "sanjeok"` 일 때 넘긴다)
- 경로·프리웜 사양: `godot/scripts/tower_ascent/tower_sanjeok_combat_art.gd`
- 포장 도구: `godot/tools/prepare_tower_sanjeok_highframe_sprites.py` (색 게이트 `godot/tools/boss_sheet_color_gate.py`)
- 기록부: `docs/art_candidates/sanjeok_chibi_highframe_20261006/sanjeok_chibi_highframe_runtime_manifest_v1.json`, 전 칸 보드 `sanjeok_chibi_highframe_motion_contact_v1.png`
- 스모크: `godot/tests/tower_sanjeok_highframe_sprite_smoke.gd`, `godot/tests/tower_sanjeok_combat_art_smoke.gd`
- 실창 QA: `godot/tools/run_tower_sanjeok_sprite_visual_qa.ps1` (전 칸·실제 1층 보스 렌더러), `godot/tools/run_tower_scripted_event_visual_qa.ps1 -EncounterCombat` (실제 조우 전투)

## 시트 (찡그린 투박이 치비 고프레임 v1, 2026-10-06)

2026-09-27 칠한 산적 시트(포도대장 자리에 별칭으로 얹은 7장, 8~16칸)를 보스 기준에 맞춰 다시 만들었다. 사용자 "수염난 투박한 치비로 가야지" 뒤 게이트 A 에서 "B 찡그린 투박이"를 골랐다: 굵게 맺힌 눈썹, 가늘게 뜬 눈, 덥수룩한 검은 수염 속 뚱한 입, 검은 상투, 호랑이 가죽 망토, 먹빛 한복, 새끼줄 허리띠, 각반, 짚신, 오른 어깨에 멘 새끼줄 감은 큰 나무 방망이. 모든 시트는 `godot/assets/sprites/tower/combat/sanjeok/` 에 있고 BPTC VRAM, 밉맵 없음이다. 칸은 AutoSprite 768px 카메라를 320px 로 줄인 것이다.

| 키 | 파일 | 격자 (열, 행, 칸) | 재생 |
| --- | --- | --- | --- |
| `idle` | `sanjeok_idle_chibi_hf_v1_5x7.png` | 5, 7, 35 | 1.67초 반복 (무거운 숨 한 번) |
| `walk` | `sanjeok_walk_chibi_hf_v1_4x6.png` | 4, 6, 24 | 1.0초 반복 (두 걸음 팔자걸음, 좌우 공용 정면 걸음) |
| `hit` (공 받아치기) | `sanjeok_hit_chibi_hf_v1_4x5.png` | 4, 5, 20 | 공유 공 접촉 진행도 (방망이를 어깨에서 내려 앞을 낮게 후려치고 다시 멤) |
| `club_ready` | `sanjeok_club_ready_chibi_hf_v1_3x4.png` | 3, 4, 12 | 방망이강타 준비(공이 30프레임 안) 0.5초 한 번 (방망이를 들고 타격 자세로 주저앉음) |
| `club_charge` | `sanjeok_club_charge_chibi_hf_v1_5x8.png` | 5, 8, 39 | 공을 잡고 응축하는 0.7~2초 동안 1.71초 반복 (젖힌 방망이를 부들부들 버팀) |
| `club_swing` | `sanjeok_club_swing_chibi_hf_v1_4x5.png` | 4, 5, 19 | 마지막 0.1초 휘두름 진행도(0~3칸) + 맞힌 칸(4칸, 히트스톱 동안 멈춤) + 회복 0.5초(4~18칸, 방망이를 다시 어깨에) |
| `bomb_throw` | `sanjeok_bomb_throw_chibi_hf_v1_4x6.png` | 4, 6, 23 | 화약탄 준비 0.6초(0~12칸, 빈 손이 머리 옆으로 올라가 젖힘) + 던지기 24프레임(13칸부터 팔을 앞아래로 내리꽂고 돌아옴) |
| `dash_left` | `sanjeok_dash_left_chibi_hf_v1_4x5.png` | 4, 5, 20 | 돌진 진행도 (기울기 5 / 왼쪽으로 미끄러진 웅크림 11 / 일어서기 4) |
| `dash_right` | `sanjeok_dash_right_chibi_hf_v1_5x7.png` | 5, 7, 34 | 돌진 진행도 (기울기 7 / 흙먼지 웅크림 21 / 일어서기 6) |
| `turn` | `sanjeok_turn_chibi_hf_v1_3x5.png` | 3, 5, 15 | 0.08초 유지 뒤 0.44초 한 바퀴(호랑이 망토가 펄럭임) |
| `stun` | `sanjeok_stun_chibi_hf_v1_5x8.png` | 5, 8, 37 | 1.54초 반복 (X자 눈, 벌린 입, 방망이를 질질 끌며 휘청) |
| `victory` | `sanjeok_victory_chibi_hf_v1_5x7.png` | 5, 7, 33 | 점수 땀: 1.44초 한 번 (두 번 으쓱 뛰고 방망이를 머리 위로 치켜들며 호탕한 웃음) |
| `victory_loop` | `sanjeok_victory_loop_chibi_hf_v1_5x9.png` | 5, 9, 45 | 이어서 2.04초 반복 (방망이를 흔들며 껄껄 웃음) |
| `defeat` | `sanjeok_defeat_chibi_hf_v1_5x8.png` | 5, 8, 37 | 점수 잃음: 1.44초 한 번, 선 채로 (이를 악물고 방망이를 곧추세우며 발을 구르고 다시 멤) |
| `defeat_slump` | `sanjeok_defeat_slump_chibi_hf_v1_4x6.png` | 4, 6, 24 | 판 짐(전리품 단계) 1.8초 뒤 0.8초 털썩 책상다리로 주저앉음 |
| `defeat_loop` | `sanjeok_defeat_loop_chibi_hf_v1_6x6.png` | 6, 6, 36 | 이어서 1.79초 반복 (팔짱 끼고 방망이를 무릎에 얹은 채 눈물 고인 채 삐침) |

격자는 렌더러 `MOTION_GRIDS` 와 기록부에 선언하고 텍스처 크기에서 추론하지 않는다(파일 이름의 열x행도 같다). 칸은 왼쪽에서 오른쪽, 위에서 아래 순서이고 마지막 줄 뒤쪽은 비어 있을 수 있다. 전투 시트 16장은 453칸, BPTC 약 45.4MiB 다(옛 7장은 1024² 한 장과 768² 여섯 장, 임포트하지 않은 사양이라 비압축이면 약 18MiB). 결과 반응도 전투 중에 쓰니 16장 모두 단계 진입에서 임포트된 텍스처로 읽되, 산적 조우 전투에서만 읽는다(아래 그리기 계약 마지막 줄).

## 원본

- AutoSprite 캐릭터 `cmuw515900004rmypwa295r3m`(게이트 A B안 누끼를 1024 흰 바탕, 키 655px, 가로 중앙 512, 발 y 859 로 올림). 정면 한발 기준 자세 "Front Step" `cmuw52138000lb3o9z7c1ud2v` 에서 중립 모션이 출발한다. AutoSprite 카메라에서 기준 자세 발선은 647, 짚신 가운데는 361 이다.
- 핵심 자세(각 3크레딧): 타격 자세 "Batting Stance" `cmuw547e9000j8gqr7qkh7app`, 스턴 "Dizzy X Stun" `cmuw51yyk0008b3o9luk04cyp`, 승리 "Victory Roar Laugh" `cmuw51zoz000cb3o9rjq9fo86`, 패배 "Defeat Sulk" `cmuw51zvp000grmypie39eg2x`.
- 모션은 turbo `first_frame` + `raw_prompt`, 반복 모션은 같은 자세를 첫·끝 프레임으로 준다. 중립 모션 지시문은 "Keep the scowling bearded face with heavy brows, the single huge wooden club and bold ink outlines", 표정 모션은 "Keep the rugged chibi style, the beard ...".
- 프레임은 `regenerate_spritesheet`·`regenerate_single_spritesheet`(frameSize MAX, maxFrames MAX, compression none, **removeBg ultra**)로 받은 native 768px 56프레임 RGBA 에서만 고른다.
  - 화약탄 첫 take 는 진짜 공이 카메라로 날아와 화면을 덮었다 → 빈 손으로 던지는 시늉 `bomb_throw_v2`. 그래도 18~19 에 붉은 공이 비치고 24~28 에 끊긴 호 자국이 있어 뺐다. 손에 든 폭탄은 게임이 그린다(아래).
  - 왼쪽 돌진 첫 두 take 는 카메라 쪽으로 달려와 몸이 17~35% 커졌다 → "side-scrolling camera ... same size and distance" 로 다시 받은 `dash_left_v3`.
  - 타격 자세 핵심 자세는 카메라에서 발선이 23px 낮게(647 대 670) 잡혔다(머리 폭·눈 간격은 4% 안). 그 자세를 쓰는 준비·응축·휘두름은 도구가 기준 발선으로 올린다.
  - 휘두름의 전속 호(12~13, 15~17)와 모션 블러가 낀 낮은 쓸기(14)는 방망이가 카메라 끝에 닿아 뺐다. 그래서 맞힌 칸은 몸을 비튼 휘두른 뒤 자세(18)다.
- take 별 재내보내기 시트 id, 원본 영상 id, native 프레임 번호는 기록부 `takes`·`sheets[*].segments` 에 있다. `raw_native/` 는 올리지 않으니 같은 설정으로 다시 받아 `--raw` 로 도구를 돌린다.
- 모델이 같은 프레임을 두 번 낸 자리(직전에 남긴 프레임과 평균 RGBA 차 1.0 미만)는 뺀다. 고른 453개 원본 프레임은 저장소 잘림 게이트의 바깥 2px 알파 0 검사(`tools/sprite_sheet_edge_cuts.py` 의 `EDGE_BAND`)를 모두 통과한다.
- 크레딧: 기준·핵심 자세 15, 모션 16x5, 재촬영 3x5 = 110.

## 그리기 계약

- `TowerSanjeokCombatArt.apply` 는 조우 `sanjeok`·1층·`podo` 이고 `sanjeok_idle_sheet` 가 상주할 때만 `boss_sprite_identity = "sanjeok"` 을 세운다. 몸 사각형 152x152 x 축소 배율, 시각 중심 오프셋 30 은 그대로라 기합 게이지·상태 표시·승리 하이라이트가 이 값을 쓴다. 공유 칸 중 걷기(`boss_sprite_sheet`, `boss_walk_left/right_sheet`)만 고프레임 걷기 시트로 바꾸고 나머지는 포도대장 시트로 두어, 옛 3x3/4x4 계약으로 고프레임 시트를 자르는 읽기가 없다.
- 1층 보스 렌더러는 정체성이 `sanjeok` 이면 포도대장 분기보다 먼저 `_select_sanjeok_sheet` 로 넘기고, 선택의 `anchor == "sanjeok"` 이면 `sanjeok_highframe_renderer.place()` 로 칸·몸 사각형·스턴 별 중심을 받는다(달지 앵커 상수는 쓰지 않는다).
- 모든 칸을 한 배율(320px 칸 → 145 캔버스 px)과 한 발 앵커(칸 좌표 150.417, 269.583 = 카메라 361, 647)로 그린다. 앵커는 시각 중심 아래 0.348 x 152 = 52.9px, 옛 시트의 발선이자 방망이강타 기합 게이지(`TowerSanjeokClubFxHost.GAUGE_FEET_Y_RATIO`)가 매달리는 선이다. 기준 자세 몸 키(상투·방망이 끝에서 발바닥까지 칸 209px)는 약 94.7px(보스 기준 86~96px, 옛 시트 97~102px)다. 보스 축소는 칸 크기와 발 거리를 함께 줄인다.
- 몸 사각형 100x112(발 위 100px), 스턴 별은 발 위 104px(머리 위). 칸별 알파 상자 재정렬을 하지 않는다. 좌우 반전을 하지 않는다(걷기는 정면 한 장, 돌진만 좌우 전용).
- 화약탄: 준비 동안 폭탄 FX 호스트가 `TowerSanjeokHighframeRenderer.bomb_hand_point(context)` 로 현재 준비 칸의 주먹(`BOMB_HAND_POINTS`, 칸마다 실측)에 폭탄을 그린다. 던지는 순간 날아가는 폭탄의 출발점은 상태의 `RELEASE_HAND_OFFSET`(패들 중심 +23, 히트박스 중심 -4 = 마지막 준비 칸의 젖힌 주먹)이다. 옛 출발점(중심 왼쪽 26px)은 옛 시트의 손이었다.
- 텍스처는 단계 진입(`battle_resources` 의 산적 사양, `prefer_imported`)이 상주시키고 렌더러는 경로로 찾기만 한다(그리기 중 읽기 없음). 렌더러의 `prewarm_assets_step` 은 테스트·QA 용으로 한 단계에 한 장 읽고, 선언 격자와 크기가 다르면 `push_error` 한다.
- 조우 전용 읽기(사용자 2026-10-06 "산적 조우 때만 읽게 분리"): 산적 조우는 1층 `podo` 그대로라 산적 사양이 포도대장 사양에 실려 있다. 부트 프리웜 컨트롤러가 셸 캐시의 탑 흐름에서 지금 이벤트 조우를 읽어 문맥에 `event_encounter_known`·`event_encounter_id` 를 넣고(흐름을 만들지 않는다), `battle_resources` 는 조우를 알고 그것이 산적이 아니면 변형을 `podo_without_sanjeok` 으로 바꿔 산적 시트 16장·기합 광 텍스처·결과 반응을 뺀다. 표지가 없는 문맥(결과 프리웜 등)은 마지막 진입 표지를 쓰고, 단계 종료(`_clear_boss_textures`)가 표지를 지운다. 조우를 모르는 문맥은 예전처럼 읽어서 산적 전투가 그림을 잃지 않는다. 보통 1층 포도대장 전투는 옛 7장(2.3MiB)도 더는 읽지 않는다.
- 진입 예산 보정(사용자 2026-10-07 "진행하자"): 탑 흐름은 부트 프리웜 단계 뒤에야 만들어진다. 그래서 새 판 첫 전투는 표지가 늘 "모름"이었고, 1층 첫 보스가 포도대장이면 산적 그림 약 54MiB를 읽었다(고프레임 시트 45MiB, 목책 4.5MiB, 스킬 카드 3.8MiB). 고정 시드 진입 예산 측정으로 확인했다.
  - 부트 컨트롤러는 흐름이 캐시에 없을 때, 캐릭터 선택이 건 새 판 시작 요청이 남아 있으면 "조우 없음"으로 표시한다(`peek_tower_start_card_entry_request`). 이 요청은 이어하기가 먼저 소비하고, 시작 카드는 부트가 끝난 뒤에 소비한다. 새 판 첫 전투는 1층 관문 보스라 이벤트 조우가 아니다.
  - 탑 전환(`battle_scene_match_event_driver._reload_battle_textures`)은 다음 전투의 조우를 표지로 넘긴다. 산적 이벤트는 `encounter_id` 가 `sanjeok` 이고, 보통 칸은 빈 값이다. 앞 전투 표지를 이어 쓰면 보통 포도대장 뒤에 오는 산적 전투가 시트를 잃는다. 사양은 표지로 정해지고 비우기 작업은 그 뒤에 돌기 때문이다.
  - 목책 배경(`SanjeokMapArt`)도 산적 조우일 때만 싣는다. 그리는 쪽(`apply`·`selected`·`draw_outer`)이 산적 조우에서만 쓴다.
  - 스킬 카드 2장은 1층 런타임 프리웜(`tower_sanjeok_skill_hud_renderer`)이 계속 싣는다.

## 선택 우선순위와 시계

패배 > 승리 > 스턴 > 방망이강타 > 화약탄 > 돌진 > 공 받아치기 > 회전 > 걷기 > 정지.

- 결과: `boss_result_elapsed` 가 있으면 그것, 없으면 결과가 바뀔 때 0부터 재는 렌더러 시계. 점수를 따면 1.44초 반응 뒤 웃음 반복, 점수를 잃으면 선 채로 끝나고, 판을 진 전리품 단계만 `SCOREBOARD_TOTAL_DURATION + 0.05` 뒤 주저앉아 삐친다.
- 스턴: `active_item_boss_stun_active`·`status_boss_stun_active`·`ragnarok_hammer_boss_stun_active`·전기 스턴·`boss_whip_post_stun_active` 중 하나(옛 포도대장 분기는 앞의 하나와 휘두름 뒤 스턴만 봤다).
- 방망이강타(`tower_sanjeok_combat_state.gd`): 준비 `sanjeok_club_preparing` 동안 렌더러 시계(`CLUB_READY_SEC` = `PREPARE_LEAD_FRAMES` 30 / 60), 잡은 동안 `sanjeok_club_holding` 응축 반복, 마지막 0.1초 `sanjeok_club_swing_progress`, 놓은 뒤 `sanjeok_club_recovery_progress`(0.5초; 히트스톱 동안 효과 경로가 멈춰 맞힌 칸이 머문다). 공유 `boss_hit_*` 덮어쓰기는 옛 씰과 그대로다.
- 화약탄(`tower_sanjeok_bomb_state.gd`): `sanjeok_bomb_windup.progress`(0.6초)와 던진 뒤 `sanjeok_bomb_throw_progress`(`THROW_POSE_FRAMES` 24).
- 돌진: `boss_dash_progress` 로 기울기 → 웅크림 → 일어서기. 방향은 `boss_dash_direction` → 렌더러 facing. 방망이강타·화약탄 동안은 상태가 `boss_dash_active = false` 를 낸다.
- 공 받아치기: `boss_hit_progress` 가 있으면 그것, 없으면 공유 단계 번호 + 단계 안 렌더러 시계(8단계 x 0.075초).
- 회전: 이동 방향이 0.08초 넘게 바뀌면 0.44초 한 바퀴. 스턴·결과·돌진·공 받아치기·방망이강타·화약탄 중에 바뀐 방향은 회전 없이 조용히 바꾼다.
- 승리 하이라이트 재생: `victory_highlight_actor_resolver.gd` 의 산적 분기가 걷기를 선언 격자·같은 발선·같은 칸 크기로 다시 그린다(다른 자세는 공용 경로처럼 실루엣).

## 검증

- `tower_sanjeok_highframe_sprite_smoke`: 16개 경로·`.import`·선언 격자, 임포트된 BPTC(ImageTexture 아님), 단계 프리웜 한 장씩, 발선(게이지와 같은 선)·한 크기·축소, 몸 키 86~96px, 우선순위(스턴 원천 다섯), 실제 산적 상태로 방망이강타 준비·응축·휘두름·맞힌 칸·회복이 앞으로만, 실제 폭탄 상태로 준비·던지기 구간, 공 접촉·돌진 구간, 정지 반복·회전(유지·바쁜 동안 조용히), 결과 반응, 1층 보스 렌더러 위임(정체성 없으면 포도대장 격자, 실제 `_draw()` 안 그리기), 승리 하이라이트 걷기 칸·발선, 그리기 중 읽기 없음.
- `tower_sanjeok_combat_art_smoke`: 실제 단계 진입 프리웜 → 액터 컨텍스트 → 1층 보스 렌더러가 고프레임 자세를 고르는 길, 보통·모르는 조우는 포도대장 그대로, 축소, 결과 프리웜, 단계 종료 정리, 조우 전용 읽기(표지 없음·보통 포도대장·다른 조우·산적 조우 네 경우의 진입 사양, 결과 프리웜의 표지 재사용과 단계 종료 뒤 초기화, 부트 컨트롤러가 셸 캐시의 흐름에서 조우를 읽고 흐름이 없으면 모름으로 두는지), 목책의 조우 조건, 새 판 첫 전투 표지(시작 요청 있음·없음·흐름 우선), 실제 탑 전환 문맥(산적 이벤트·보통 칸·데모), 보통 진입 표지 뒤 산적 전환 문맥이 시트·목책을 다시 싣는지(표지 없는 옛 문맥은 못 싣는 대조). 반증: 새 판 표지·전환 표지·목책 조건을 되돌린 변형이 각각 RED.
- `feedback28_b7_sanjeok_bomb_windup_smoke`: 던지는 출발점이 젖힌 주먹(`RELEASE_HAND_OFFSET`).
- 실창: `run_tower_sanjeok_sprite_visual_qa.ps1`(16장 모든 칸, 실제 1층 보스 렌더러로 정지·응축·화약탄 준비(주먹 점 표시)·스턴, 텍스처 없을 때 반증), `run_tower_scripted_event_visual_qa.ps1 -EncounterCombat -SanjeokSkill -SanjeokBomb`(실제 조우 전투 그림·폭탄 손).

## 남은 것

- 이어하기 화면 포털은 `boss_victory_sheet`(포도대장 승리 시트)를 4x2 로 자른다. 산적 조우에서도 포도대장이 보이는 것은 옛날부터의 일이다.
