# 달지 고프레임 도트 1안 시트 (HF-D2, 2026-09-28)

지시문: `docs/boss_highframe_claude_directive_2026_09_27.md` §0 공통 계약. HF-D(칠한 치비, `docs/art_candidates/dalji_highframe_20260927/`)가 착지한 뒤, 시트만 도트 1안으로 바꾼 배치다.
사용자 요청(관제탑 전달, 2026-09-28): "달지 고프레임을 1안(현재 도트 달지 캐릭터 cmosppixk00388czerl48g9uq 와 게이트 A 때 만든 1안 정면 한발 자세)으로 다시 만들어 주세요. 사용자가 칠한 치비보다 예전 도트풍을 더 좋아합니다."

> 시트 대체(HF-D4, 2026-10-04): 사용자가 "달지는 지금보다 이전버젼이 더 나은거같다"고 한 뒤, 옛 9/27 시트끼리도 정체성이 조금씩 달라서("옛9/27의 시트 자체가 통일성이없음") 달리기 시트의 디자인을 기준으로 삼았다("이동할때 시트 디자인을 기준으로 해야할거같음"). 이 폴더의 1안 take 로 만든 12개 모션 시트(정지·공 받아치기·돌진 좌우·회전·스턴·상모·승리 둘·패배 셋)와 포털을, 달리기 캐릭터의 원본 그림에서 출발한 take 로 바꿨다(`*_hf_v4_*`). 달리기 두 장과 팽이는 이 폴더의 v2 그대로이고, 팽이 채찍 끝 표·렌더러 구조·발선도 그대로다. 지금 시트의 제작·검증 기록은 `docs/art_candidates/dalji_highframe_canon_20261004/README.md`.

## 바꾼 것과 그대로 둔 것

- 바꾼 것: 달지 전투·결과·포털 시트 16장(새 파일명 `*_hf_v2_*`), 렌더러의 `MOTION_GRIDS`·반복 주기 상수 5개·`PAENGI_STICK_TIP_POINTS`·머리 주석, 경로 상수 16줄, 포장 도구, 스모크 기대값, 문서.
- 지운 것: 칠한 치비 시트 16장과 `.import` 16개(`*_hf_v1_*`). 같은 커밋에서 삭제했다.
- 그대로: 렌더러 구조(우선순위, 회전, 좌 돌진, 결과 반응, X자 눈 스턴 경로, 그리기 사각), 승리 하이라이트 `_resolve_dalji`, `load_imported_texture`·`_imported_texture_spec` 로더, 이어하기 4x2 포털 자르기(288x384), 발 위치(옛 시각 중심 아래 70px, `FOOT_BELOW_CENTER`), 320px 칸, 발 앵커 (160, 261.25), 150px 그리기. `battle_resources.gd`·`stage1_boss_actor_renderer.gd`·`stage1_dalji_spinning_top_renderer.gd` 는 손대지 않았다.

## 1안 기준과 제작

- 기준 자세: 현재 도트 달지 캐릭터 `cmosppixk00388czerl48g9uq` 에서 게이트 A 때 만든 1안 정면 한발 자세(`cmujkaurt0003ofnxqt8a3ey9`, 파일 `docs/art_candidates/dalji_highframe_20260927/gate_a/dalji_opt1_front_step_pixel_pose_v1.png`).
- take 는 캐릭터 원본에서 시작하므로 이 자세를 흰 바탕으로 다시 올려 새 캐릭터 `cmukjybui0015329r19j9ch1j`(원본 자세 `cmukjybv10017329r6y7ruxse`, 업로드 파일 `gate_a/dalji_opt1_pixel_identity_upload_v1.png`, 채움 64%)를 만들었다.
- 키 자세(`generate_pose` 3개): 스턴 X자 눈 `cmukjzc3d000yfts78zso9adx`, 승리 환호 `cmukjzc4d0010fts7vt6ufi60`, 삐침 `cmukjzfve0014fts7wb28klrk`.
- 걷기: v15 take native 그대로(캐릭터 `cmosppixk00388czerl48g9uq`, native 시트 `cmujklz75000j111ejf0wcgwu`, 512px 49프레임). 1번은 0번의 렌더 홀드(썸네일 MAD 0.112), 48번은 반복 이음매(0번과 MAD 0.776)라 빼고 나머지 47프레임을 전부 칸으로 썼다. 이웃 칸 차이는 최소 2.38 이다. 다리는 16프레임마다 되풀이되어(지연 16 에서 MAD 4.79 최소) 48프레임 반복 안에 세 걸음 주기가 들어 있다. 걸음 주기 0.667초로 옛 16칸 시트(0.05초 × 16 = 0.8초)와 비슷하다.
- 팽이: v2 32칸(`dalji_boss_paengi_top_whip_32f_autosprite_v2.png`)을 native 로 다시 포장했다. v2 는 세 달지가 나란히 선 원본 영상(캐릭터 `cmot12lia0020mi5wdhmra7lk`, 영상 `cmr4z1ca4009np2qe9exfqlec`, 32칸 시트 `cmr4z9a09002112n0ed2kq3ei`)의 칸을 이어 붙인 시트다. 그래서 영상의 native 640px 재내보내기(`cmukk06cz0001v6hfa93b340n`, 49프레임)에서 v2 칸마다 맞는 native 프레임, 달지(왼쪽·가운데·오른쪽), 배율, 원점을 알파·색 정렬로 찾았다(`V2_CELL_FITS`, 칸별 오차 1.2~5.6). v2 칸 알파를 native 프레임에 되돌려 같은 달지만 고르고, 색은 전부 native 에서 가져온다. 달지마다 카메라 하나(그 달지 칸 적합값의 중앙값)라 칸 사이 튐이 없다.
- 채찍 끝: 처음(`81d9e19a5`)에는 v2 표를 칸 적합으로 옮겨 썼는데 선이 얼굴을 가로질러, 보강(`2bb28d619`)에서 32칸 모두 새 칸의 그려진 막대 끝으로 다시 쟀다. 아래 "채찍 끝 재측정" 절.
- 나머지 11개 모션: 1안 자세에서 turbo take 를 새로 뽑았다(768px, 56프레임, 24fps). 원본은 모두 native 무압축 RGBA 재내보내기이고 32프레임 기본 내보내기(P 팔레트)는 쓰지 않았다. 품질 때문에 세 개를 다시 뽑았다: 공 접촉(모자), 상모 채찍(치마), 판 패배 주저앉기(첫 패배 take 중간의 튀는 컷). native 원본은 `raw_native/`(커밋 안 함).
- 크레딧: 79 사용(상한 100). 키 자세 3 × 3, take 14 × 5.

| 역할 | AutoSprite 시트 | native 프레임 | 격자(칸) | 재생 |
| --- | --- | --- | --- | --- |
| 달리기 우 | `cmujklz75000j111ejf0wcgwu` (v15) | 0, 2-47 | 6x8 (47) | 반복 48/24초 |
| 달리기 좌 | 오른쪽 칸별 거울 | 같음 | 6x8 (47) | 반복 48/24초 |
| 정지 | `cmukkbmg60015ehtxo4tsj4h8` | 0-54 step 2 중 24 | 4x6 (24) | 반복 55/24초 |
| 공 접촉 | `cmukkwsct0005puhk9jxq17j3` (재생성) | 26-46 중 18 | 3x6 (18) | 공용 8단계 × 0.075초 + 단계 안 시계 |
| 돌진 우 | `cmukkbmcw0011ehtxvxlxj4nd` | 6-44 step 2 | 4x5 (20) | `boss_dash_progress` |
| 돌진 좌 | `cmukkbmbc000zehtx2opd6dlf` | 11-49 step 2 | 4x5 (20) | `boss_dash_progress` |
| 회전 | `cmukkbm9r000xehtxm6e1pq2d` | 10-42 | 5x7 (33) | 0.44초 한 번, 4px 도약 |
| 스턴 (X자 눈) | `cmukkbm6e000tehtxk12jjfqz` | 0-54 step 2 중 24 | 4x6 (24) | 반복 55/24초, 채찍 후 경직은 8단계 진행도 |
| 상모 채찍 | `cmukkws8g0001puhkqloesem0` (재생성) | 8-48 step 2 | 4x6 (21) | 스킬 각도 360도당 한 바퀴 |
| 팽이 채찍 | `cmukk06cz0001v6hfa93b340n` (v2 영상 native) | v2 32칸의 native 짝 | 4x8 (32) | `stage1_spinning_top_whip_timer` 진행도(36틱) |
| 점수 승리 반응 | `cmukkbm4p000rehtxjvn6pcs5` | 6-40 step 2, 44 | 4x5 (19) | 1.44초 한 번 |
| 점수 승리 반복 | `cmukkbm2q000pehtxv5wv2nv3` | 0-54 step 2 | 4x7 (28) | 반복 55/24초 |
| 점수 패배 반응 | `cmukkbm04000nehtxgjvw0sqg` | 0-16 step 2, 42 | 3x4 (10) | 1.44초 한 번, 선 채로 끝 |
| 판 패배 주저앉기 | `cmukkwsaz0003puhknpiw8b57` (재생성) | 28-42 step 2 | 2x4 (8) | 1.80초 뒤 1.44초 한 번 |
| 판 패배 삐침 반복 | `cmukkbly4000lehtxcaw0he69` | 0-54 step 3 | 4x5 (19) | 반복 55/24초 |
| 이어하기 포털 | 승리 반복에서 8칸 | 0, 8, 14, 20, 28, 36, 42, 48 | 4x2 (288x384) | 이어하기 화면 4x2 자르기 |

- 포장: `godot/tools/prepare_stage1_dalji_highframe_sprites.py`(`OUTPUT_VERSION` 2) → 320px 칸. 원본마다 카메라 하나(native 크기, 발 점, 몸 높이 실측)로 발을 (160, 261.25) 에, 몸 높이를 204.8px(=게임 속 96px, 옛 시트와 같은 크기)로 맞춘다. 1안 take 는 정지 0번에서 잰 768px 카메라 하나, v15 걷기는 512px 카메라 하나, 팽이는 달지별 카메라다. LANCZOS 프리멀티플라이 리샘플 한 번, 칸에 그대로 붙이기, 가장자리 11px 페더, 색 보정 없음(도트 색 그대로), 렌더 홀드 제거(썸네일 MAD < 0.8), 돌진·승리의 몸에서 떨어진 먼지·색종이 덩어리 제거, 칸마다 색 2000 이상 게이트. 결과 `dalji_highframe_runtime_manifest_v2.json`(시트 sha256 포함), 전 칸 contact `dalji_highframe_motion_contact_v2.png`.

## 런타임

- 경로: `battle_boss_sprite_paths.gd` 의 `DALJI_*` 16줄은 파일명만 바꿨다.
- 렌더러: `MOTION_GRIDS` 15줄, `WALK_CYCLE_SEC` 48/24, `IDLE`·`STUN`·`VICTORY_LOOP`·`DEFEAT_LOOP_CYCLE_SEC` 55/24, `PAENGI_STICK_TIP_POINTS` 32개, 머리 주석. 함수, 우선순위, 그리기는 그대로다.
- 승리 하이라이트: `_resolve_dalji` 가 `MOTION_GRIDS` 를 읽으므로 6x8 격자를 그대로 자른다. 공용 `victory_highlight_actor_resolver.gd` 는 주석 한 줄(6x6 → 6x8)만 바꿨다.
- 공 접촉 시계 부류: `boss_attack_sheet` = 3x6 (960x1920) 비정사각이라 공용 8단계 × 0.075초가 유지된다.
- 팽이: v2 32칸이 공용 32단계와 1:1 이라 팽이 발사(`STRIKE_FRAME_RATIO` 0.25)는 옛 게임과 같은 8칸째다.
- 이어하기: `boss_victory_sheet` = 포털 4x2 (1152x768).

## 채찍 끝 재측정 (HF-D2 보강, 2026-09-28)

관제탑 승인(v2 좌표 고정 지시 해제): "팽이 채찍 끝 좌표를 새 도트 v2 칸의 막대 끝으로 32칸 전부 다시 재어, 채찍 선이 얼굴을 가로지르지 않고 예전 게임처럼 가슴 높이 막대 끝에서 나가게 해 주세요."

- 원인: 발을 70px 내린 착지 배치에서 팽이는 달지 턱 높이(칸 좌표 y 143.9, x 96·224)에 서고, 선은 가운데가 20px 위로 휘는 곡선(`sin(timer*0.5)*30` 좌우 흔들림)이다. v2 끝점은 오른쪽 윗가슴·북 쪽이라 왼쪽 팽이로 가는 선이 얼굴을 지났다.
- 실플레이에서 선이 그려지는 구간: 팽이가 튀어 나가는 순간(타이머 27, `_current_whip_target_index`)에 선이 사라지므로 한 번 칠 때 칸 0~7(타이머 36→28, 60fps 에서 9틱)뿐이다. 예전 QA 의 t22·t12 는 발사 없이 타이머만 옮겨 선을 남긴 상태다.
- 규칙: 그려진 끈이 막대를 떠나는 자리. 감아 올림 0~4 = 든 막대 위 회색 캡, 휘두름·타격 5~7 = 끈이 몸과 만나는 자리(오른 주먹 옆, 치마 끝, 바닥 끈이 끝나는 오른발), 쥠 8~23 = 가슴 막대선 위 오른 주먹 바깥 끝(8·9·23 칸에서 끈이 그 끝으로 날아감), 늘어뜨림 24~31 = 막대 오른끝 캡(끈이 거기서 늘어짐). 8~14배 확대 격자에서 읽고 색 검출기로 대조했다(`D:/tmp/boss_highframe_20260927/dalji_pixel/tools/measure_stick_ends.py`, 확대 대조 `ov_*.png`).
- 선 대 얼굴 모의(렌더러와 같은 3분할 곡선·3px 두께·팽이 자리, 칸마다 얼굴 피부 볼록 껍질, `cord_face_sim.py`): 실플레이 구간 첫 팽이(왼쪽) 얼굴 겹침 v2 716px(칸 5·6·7) → 0px. QA 세 시점(t30 칸 5, t22 칸 12, t12 칸 21) 모두 얼굴과 떨어짐(단계별 윤곽 기준 여유 14.5·24.5·16.5 칸 px).
- 봉인: 고프레임 스모크 `_verify_paengi_cord_clears_face` 가 실제 스킬 상태 발동으로 세운 팽이, 렌더러 `_get_whip_start`·`_quadratic_point`·`WHIP_SEGMENTS` 로 선을 만들고, 첫 팽이의 타격 전 모든 틱(0.25 간격)과 QA 세 시점에서 단계별 얼굴 윤곽(스모크 상수, 감아 올림·휘두름·쥠)과 선 반폭 1.5px 넘게 떨어졌는지 본다. 얼굴을 지나는 선을 잡는지 스스로 먼저 확인한다(공허 GREEN 방지). 결과 스모크 26단계 기대값은 막대 오른끝 캡 (222.5, 174.5).
- 실창 확인(Vulkan 1920x1080 F5 1층 실진입, 황금 팽이 끄고 같은 회전, `dalji_hf2_paengi_tips_qa.gd`): `dalji_paengi_tips_qa: ok`, `SCRATCH_EXIT code=0 serious=0`. 보드 `dalji_hf2_paengi_tips_review_board.png`(예전 review_paengi_zoom 과 같은 세 시점, 9/27 이전 게임 | v2 끝점 | 재측정, 4배), `dalji_hf2_paengi_tips_live_board.png`(실플레이 구간 t35·t32·t29, 첫 팽이·둘째 팽이). 캡처 원본 `D:/tmp/boss_highframe_20260927/dalji_pixel/captures_tipfix/`.
- 남는 한계: 둘째 팽이(오른쪽)는 그림이 왼쪽으로만 감아 올려 준비 동작 칸 0~5(60fps 약 7틱, 0.12초) 동안 선이 든 막대 끝에서 앞머리·이마를 지나 오른쪽 팽이로 간다(칸 6·7 은 가슴 아래). 성난 4개 판은 안쪽 오른쪽 팽이가 같고, 안쪽 왼쪽 팽이는 칸 6 에서 뺨 끝을 조금 스친다(모의 34px). 막대 끝 좌표만으로는 풀 수 없고, 선을 달지 뒤로 그리거나(팽이 렌더 순서, 본 트리 WIP 있는 파일), 오른쪽 팽이 때 팽이 칸을 좌우 반전(북이 반대쪽으로 감)하는 방법이 있다. 관제탑·사용자 결정으로 남긴다.

## 관제탑 인계

- 브랜치: `claude/dalji-highframe-pixel-20260928` (격리 트리 `E:/claude_tmp/bosspong_dalji_highframe_b1bfd9a`). 기준선 `cf4a1b044`(eed399109·d940c7c67 포함, 만들 때의 최신 HEAD). 구현 커밋 `81d9e19a5`, 인계서·수락 보드 `8824f73ee`, 채찍 끝 보강 `2bb28d619`, 이 README 갱신·보드 커밋이 tip(SHA 는 READY 줄).
- 본 트리 HEAD 는 그 뒤 `802b39e17` 까지 두 칸(`0e5cbd9d7` 스매셔 경신보, `802b39e17` 벼리 인계서) 나갔다. 이 배치 파일과 겹치는 파일 없음(`git diff --name-only cf4a1b044 802b39e17 -- <이 배치 경로>` 빈 출력).
- 바꾼 파일
  - 시트: `godot/assets/sprites/stage1/dalji/dalji_boss_*_hf_v2_*.png` 16장과 `.import` 16개 추가(LFS, BPTC, 밉맵 없음), `*_hf_v1_*` 32개 삭제.
  - `battle_boss_sprite_paths.gd`: 달지 머리 주석과 `DALJI_*` 16줄.
  - `stage1_dalji_highframe_renderer.gd`: 머리 주석, 매니페스트 경로 주석, `MOTION_GRIDS`, 반복 주기 5개, 채찍 끝 표와 주석.
  - 공용 `victory_highlight_actor_resolver.gd`: 주석 한 줄.
  - `godot/tools/prepare_stage1_dalji_highframe_sprites.py`: v2 포장(원본별 카메라, v2 팽이 칸 적합, 색 보정 없음).
  - 테스트: `stage1_dalji_highframe_sprite_smoke.gd`(달리기 격자를 `MOTION_GRIDS` 에서 읽음, 칸 수 하한 8 이상), `stage1_dalji_result_sprite_smoke.gd`(달리기 마지막 칸, 팽이 마지막 칸, 26단계 채찍 끝 기대값, 달지 시트 크기 문구 4줄·주석 1줄을 격자 이름 없는 문구로, 달지 부분만), 공용 `victory_highlight_replay_smoke.gd`(6x8 격자 기대값, 각시탈 픽스처 주석), `battle_resources_boss_victory_result_specs_smoke.gd`(`1:` 줄 포털 경로), `defeat_continue_scene_render_capture_smoke.gd`(달지 포털 경로 1줄).
  - 문서: `docs/sprites/stage1_dalji.md`, 이 폴더(README, 매니페스트 v2, contact v2, 수락 보드), HF-D README 머리의 대체 알림.
  - 채찍 끝 보강 `2bb28d619`: 렌더러 `PAENGI_STICK_TIP_POINTS` 32개와 주석, 포장 도구 `PAENGI_STICK_END_TIPS`(v2 끝점 사상·`native_to_runtime` 삭제, 시트 바이트 무변경), 매니페스트 `switch_tips_runtime`, 고프레임 스모크(얼굴 윤곽 상수 3개·`_verify_paengi_cord_clears_face`·두 도우미), 결과 스모크 26단계 기대값·주석, `docs/sprites/stage1_dalji.md` 한 문단. 팽이 렌더러(`stage1_dalji_spinning_top_renderer.gd`, 본 트리 WIP 있음)는 손대지 않았다.
- 본 트리 WIP 겹침: `godot/tests/stage1_dalji_result_sprite_smoke.gd` 에 본 트리 미커밋 헝크 4개(스매셔 문구 racket → beopgu, 140·158·177·214행)가 있다. 이 배치 헝크는 145~148행·197행(문구)과 321~353행(달지)이라 겹치지 않는다. 본 트리 작업본에서 이 배치가 바꾼 텍스트 파일 11개의 사본에 이 배치의 텍스트 diff(`cf4a1b044..` tip)를 대 본 `git apply --check` 가 깨끗했다(exit 0). 나머지 10개는 본 트리 WIP 없음. 팽이 렌더러는 본 트리 WIP 가 있어 이 배치가 손대지 않았다. 본 트리 WIP 에서 가져온 파일도 없다.
- 공유 파일 소유 준수: `boss_actor_animation_state.gd`·`battle_update_effects_sprite_context_builder.gd` 수정 없음.
- 게이트 결정: 사용자 결정(관제탑 전달)대로 1안 도트. 이 배치에는 새 게이트가 없다.
- 검증 명령과 마지막 줄(격리 트리, 표준 래퍼, `-GodotExe` 콘솔 exe, BelowNormal, 고유 로그)
  - 임포트 패스(격리 트리 전용 스크립트, 에디터 없음): 로그 `godot/.godot/claude_logs/import_dalji_hf_45544_20260928015431269.log` 오류 줄 0, 새 시트 16장 임포트. 16장 모두 imported `CompressedTexture2D` 로 상주하는지는 고프레임 스모크(15 키, 선언 격자 크기)와 결과 스모크(포털)가 확인한다.
  - `run_warning_scan.ps1 -Paths` 바꾼 .gd 8개: `gd_warning_scan: checked 8/8`, `Godot warning scan passed with no GDScript warnings.`
  - `run_smoke_tests.ps1` 35개(집중 5개: 고프레임·달지 결과·승리 하이라이트·결과 스펙·이어하기 캡처, 역 레그: 각시탈·포도대장, 그 밖에 이 렌더러·경로·시트를 읽는 스모크): `Smoke summary: PASS=31 FAIL=4 TOTAL=35`. 집중 5개와 역 레그는 모두 `ok`. 실패 4개는 아래 표.
  - `run_headless_load_check.ps1`: `Godot headless load check passed.`
  - `git diff --cached --check`: 깨끗(exit 0). 스테이징 텍스트 비밀값 검색(서명 URL·토큰·키 패턴) 0건.
  - Vulkan 1920x1080 F5 1층 실진입 캡처(`D:/tmp/boss_highframe_20260927/dalji_pixel/tools/dalji_hf2_vulkan_qa.gd`): `dalji_hf_vulkan_qa: ok`, `SCRATCH_EXIT code=0 serious=0`. 달리기 좌우·정지·방향 전환·공 접촉·돌진 좌우·중앙 상태 스턴·상모·팽이 3시점·점수 승리 반응/반복·점수 잃음·판 패배 3단계·이어하기 실루엣 19장은 `D:/tmp/boss_highframe_20260927/dalji_pixel/captures_new/`.
  - 수락 보드: `dalji_hf2_acceptance_board_old_vs_new.png`(이 폴더). 왼쪽은 9/27 이전 게임 속 달지(옛 코드·시트를 격리 트리에서 잠깐 되돌려 같은 QA 로 찍음, 복원 뒤 깨끗 확인), 오른쪽은 새 1안. 같은 생산 소유자, 같은 순간, 1920x1080 게임 배율 크롭.
  - 채찍 끝 보강 검증: `run_warning_scan.ps1 -Paths` 3개 `Godot warning scan passed with no GDScript warnings.`, 스모크 11개(고프레임·달지 결과·팽이 3종·팽이 렌더 예산·달지 비전·승리 하이라이트·액터 렌더 예산·각시탈·포도대장 역 레그) `Smoke summary: PASS=11 FAIL=0 TOTAL=11`, `run_headless_load_check.ps1` `Godot headless load check passed.`, `git diff --cached --check` 깨끗, 비밀값 검색 0건, 팽이 실창 캡처 9장(위 절).
  - 비교 영상: `D:/tmp/boss_highframe_20260927/dalji/dalji_hf2_pixel_vs_old_60fps.mp4`(1280x720, 60fps, 1956프레임, 32.6초, 옛 시트는 9/27 이전 코드의 시계·그리기 상자, 새 시트는 렌더러 시계·발 앵커, 게임 배율, 실배경 크롭).

| 영향 스모크 실패 | 판정 | 근거 |
| --- | --- | --- |
| `battle_pso_prewarmer_smoke` | HEAD RED 선재 | HF-D README 의 기준선 증명과 같은 줄(런타임 퍽 활성 FX 호스트 Nil, 셰이더 PSO 커버리지). 이 배치가 바꾼 파일을 읽는 단언이 아니다 |
| `viper_emp_strike_port_smoke` | HEAD RED 선재 | 같은 줄(`four_poisons detail should explain clone replication reward limits`) |
| `stage_actor_transient_cleanup_smoke` | HEAD RED 선재 | 같은 줄(8층 액터 렌더러 정리) |
| `battle_fx_map_boundary_smoke` | HEAD RED 선재 | 같은 11줄(전기·화염병·비·거미줄·보급·워프·운석·EMP 지도 경계) |
| `stage1_pillar_scene_prewarm_smoke` | 돌리지 않음 | HEAD 에서 무한 오류 루프로 로그가 GB 단위로 불어남(HF-D README). 지시대로 배치에서 뺐다 |

- 반증: 규칙을 하나씩 깨뜨린 변형 25개, 전부 RED(25/25), 채찍 끝 보강 커밋 `2bb28d619` 기준. 1차(`81d9e19a5` 기준 23개, 23/23)의 21개는 앵커 그대로, CP23 은 재측정 표 위로 옮겼고(26단계를 v2 값으로), 새 CP24(표 전체를 v2 로)·CP25(쥠 칸을 북 쪽 주먹으로)를 더했다. CP06 은 v2 스턴 시트가 4x6 비정사각이라 정사각 초상 시트(1456x1456)로 규칙을 깬다. 방법은 커밋된 파일에 임시 패치 → 봉인 스모크(표준 래퍼) → 커밋 블롭 복원 → `git diff --quiet HEAD` 확인이다(`D:/tmp/boss_highframe_20260927/dalji_pixel/tools/run_counterproofs_hf2b.py`, 로그 `D:/tmp/boss_highframe_20260927/dalji_pixel/counterproofs_tips/`). 파스 오류 0건, 매번 복원 뒤 깨끗.

| 변형 | 깨뜨린 규칙 | RED 스모크 | 첫 실패 문장 |
| --- | --- | --- | --- |
| CP01 | 승리 하이라이트 달지 분기 제거(공용 16칸·4열 자르기) | 하이라이트 | Dalji run must slice her declared 6x8 grid, got [P: (48.0, 64.0), S: (24.0, 32.0)] |
| CP02 | 하이라이트 상자를 공용 160 상자로 | 하이라이트 | Dalji replay must use her battle box and feet anchor, got [P: (300.0, -15.0), S: (160.0, 160.0)] |
| CP03 | 달지 걷기 스펙을 `_texture_spec`(원본 PNG) | 고프레임 | Dalji spec ["boss_walk_left_sheet"] should read the imported VRAM-compressed sheet |
| CP04 | 이어하기 포털 스펙을 원본 PNG | 고프레임 | Dalji spec ["boss_victory_sheet"] should read the imported VRAM-compressed sheet |
| CP05 | 렌더러 프리웜 `load_texture` | 고프레임 | walk_right should hold the imported VRAM-compressed sheet, not a raw PNG ImageTexture (ImageTexture) |
| CP06 | 공 접촉 키에 정사각 시트(공 접촉 시계 부류) | 고프레임 | the non-square Dalji contact sheet should keep the shared 8-step contact clock / boss_attack_sheet should stay non-square |
| CP07 | 돌진이 스턴을 이김(스턴 우선순위) | 고프레임 | status_boss_stun_active should win over dash and ball contact |
| CP08 | 회전 끔 | 고프레임 | a held leftward reversal should play the twirl |
| CP09 | 달리기를 공유 카운터로(시계) | 고프레임 | the run should follow the renderer clock, not the shared boss_sprite_frame |
| CP10 | 공 접촉 단계 안 시계 제거 | 고프레임 | cells should keep moving inside a 0.075 s contact step |
| CP11 | 점수 하나에도 주저앉기(결과 계약) | 고프레임 | a lost point should stay standing through the whole scoreboard |
| CP12 | 그리기 중 로드 | 고프레임 | a sheet that is not resident should not be drawn |
| CP13 | 팽이 채찍 선을 패들 중심에서 | 고프레임·결과 | the cord should leave the drawn switch tip (timer 35) |
| CP14 | 각시탈이 달지 경로로 샘 | 고프레임 | gaksital should keep its own sheet selection |
| CP15 | 보스 키 비우기 목록에서 달지 키 누락 | 고프레임 | a Gaksital stage entry should clear boss_dalji_dash_left_sheet |
| CP16 | 포털 경로를 승리 반응 4x5 시트로(포털) | 고프레임·결과·결과 스펙 | the continue portal should be 4x2 cells of 288x384 |
| CP17 | 채찍 끝 표 6칸 어긋남 | 고프레임·결과 | the cord tip should follow the drawn paengi cell (timer 35) |
| CP18 | 상모를 공유 8단계로 | 고프레임 | half a sangmo turn should show the half-turn cell |
| CP19 | 달리기 격자 4x4 추정(격자) | 고프레임·하이라이트 | walk_right sheet should be its declared grid of 320 px cells, got (1920.0, 2560.0) |
| CP20 | 발선을 옛 중심(25px)으로(발선) | 고프레임·결과 | the feet should hang 70 px under the legacy visual centre (scoreboard clearance) |
| CP21 | 스턴 경로를 옛 8칸 시트로(경로) | 고프레임 | stun sheet should be its declared grid of 320 px cells, got (1536.0, 1024.0) |
| CP22 | 팽이 격자를 HF-D 4x6·23칸으로(격자) | 고프레임·결과 | paengi sheet should be its declared grid of 320 px cells, got (1280.0, 2560.0) |
| CP23 | 26단계 채찍 끝을 v2 값 (209.3, 211.3) 으로(재측정 값) | 결과(고프레임은 GREEN) | paengi whip line should map the cell-specific stick tip through the feet anchor, got (278.1094, 180.5859) |
| CP24 (새) | 채찍 끝 표 전체를 v2 표로(얼굴 봉인) | 고프레임·결과 | the first whip's cord should stay off Dalji's face (timer 30.00, cell 5) |
| CP25 (새) | 쥠 칸 8~23 끝을 북 쪽 주먹 (207, 181) 로(쥠 칸 막대 끝) | 고프레임 | the first whip's cord should stay off Dalji's face (timer 12.00, cell 21) |

- CP23 은 결과 스모크만 잡는다(얼굴 봉인은 선이 그려지는 칸 0~7 과 QA 세 시점을 보고, 26단계 값 자체는 결과 스모크 기대값이 봉인한다). CP24 는 새 얼굴 봉인과 결과 스모크가 함께 잡는다.

- VRAM: 새 16장 BPTC 38.05MiB(39,899,136 텍셀, 8bpp, 밉맵 없음). 칠한 치비 HF-D 34.14MiB, 9/27 이전 옛 10장 무손실 RGBA8 90.12MiB. 같은 새 시트를 원본 PNG 로 풀면 152MiB 라 imported 경로가 필수다.
- 점수판 가림(1920x1080, 달지 중앙, 점수판 아래 테두리 y115, 역할별 전 칸 중 가장 높은 머리·소품 위끝): 정지 117.6, 달리기 115.7, 상모 118.2 는 겹침 없음. 스턴 113.8(첫 칸 검은 모자 끝 약 1px), 팽이 111.9, 회전 도약 108.1, 승리 뜀 108.1~108.8, 공 접촉 102.4(첫 칸에서 휘두르는 상모 리본 위끝). HF-D 칠한 치비는 상모 96.8, 팽이 91.7 이었다.
- 알려진 한계
  - 둘째 팽이(오른쪽)의 준비 동작 칸 0~5 동안 채찍 선이 앞머리·이마를 지난다(위 "채찍 끝 재측정" 절의 남는 한계).
  - 쥠·늘어뜨림 칸(8~31)은 실플레이에서 선이 그려지지 않는다(팽이가 튀어 나간 뒤). QA 처럼 억지로 남기면 늘어뜨림 칸 24~31 은 끈이 오른쪽 끝에 매달려 있어 왼쪽 팽이로 가는 선이 얼굴을 지난다.
  - 팽이 4~7칸(native 6, 8, 9, 11)은 원본 영상 왼쪽 끝에서 왼쪽 달지의 채찍 끈이 잘려 있다(옛 v2 시트도 같음). 팽이 8칸에는 작은 먼지 조각이 있다(영상 그대로).
  - 돌진 우는 뒤꿈치에 큰 흙먼지가 붙어 있다(take 가 그린 것, 몸에 붙어 있어 덩어리 제거 대상이 아님).
  - 판 패배 주저앉기 8칸, 점수 패배 반응 10칸이다(take 의 나머지는 렌더 홀드).
  - 반복 주기 상수는 take 시간이라 스모크로 봉인하지 않았다(런타임 자료로 끌어낼 수 없음).
  - 1층 변형 각시탈·포도대장은 옛 도트 시트 그대로다. 결과 화면(판 클리어) Live2D 달지는 범위 밖이다.
- 범위 밖 발견(E)
  - HF-D README 의 두 건(F5 피커 변형 전환 때 보스 텍스처를 다시 읽지 않음, 공용 `boss_actor_animation_state.gd` 의 `idle_frame` 매 update 증가)은 그대로 남아 있다.
