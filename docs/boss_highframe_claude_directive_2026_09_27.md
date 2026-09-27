# 보스 고프레임 3종 Claude 세션 지시문 (달지·옥토선자·환묘연묘, 2026-09-27)

발행: 관제탑 세션(홍련 고프레임 v3 를 `932038896` 으로 착지한 세션). 착지·통합은 관제탑만 한다.

| 배치 | 보스 | 층·호환 id | 세션 |
| --- | --- | --- | --- |
| HF-D | 달지 | 1층 기본 보스 | Claude 세션 1 |
| HF-O | 옥토선자 | 3층 변형 `alice` | Claude 세션 2 |
| HF-Y | 환묘연묘 | 3층 기본 보스, 호환 id `menhera` | Claude 세션 3 |

사용자 요청(2026-09-27 원문): "달지 , 옥토선자 ,환묘연묘 이렇게 3명의 시트프레임을 고프레임으로 바꾸게 해보자 클로드 세션 3개 지시문을 만들자 여기를 관제로하자". 직전 홍련 v3 반응: "고프레임으로 하니까 훨씬좋다".

각 세션은 §0 공통 계약과 자기 배치 절만 구현한다. 다른 배치의 파일·줄은 건드리지 않는다.

---

## 0. 공통 계약

### 0.1 배달 분담 예외

`CLAUDE.md` 의 기본 분담은 AutoSprite 시트를 Codex 레인에 두지만, 사용자가 이 세 보스를 Claude 세션 3개로 지정했다. 홍련 v3 도 Claude 세션이 AutoSprite 생성부터 포장·렌더러·검증까지 끝냈다. 이 세션이 생성부터 런타임 연결, 프리웜, 게이트까지 끝까지 맡는다. 스프라이트 스킬 모드는 승격(`precise`)이다.

### 0.2 기준 구현: 홍련 고프레임 v3 (`932038896`)

먼저 읽는다.

- 포장 도구 `godot/tools/prepare_stage5_hongryun_lively_sprites.py`
  - `ROLES`: 스템·시트 id·native 프레임 구간·발선 모드
  - `GROUNDED_ROLES`: 기준 카메라보다 높게 잡힌 새 자세의 발선 보정(fixed / per_frame)
  - `grid_for`: 가로세로비 2 이하 → 빈 칸 최소 → 정사각형에 가까운 순
  - 칸 320px(512 카메라 × 5/8), 매니페스트 v3, 전 칸 contact 시트
- 색 게이트 `godot/tools/boss_sheet_color_gate.py`
  - `reject_palette_source`: P(팔레트) 원본 거부
  - `check_source_frame`: 고른 원본 프레임이 2,000색 미만이면 거부
  - `check_image`: 결과 칸별 검사
  - 결과 칸만 보면 안 된다. 축소가 중간색을 만들어 P 유래 프레임도 통과한다.
- 렌더러 `godot/scripts/stages/stage5/stage5_hongryun_boss_actor_renderer.gd`
  - `MOTION_GRIDS`(`Vector3i(cols, rows, count)`), `_loop_cell`(주기 시간), `_once_cell`(진행도)
  - 걷기는 렌더러 자체 시계로 돈다.
  - 공 접촉은 `boss_hit_progress` 가 있으면 그것을 쓰고, 없으면 공유 8단계와 단계 안 시계를 쓴다.
  - 결과 시계는 `boss_result_elapsed` 가 있으면 그것을 쓰고, 없으면 결과가 시작될 때 0이 되는 렌더러 시계를 쓴다.
  - `_is_stunned`: `active_item_boss_stun_active`·`status_boss_stun_active`·`ragnarok_hammer_boss_stun_active`·`ElectricStunVisual.is_active`
  - 우선순위: 패배 > 승리 > 스턴 > 돌진 > 시전 > 공 접촉 > 회전 > 걷기 > 정지
- 스모크 `godot/tests/stage5_hongryun_visual_shell_smoke.gd` 의 v3 레그: 격자, 시계, 스턴·결과, 돌진 진행도, 경로, 포털.
- 기록 `docs/art_candidates/hongryun_lively_20260926/README.md`(고프레임 v3 표, 스턴 표정 규격), `hongryun_lively_runtime_manifest_v3.json`.
- `git show -s 932038896`: 검증 목록과 착지 보고의 모양.
- 홍련 v3 때 쓴 스크래치 검증 스크립트(반증 러너, Vulkan 실진입 QA, 비교 영상): `D:/tmp/boss_highframe_20260927/hongryun_v3_reference_tools/`(README 참고). 본 트리 경로가 박혀 있으니 자기 트리 경로로 바꿔 쓴다.

### 0.3 격리 트리 (본 트리 편집 금지)

1. 준비 스크립트를 **백그라운드로** 돌리고 마지막 줄 `SETUP_OK` 를 확인한다.

   ```
   py -3 -B D:/tmp/boss_highframe_20260927/setup_highframe_worktree.py --boss <dalji|oktoseonja|yeonmyo> --import-pass
   ```

   - 트리 `E:/claude_tmp/bosspong_<boss>_highframe_<base7>`, 브랜치 `claude/<boss>-highframe-20260927`, 기준 = 본 저장소 현재 HEAD(이 문서가 들어 있어야 한다).
   - E: 는 게임 디스크 D: 와 다른 USB 디스크다. 무거운 쓰기를 D: 밖에 둔다.
   - 임포트 캐시는 그 트리의 추적 `.import` 가 가리키는 산출물만(약 17GiB) 본 트리에서 복사하고, 그 트리 전용 `--headless --import` 로 나머지를 채운다.
   - 세 세션은 잠금으로 한 번에 하나씩 준비한다. 기다리는 동안 §0.4 의 AutoSprite 작업(재내보내기·자세 생성)을 먼저 한다. 스크립트는 아무것도 지우지 않는다.
2. 모든 편집·Godot 실행은 이 트리에서 절대경로로 한다. 세션의 작업 디렉터리가 본 트리여도 마찬가지다. 트리당 Godot 프로세스는 하나다(경고 스캔과 스모크를 동시에 돌리지 않는다).
3. 본 트리 `D:/main/bosspong` 는 읽기만 한다.
   - 배치 절에 적힌 WIP 파일은 본 트리에서 읽어 자기 트리에 쓴다.
   - 수정 헝크는 HEAD 블롭 위에 자기 배치 헝크만 얹는다.
   - 본 트리 파일·인덱스·에디터는 건드리지 않는다. 본 트리에서 `--import`·스모크·경고 스캔을 돌리지 않는다(에디터가 열려 있다).
4. 큰 원본(native 프레임, 영상)은 트리 안 `docs/art_candidates/<boss>_highframe_20260927/raw_native/` 에 두고 커밋하지 않는다.
   - 매니페스트에는 캐릭터·자세·시트 id 와 native 프레임 번호만 적는다.
   - 서명 URL·토큰은 어떤 파일에도 쓰지 않는다.
5. 전체 트리 검색을 하지 않는다(AGENTS.md). 검색은 지정 폴더·glob·`timeout` 으로 한다.

### 0.4 원본 규칙 (AutoSprite)

- 최종 프레임은 전부 AutoSprite 에서 온다. 로컬 보간, 옛 Gemini/FLUX 8칸, 절차 그림을 섞지 않는다.
- 프레임은 native RGBA 에서만 고른다.
  - native 는 `regenerate_spritesheet(characterId, frameSize 512, maxFrames 0, compression "none")` 로 받는다. 한 시트만 필요하면 `regenerate_single_spritesheet` 를 먼저 확인한다.
  - turbo 2.33초 영상 = 56프레임(24fps). 기본 32프레임 내보내기는 256색 P 라서 원본으로 쓰지 않는다. 32 번호 i 는 native `round(i × 55 / 31)` 에 해당한다.
  - 캐릭터 단위 재내보내기는 7~10분 걸리고, 홍련·옥토선자 때 크레딧이 들지 않았다.
- 새 모션: `generate_spritesheet`, turbo(5크레딧), `turboMode: first_frame`.
  - 정면을 유지해야 하면 `raw_prompt: true` 를 쓴다(기본 템플릿은 몸을 3/4 로 돌린다).
  - 반복 모션은 `loop: true` 에 같은 자세를 `first_frame_pose_id`·`last_frame_pose_id` 로 준다.
  - prompt 는 600자 이하다.
  - "ball" 을 쓰면 공을 그려 넣는다(쓰지 않는다). 반복 동작에는 "no color change" 를 넣는다(소품 색이 영상 끝까지 바뀌는 함정).
- 새 자세: `generate_pose`(3크레딧). 결과는 `get_character` 로 확인한다(`get_job_status` 로는 안 보인다).
- 크레딧: 시작할 때 `get_account` 를 한 번만 본다(2026-09-27 잔액 701, 세 세션과 포웅귀 몫 공유).
  - 배치 상한: HF-D 150, HF-O 150, HF-Y 50.
  - 상한에 닿으면 생성을 멈추고 보고한다.
- 프레임 선택:
  - 모션마다 가장 좋은 구간의 서로 다른 프레임을 전부 쓴다.
  - 모델의 반복 패딩, 먼지 뭉치, 흰 얼룩, 눈이 감긴 이상 프레임은 뺀다.
  - 반복 모션은 첫 칸과 거의 같아지는 지점에서 끊는다. 첫/끝 같은 자세 영상은 끝 3~8칸이 첫 칸으로 수렴해 한 바퀴마다 멈춤이 생긴다(거미각시 v3 함정).

### 0.5 기본 세트와 스턴 표정 (사용자 규칙)

- 세트: 스프라이트 스킬(`.claude/skills/sprite-generation/SKILL.md`) §17.1 Basic 7(걷기 좌/우·정지·돌진·승리·패배·스턴), §17.2 공 접촉, 보스 고유 시전과 회전.
- 스턴은 빠뜨리지 않는다.
  - 눈: X자 눈(홍련 채택안, 사용자 "x stun이 낫네") 또는 소용돌이 눈.
  - 입: 넋 나간 듯 벌린 입(혀 살짝).
  - 아파하는 얼굴만으로는 게임 크기에서 기절로 읽히지 않는다.
  - 기준 자세에서 `generate_pose` 로 기절 자세를 만들고, 그 자세를 첫·끝 프레임으로 둔 loop 로 뽑는다(부록 A).
- 스턴은 결과 승리·패배 다음으로 모든 전투 포즈보다 먼저 고른다. 감전 떨림·색·기절 별은 그 위 오버레이로 그대로 둔다.
- 사용자가 홍련에서 좋아한 연출(실플레이 9/26 "막 한바퀴돌기도하고, 화염탄 발사할떄도 멋지네")을 우선 적용한다.
  - 방향 전환 때 한 바퀴 도는 회전
  - 투사체가 생기는 순간에 맞춘 발사 포즈

### 0.6 런타임 계약

- 격자는 선언한다. 렌더러 `MOTION_GRIDS` 와 매니페스트에 `(cols, rows, count)` 를 두고, 텍스처 크기로 추론하지 않는다(AGENTS "Atlas sheet grid authority").
- 포장 규칙
  - 모든 칸이 같은 카메라, 한 배율, 한 발 앵커를 쓴다(홍련: 320px 칸, 앵커 (160, 270.625)).
  - 칸별 bbox 재정렬을 하지 않는다(떨림).
  - 새 자세가 높게 잡혀 발이 뜨면 `GROUNDED_ROLES` 처럼 발선만 보정한다.
- 칸 선택은 시간이나 진행도로 한다. 반복은 주기 시간, 한 번 재생은 진행도다.
  - 공유 카운터(`boss_sprite_frame`·`boss_hit_frame`·`boss_result_frame` 등)는 다른 보스도 쓰므로 바꾸지 않는다.
- `_draw`·`_process`·첫 전투 프레임에서 할당, 이미지 스캔, 아틀라스 자르기, 동기 로드를 하지 않는다. 칸 사각형 계산만 한다.
  - 새 텍스처는 기존 소유자 경로(부트·스테이지 진입 프리웜)로 올린다.
  - 전환·부트 프리웜 스모크로 확인한다.
- 임포트: BPTC VRAM(`compress/mode=2`, 밉맵 끔). 홍련 v3 `.import` 의 `[params]` 를 그대로 쓴다. 전투 VRAM 합계를 보고한다(홍련 v3 28.1MB).
- ★공 접촉 시계 추론 함정
  - `godot/scripts/core/battle_update_effects_sprite_context_builder.gd` 는 `boss_attack_sheet`(없으면 `boss_hit_sprite_sheet`)가 **정사각이고 512 이상이면** 공용 공 접촉을 16단계 × 0.045초로, 아니면 8단계 × 0.075초로 돌린다(`_is_4x4_boss_attack_sheet`).
  - `grid_for` 는 16칸이면 4x4, 25칸이면 5x5 정사각을 고른다. 그런 시트를 이 키에 넣으면 공 접촉 길이와 예측 접촉 창이 조용히 바뀐다.
  - 이 키로 들어가는 시트는 지금과 같은 모양 부류(비정사각)로 유지하거나, 고프레임 시트는 렌더러 자체 경로로만 그린다.
  - 이 공용 파일은 세 배치 모두 수정하지 않는다.
- 점수판 가림: 1920x1080 실창에서 윗 점수판이 보스 머리·귀를 가리는지 대조한다(옥토선자 +18px, 거미각시 +17, 홍련 +5 전례).
- 이어하기 화면
  - `boss_victory_sheet`(`battle_boss_sprite_paths` → `battle_resources` 결과 스펙)는 이어하기 화면이 4x2 로 자른다(`godot/scripts/core/defeat_continue_visual_projection.gd`: 2층만 8x8, 4층 이상은 1536x768 포털 계약).
  - 전투 승리 시트를 고격자로 바꾸면 이 키에 넣지 않는다. 홍련처럼 승리 반복에서 8장을 골라 4x2 포털 시트를 따로 만든다.
  - `godot/tests/battle_resources_boss_victory_result_specs_smoke.gd` 로 봉인한다.
- 결과 반응: 홍련 v3 계약을 기본으로 한다.
  - 점수 하나의 결과는 점수판 1.75초 안에 끝난다. 점수를 잃으면 선 채로 끝나고, 점수를 따면 웃음이 반복된다.
  - 판을 진 전리품 단계만 `SCOREBOARD_TOTAL_DURATION + 0.05` 뒤에 주저앉는다.
  - 결과 시계는 `boss_result_elapsed` 가 있으면 그것, 없으면 렌더러 시계를 쓴다. `boss_result_elapsed` 두 줄은 다른 레인 WIP 라 의존하지 않는다.
- 공 접촉 진행도
  - `boss_hit_progress` 는 옥토선자 WIP 가 공용 `godot/scripts/characters/boss_actor_animation_state.gd` 에 넣은 값이고, HF-O 가 착지를 맡는다.
  - HF-D·HF-Y 는 있으면 쓰고, 없으면 8단계와 단계 안 시계로 계산한다. 이 공용 파일은 수정하지 않는다.

### 0.7 공유 파일 소유 (착지 충돌 방지)

| 파일 | HF-D | HF-O | HF-Y |
| --- | --- | --- | --- |
| `godot/scripts/resources/battle_boss_sprite_paths.gd` | `DALJI_*` 줄 | 없음 | `STAGE3_MENHERA_*` 줄 |
| `godot/scripts/resources/battle_resources.gd` | 달지 스펙만 | 없음 | 3층 스펙만 |
| `godot/tests/battle_resources_boss_victory_result_specs_smoke.gd` | `1:` 줄 | 없음 | `3:` 줄 |
| `godot/scripts/characters/boss_actor_animation_state.gd` | 수정 금지 | `boss_hit_progress` 헝크 | 수정 금지 |
| `godot/scripts/stages/stage3/stage3_variant_boss_renderer.gd` | 없음 | alice(옥토선자) 줄만 | 없음 |
| `godot/scripts/core/battle_update_effects_sprite_context_builder.gd` | 수정 금지 | 수정 금지 | 수정 금지 |
| 소유 원장·아키텍처 등 공유 문서 | 자기 줄만 | 자기 줄만 | 자기 줄만 |

이 밖의 공유 파일을 바꿔야 하면 인계 절에 이유와 헝크를 적는다. 다른 배치 소유 줄은 HEAD 그대로 둔다.

### 0.8 검증 (자기 트리, 표준 래퍼, 래퍼 exit 과 마지막 줄을 인용)

1. `godot/tools/run_warning_scan.ps1 -Paths <바꾼 .gd 들>` 경고 0.
2. 집중 스모크(`godot/tools/run_smoke_tests.ps1`): 새·수정 스모크, 이 보스 렌더러·리소스를 읽는 기존 스모크 전부(검색은 `godot/tests/*.gd` 로 한정), 역(음성) 레그.
3. 반증: 규칙을 하나씩 깨뜨린 변형(격자, 시계, 스턴 우선순위, 경로, 발선, 포털, 공 접촉 시계 부류 등)을 스크래치 러너로 돌려 전부 RED 가 나야 한다. 개수와 목록을 보고한다(홍련 19/19).
4. `godot/tools/run_headless_load_check.ps1` 통과.
5. `git diff --check` 깨끗.
6. Vulkan 1920x1080 실창 캡처
   - F5 실전 진입으로 걷기·정지·공 접촉·돌진·회전·스턴(상태 스턴을 실제로 건다)·시전·점수 결과·전리품 패배·이어하기 실루엣을 찍는다.
   - 점수판 가림을 대조한다.
   - 확대판 GREEN 은 게임 배율 GREEN 이 아니다. 실배경·게임 배율로 판정한다.
7. 비교 영상: 현재 8칸과 고프레임을 같은 배율로 나란히 둔 60fps mp4. 저장소 밖 `D:/tmp/boss_highframe_20260927/<boss>/` 에 둔다.
8. VRAM: 새 시트 BPTC 합계와 옛 시트 대비.

### 0.9 사용자 게이트와 종료 신호 (`/goal` 구간 종료 조건)

- 게이트를 사용자 답 없이 넘지 않는다. 게이트에 닿으면 보드·영상 경로와 질문을 보고하고, 마지막 줄에 `HF-<X> GATE-A WAIT` 를 쓰고 멈춘다.
- 사용자가 답하면 같은 세션에서 이어 간다.
- 완료 조건을 모두 채우고 수락 보드를 보인 뒤 마지막 줄에 `HF-<X> READY <브랜치 tip SHA>` 를 쓴다. 사용자는 수락을 관제탑에 전한다. 수정 요청이 오면 같은 브랜치에 커밋을 더하고 새 SHA 로 다시 READY 를 쓴다.
- 막힘(도구·크레딧·환경)은 분류해 인계 절에 적고 다음 항목으로 간다.
  - 분류: A 환경, B 크레딧, C 생성 품질, D 런타임 결함, E 범위 밖
  - 같은 막힘이 3번이면 그 항목을 blocked 로 두고 보고한다.

### 0.10 커밋과 인계

- 격리 브랜치에 커밋한다(여러 번 가능). "커밋 금지"로 오독하지 않는다. 푸시·본 트리 착지·병합은 하지 않는다. 착지는 관제탑이 한다.
- 스테이징
  - 정확한 경로만 스테이징한다(`git add -A` 금지).
  - `raw_native`·스크래치·로그는 커밋하지 않는다.
  - 새 스크립트는 `.uid` 를 함께 커밋한다. 임포트 패스가 만든 다른 `.uid` 는 제외한다.
- 인계 = 트리 안 `docs/art_candidates/<boss>_highframe_20260927/README.md` 의 "관제탑 인계" 절. 적을 것:
  - 브랜치, tip SHA
  - 바꾼 파일(공유 파일은 헝크 요약), 본 트리 WIP 에서 가져온 파일
  - 크레딧, 게이트 결정
  - 검증 명령과 마지막 줄, 반증 표, VRAM
  - 알려진 한계
- 보스 계약 문서(`docs/sprites/...`)를 새 시트 기준으로 갱신한다.

---

## 1. HF-D 달지 (1층)

### 1.1 현재 상태 (HEAD `932038896` 기준, 달지 렌더러는 본 트리 WIP 없음)

- 렌더러 `godot/scripts/stages/stage1/stage1_boss_actor_renderer.gd`
  - 각시탈·포도대장 변형과 같이 쓰는 파일이다(1,022줄).
  - 달지 분기 `_select_dalji_sheet`: 시트는 context 의 `boss_*_sheet`(`battle_resources` 가 `battle_boss_sprite_paths.DALJI_*` 로 채움)이고, 칸은 context 카운터다(`boss_result_frame`, `boss_whip_post_stun_frame`, `active_item_boss_stun_frame`, `boss_dash_frame`, `boss_paengi_top_whip_frame`, `boss_whip_frame`, `boss_hit_frame`, `boss_sprite_frame`, `boss_idle_frame`).
  - 돌진은 왼쪽일 때 런타임 반전한다. 회전 시트는 로드만 되고 분기가 없다.
- 시트
  - 걷기 좌/우 v15: AutoSprite 16칸, 344x384. 왼쪽은 오른쪽 원본을 칸별 거울로 구운 것이다. 달지는 옆으로 달리는 문서화된 예외 보스이고 런타임 반전을 쓰지 않는다.
  - 팽이 채찍 v2: AutoSprite 32칸, 8x4/512, P 팔레트 내보내기. 채찍 선은 칸별 채찍 끝 좌표 `PAENGI_STICK_TIP_SOURCE_POINTS`(`stage1_dalji_spinning_top_renderer.gd`)에 붙는다.
  - 나머지 8장(정지·공 접촉·돌진·회전·승리·패배·스턴·상모 채찍): 옛 Gemini 8칸, 384x512. AutoSprite take 가 없어 새로 만들어야 한다.
- AutoSprite: 걷기 기준 캐릭터 `cmosppixk00388czerl48g9uq`(오른쪽 걷기 시트 `cmosrz9s80057w35afdce07ro`). 결과 화면 Live2D(`cmoy31zgz005ii79yc7iya8wl`)는 범위 밖이다.
- 문서: `docs/sprites/stage1_dalji.md`(표·런타임 매핑·회귀 점검), 옛 출처 `docs/sprites/legacy_accepted_sheet_archive.md`.
- 화풍: 9/27 수묵수채 감사에서 달지는 RGBA 풀컬러지만 원본 자체가 굵은 도트로 판정됐다. 사용자는 3층 포웅귀를 칠한 치비로 바꾸기로 했다.

### 1.2 게이트 A: 기준 자세 화풍 (모션 생성 전, 크레딧 12 이하)

- 두 안을 1층 실전 크기로 보인다.
  - 1안: 현재 달지 캐릭터 그대로의 기준 자세.
  - 2안: `generate_pose` 화풍 변환(부록 B)으로 칠한 치비.
- 보드: F5 1층 실진입 Vulkan 1920x1080 에서 현재 v15 걷기와 두 안을 1:1·2배로 나란히 두고 원화를 붙인다.
- 질문: "어느 안으로 달지 고프레임 세트를 만들까요?" 2안이면 1층 변형 각시탈·포도대장(도트 계열)과 화풍이 갈린다는 점을 함께 적는다.
- 마지막 줄 `HF-D GATE-A WAIT`.

### 1.3 범위 (게이트 A 뒤)

- 걷기 좌/우: 옆으로 달리기를 유지하고 좌우를 따로 둔다. 거울은 칸별로 굽는다(스킬 §13.1.1).
  - 1안이면 v15 take 를 native 로 다시 받아 고프레임으로 만든다.
  - 2안이면 새로 만든다.
- 정지.
- 공 접촉: 예측 접촉 정점 계약(스킬 §8.4.1)과 공 접촉 시계 부류(§0.6 함정)를 유지한다.
- 돌진: 좌우를 따로 두고 런타임 반전을 쓰지 않는다.
- 회전: 새로 연결한다(방향 전환 한 바퀴).
- 스턴: §0.5 표정 규격.
- 승리·패배: 홍련 v3 결과 계약. 이어하기용 4x2 포털 시트를 따로 둔다.
- 상모 채찍(whip).
- 팽이 채찍(32칸)
  - 1안: native 재포장만 한다. 같은 32프레임을 매칭하고 채찍 끝 좌표가 그대로인지 확인한다.
  - 2안: 새로 뽑고 채찍 끝 좌표를 다시 잰다.
- 렌더러
  - 달지 분기를 홍련 v3 방식(자체 경로 상수 + `MOTION_GRIDS` + 시계·진행도)으로 바꾼다.
  - 스킬 상태가 주는 신호(상모 채찍, 팽이, 돌진, 채찍 후 경직 `boss_whip_post_stun_*`)는 진행도로 받아 칸으로 바꾼다.
  - 각시탈·포도대장 분기와 공용 상수는 그대로 둔다.
- 새 도구 `godot/tools/prepare_stage1_dalji_highframe_sprites.py`, 새 에셋 폴더 `godot/assets/sprites/stage1/dalji/` 아래 새 버전 이름.

### 1.4 함정

- 1층 파일 다수(스킬 상태·HUD·배경 등 `stage1_*`)에 본 트리 WIP 가 있다. HEAD 기준으로만 작업하고, 스킬 상태 파일 수정이 필요하면 최소 헝크로 하고 보고한다.
- `battle_update_effects_sprite_context_builder.gd` 가 달지 걷기 시트가 있으면 `boss_sprite_frame` 을 16칸 × 0.05초로 돌린다. 고프레임 걷기는 렌더러 자체 시계로 그린다.
- 스모크 후보: `dalji_vision_chosik_smoke`, `stage1_dalji_result_sprite_smoke`, `stage1_dalji_spinning_top_stagger_smoke`, `active_item_holy_barrier_dalji_whip_smoke`, `battle_resources_boss_victory_result_specs_smoke`, `defeat_continue_scene_render_capture_smoke`, 1층 리소스·전환 프리웜 스모크, 각시탈·포도대장 렌더러 스모크(역 레그).

### 1.5 완료 조건 (전부 충족해야 READY)

1. 트리 준비 `SETUP_OK` 와 임포트 패스 통과.
2. 게이트 A 사용자 선택 기록.
3. 걷기 좌/우·정지·공 접촉·돌진 좌/우·회전·스턴·승리·패배·상모·팽이 고프레임 시트. 모션마다 native 서로 다른 프레임 전부, 색 게이트(원본 프레임 + 결과 칸) 통과, 매니페스트와 전 칸 contact 보드.
4. 렌더러 달지 분기: `MOTION_GRIDS` + 시계·진행도, 스턴 최우선, 회전 연결, 각시탈·포도대장 무변경(스모크로 확인).
5. 이어하기 4x2 포털과 결과 스펙 스모크, 공 접촉 시계 부류 유지 봉인.
6. §0.8 검증 전 항목.
7. `docs/sprites/stage1_dalji.md` 갱신, 후보 README 관제탑 인계 절.
8. 격리 브랜치 커밋, 수락 보드 제시, 마지막 줄 `HF-D READY <SHA>`.

---

## 2. HF-O 옥토선자 (3층 변형 `alice`)

### 2.1 현재 상태

- HEAD 에는 옥토선자 스프라이트 연결이 없다. `stage3_variant_boss_renderer._draw_alice` 가 절차 타원 폴백을 그린다. 9/13 연결과 9/26~27 작업이 전부 본 트리 WIP 다.
- 본 트리에서 읽어 올 것
  - 미추적 파일
    - `godot/scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd`(+`.uid`): v3, `MOTION_GRIDS`, 384 칸, DRAW 144, 앵커 (187.5, 333), `GROUND_OFFSET_Y` 94, `is_ready()`
    - `godot/tests/stage3_oktoseonja_sprite_smoke.gd`
    - `godot/tools/prepare_stage3_oktoseonja_highframe_sprites.py`
    - `godot/tools/stage3_oktoseonja_sprite_visual_qa.gd`, `godot/tools/run_stage3_oktoseonja_sprite_visual_qa.ps1`
    - `docs/sprites/stage3_oktoseonja.md`, `docs/sprites/stage3_oktoseonja_application_report.md`
    - `docs/art_candidates/oktoseonja_lively_20260926/`(README·raw·raw_native·보드; raw 는 커밋하지 않음)
    - `godot/assets/sprites/stage3/oktoseonja/v3/`(11장, 도트 고프레임, 착지 보류 중)
  - 수정 헝크
    - `stage3_alice_boss_state.gd`: 스프라이트 시계 헝크 전부(모두 옥토선자 레인)
    - `stage3_variant_boss_renderer.gd`: 옥토선자와 포웅귀가 섞여 있다. 옥토선자 줄만 가져온다. `OktoseonjaSpriteRenderer` preload, `oktoseonja_sprite_renderer`·`_oktoseonja_sprites_prewarmed` 변수, prewarm 단계(포웅귀 단계 없이 끝에서 `true`), alice 상태 오버레이 오프셋, `_draw_alice` 첫 두 줄.
    - `godot/scripts/characters/boss_actor_animation_state.gd`: `boss_hit_progress` 헝크 전부
- 가져오지 않는 것
  - 포웅귀: `stage3_poungui_*`, `stage3_teddy_bear_boss_state.gd`, `poungui/v1` 에셋, 포웅귀 스모크. 포웅귀는 기준 자세 보드 수락을 기다리는 별도 레인이다.
  - 경화수월 컷인 레인: `stage3_oktoseonja_mirror_cutin_renderer.gd`, `stage3_actor_renderer.gd` 의 컷인 헝크.
  - 3층 바닥 레인: `stage3_playfield_texture_cache.gd`.
  - `oktoseonja/v1`(9/13, 이미 로드하지 않음).
- AutoSprite: 현 캐릭터 `cmuigls4p0005pdhe5pv30n0n`(도트풍 원화), 정면 한발 자세 `cmuigme5g000p489iya6mtv5r`, 11개 take(walk=skip·idle·hit·mirror_cast·rabbit_cast·dash_left·dash_right·turn·victory·defeat·stun).
- 사용자 결정(9/27): "옥토선자도 같은 칠한 치비로 바꿀 예정이니 지금 옥토선자 시트는 커밋 보류."
  - 화풍 기준은 포웅귀 2안 칠한 치비다. 본 트리 `docs/art_candidates/poungui_lively_20260927/` 의 `poungui_painted_identity_upload_v1.png`, `poungui_front_step_painted_v1.png`, `poungui_coin_eye_step_painted_v1.png` 를 참고한다(읽기만).
  - 변환 프롬프트는 부록 B.
- 현 v3 스턴은 9/27 표정 규격 전에 만든 것이라 규격을 다시 확인해야 한다.

### 2.2 게이트 A: 칠한 치비 기준 자세 (크레딧 15 이하)

1. 현 캐릭터에 `generate_pose` 로 화풍만 바꾼다(부록 B).
   - 정체성 목록: 흰 토끼 얼굴과 진홍 눈, 분홍 안감 긴 토끼 귀, 산호·진주 관과 비취, 민트 저고리, 물결·산호 무늬 남색 치마, 빨간 고름, 나막신, 한 손의 둥근 청동 달거울.
2. 흰 배경을 테두리에서 이어진 부분만 투명하게 한다. 1024 캔버스에 64% 채움으로 새 캐릭터로 올린다(`request_upload_url` → 업로드 → `upload_character`, isHumanoid).
3. 새 캐릭터에서 정면 한발 기준 자세를 만든다.
4. 보드: F5 3층 옥토선자 실진입 Vulkan 1920x1080 에 다음을 나란히 둔다.
   - 현 v3 도트 고프레임과 새 칠한 자세(같은 몸 키·발 위치) 1:1·2배
   - 포웅귀 2안(화풍 일치 확인)
   - 점수판 대조
5. 질문: "칠한 치비로 11모션 고프레임을 새로 만들까요, 아니면 현 v3 도트 고프레임을 스턴 규격만 고쳐 마무리할까요?"
6. 마지막 줄 `HF-O GATE-A WAIT`.

### 2.3 범위 (선택에 따라)

- 칠한 치비를 고르면 11모션을 새 기준 자세로 다시 만든다.
  - 걷기(토끼 폴짝), 정지, 공 접촉(거울 섬광), 경화수월 시전, 옥토비탄 시전(발사 칸 = 투사체 생성 순간), 돌진 좌/우, 회전, 승리, 패배, 스턴.
  - 새 버전 폴더(예: `godot/assets/sprites/stage3/oktoseonja/v4_painted/`)에 둔다.
  - 렌더러는 `ASSET_ROOT`·`MOTION_GRIDS`·앵커만 바꾸고 구조는 그대로 쓴다.
- v3 유지를 고르면 스턴만 규격대로 다시 만들고(부록 A), 나머지 v3 를 착지 준비한다.
- 어느 쪽이든 한 착지 단위로 이 브랜치에 담는다(포웅귀 제외). 착지되면 HEAD 에서 처음으로 옥토선자가 스프라이트로 그려진다.
  - 9/13 연결
  - 앨리스 스프라이트 시계
  - `boss_hit_progress`
  - 변형 렌더러의 옥토선자 줄
  - 스모크·QA 도구·계약 문서

### 2.4 함정

- 윗 점수판이 가운데 레인을 `boss_pos.y + 13` 까지 덮어 귀가 가려진다(9/26 발 +18 로 해결). 새 그림 비례로 다시 대조한다.
- 공 접촉
  - 3층 리소스에 연묘 공격 시트가 있어 `boss_has_hit_sprite` 가 true 이고, 그래서 공용 예측 공 접촉(8 × 0.075)이 앨리스에도 돈다.
  - HF-Y 가 3층 공격 시트 경로를 바꾸므로, 이 부류가 유지되는지 스모크로 확인한다(§0.6 함정).
  - 물리 update 문맥에는 `boss_dash_active` 가 없어서, 회전 취소는 렌더러 우선순위로만 가린다.
- 9/26 `variant_boss_ball_path_snapshot_smoke` RED(앨리스 거울 배너 타이머)가 옥토선자 WIP 쪽으로 기록돼 있다. 이 브랜치에서 재현하고 판정해 수리한다.
- 포웅귀 헝크가 섞인 파일을 통째로 복사하지 않는다. HEAD 블롭에 옥토선자 헝크만 얹는다.
- `boss_hit_progress` 는 공용 파일 변경이다. 이 값을 쓰는 다른 보스 스모크를 역 레그로 돌린다(9/27 v3 때 6종 GREEN 기록, 홍련 visual shell 포함).

### 2.5 완료 조건 (전부 충족해야 READY)

1. 트리 준비 `SETUP_OK` 와 임포트 패스 통과.
2. 게이트 A 사용자 선택 기록.
3. 선택한 세트의 11모션 고프레임 시트(또는 v3 + 새 스턴). native 서로 다른 프레임 전부, 색 게이트 통과, 매니페스트와 전 칸 contact 보드.
4. 9/13 연결, 시계, `boss_hit_progress`, 변형 렌더러 옥토선자 줄. 포웅귀·컷인·바닥 헝크가 0이어야 한다.
5. `variant_boss_ball_path_snapshot_smoke` 판정·수리, 옥토선자 스모크 갱신, 공용 공 접촉 파일 역 레그.
6. §0.8 검증 전 항목.
7. `docs/sprites/stage3_oktoseonja.md` 갱신, 후보 README 관제탑 인계 절.
8. 격리 브랜치 커밋, 수락 보드 제시, 마지막 줄 `HF-O READY <SHA>`.

---

## 3. HF-Y 환묘연묘 (3층 기본 보스, 호환 id `menhera`)

### 3.1 현재 상태

- ★반쪽 착지 결함
  - 렌더러 `godot/scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd` 는 HEAD 에 있고 연묘 8칸 시트 10장을 직접 가리킨다.
  - 그런데 그 시트들(`godot/assets/sprites/stage3/yeonmyo/stage3_yeonmyo_*_8f_*_4x2.png`)과 제작 매니페스트는 한 번도 커밋되지 않았다. 깨끗한 체크아웃에는 3층 보스 그림이 없다.
  - 이 배치의 착지가 이 결함도 닫는다.
- 렌더러 (819줄)
  - 8칸 4x2/512, 칸별 알파 bbox 메타데이터(`FRAME_SOURCE_METADATA`), 시전·던지기 고정 합집합 크롭, `BODY_SCALE_LOCK_KEYS`.
  - 정지 시트가 없다. 멈추면 걷기 0번 칸이다.
  - 스턴 시트가 없다. 별 오버레이와 감전 떨림만 있다.
  - 회전은 0.08초 유지 뒤 7칸.
  - 공 접촉은 F5 정점에서 0.12초 유지한다.
  - 저주 상자 던지기는 진행도 0.5 에서 상자가 출발한다(`_curse_chest_throw_frame`).
  - 눈물비 시전은 진행도로 칸을 고른다.
  - overdrive 잔상, 붉은 덧그리기, soul snapshot 이 같은 포즈를 다시 그린다.
- AutoSprite: 본 트리 미추적 `godot/assets/sprites/stage3/yeonmyo/stage3_yeonmyo_production_manifest.json`
  - 캐릭터 `cmsa7ivsp001ow1fhja72fok5`
  - 정면 한발 자세 `cmsa7xhbk004p29xkt5gyqs86`, 눈물비 시전 자세 `cmsbi456r004gb1kycb2iqwg3`, 저주 상자 던지기 자세 `cmsbivf1s0035289zcpb9hntc`
  - 채택 take
    - walk_right `cmsa82gge006sqd1pa1v782ll`
    - walk_left `cmsa86v9n0010xkqiaijrl6jn`
    - tearfall_cast `cmsbi8jju000atiwecpvvn00f`
    - curse_chest_throw `cmsbiztga004i11mdkkshkece`
    - 공 접촉 합성: v2 `cmsa8cuw5000gprwyq3ahyhqo` 프레임 1-4 + v3 `cmsa8h2ds008729xkv141i8vq` 프레임 0·3·6·7. v2 프레임 5-6 은 큰 발 잘림으로 뺐다.
    - dash_right `cmsa8csy5003uxkqi4gebqths`
    - dash_left `cmsa8c2b2008punybxp4vo3kj`
    - turn `cmsa8cnh3006dw1fh1gjyb8bf`
    - victory `cmsa8brl7008funyb6y7udx9w`
    - defeat `cmsa8bitw0031xkqik7u60wc6`
- 기준 원화는 51,076색(RGBA)인데 시트는 214색(P 흔적)이다. native 재내보내기만으로 풀컬러 고프레임이 된다.
- 사용자 기준: 홍련 리메이크를 "환묘연묘처럼 생동감있고 자연스럽게" 로 요청했다. 연묘 모션은 기준점이므로 성격을 바꾸지 말고 프레임만 늘린다.
- 본 트리 WIP
  - `battle_boss_sprite_paths.gd` 3층 줄: menhera → yeonmyo 8칸, 미착지
  - `battle_resources_boss_victory_result_specs_smoke.gd` `3:` 줄
  - 미추적 스프라이트 스모크 `stage3_tearfall_cast_sprite_smoke.gd`, `stage3_curse_chest_throw_sprite_smoke.gd`
  - 미추적 QA `stage3_tearfall_cast_visual_qa.gd`, `stage3_curse_chest_throw_visual_qa.gd`
  - 제작 매니페스트
  - `stage3_yeonmyo_stationary_cast_smoke.gd` 는 보스 AI·스킬 행동 스모크(다른 레인 WIP 의존)라 범위 밖이다.
- 연묘 렌더러·시트를 읽는 추적 스모크: `boss_hit_flash_visual_smoke`, `playfield_draw_transform_retention_pixel_smoke`, `stage3_map_port_smoke`, `stage3_shared_render_quality_lod_smoke`, `active_item_boss_skill_cooldown_pause_smoke`, `battle_resources_boss_victory_result_specs_smoke`. 일부는 본 트리 WIP 가 있으니 HEAD 기준으로 고친다.

### 3.2 게이트

화풍 게이트가 없다. 스턴 눈은 X자를 기본으로 한다(사용자가 홍련에서 X 선택). 최종 수락 보드만 있다.

### 3.3 범위

- native 재내보내기(크레딧 0)로 10개 take 를 고프레임으로 만든다.
  - 걷기 좌/우, 눈물비 시전, 저주 상자 던지기, 공 접촉, 돌진 좌/우, 회전, 승리, 패배.
  - 공 접촉은 두 take 의 native 구간을 잘림 없이 잇는다. 이음이 튀면 새 take 1개(5크레딧)로 바꾼다. 어느 쪽이든 정점 칸과 유지 시간 계약을 지킨다.
- 새로 만들 것(크레딧 50 이하)
  - 스턴: 정면 한발 자세에서 X자 눈 기절 자세를 만들고 loop 로 뽑는다(부록 A).
  - 정지: 정면 숨쉬기 loop(raw_prompt). 멈춘 채 걷기 0번 칸을 쓰는 대신이다.
- 렌더러: 홍련 v3 방식으로 다시 짜되 연묘 고유 계약을 지킨다.
  - 눈물비 시전 진행도.
  - 상자 출발 = 진행도 0.5. 발사 칸이 그 순간과 맞아야 한다.
  - 공 접촉 정점과 유지.
  - 회전 유지 뒤 재생, 멈춤 판정과 0.12초 해제.
  - 칸별 bbox 메타데이터 대신 한 카메라·한 배율·발 앵커로 포장한다. 상수가 필요하면 매니페스트에서 생성한다.
- 경로
  - `battle_boss_sprite_paths.gd` 3층 5줄을 새 시트로 바꾼다. 승리는 4x2 포털, 공격은 공 접촉 시계 부류를 유지한다(§0.6).
  - 결과 스펙 스모크 `3:` 줄.
- 옛 8칸 시트와 옛 매니페스트는 커밋하지 않고 새 버전만 커밋한다.
- 본 트리 미추적 스프라이트 스모크 2종과 QA 2종은 HEAD 코드만으로 돌아가면 가져와 새 시트 기준으로 고쳐 같이 커밋한다. 다른 레인 WIP(스킬 상태 등)가 있어야 돌아가면 가져오지 않고 E 로 기록한다.
- 새 도구 `godot/tools/prepare_stage3_yeonmyo_highframe_sprites.py`, 새 계약 문서 `docs/sprites/stage3_yeonmyo.md`.

### 3.4 함정

- HF-O(옥토선자)가 3층 공격 시트에서 나온 `boss_has_hit_sprite` 와 공용 공 접촉 시계에 기댄다. 공격 키를 없애거나 정사각 시트로 바꾸면 옥토선자 공 접촉이 꺼지거나 길이가 바뀐다.
- 3층 결과 화면(스테이지 클리어) 연묘 Live2D 시트(추적됨)와 연묘 상자 아트(`yeonmyo/chests/`, 다른 레인)는 범위 밖이다.
- overdrive 잔상·붉은 덧그리기·soul snapshot 이 새 칸 선택과 같은 칸을 그리는지 확인한다.

### 3.5 완료 조건 (전부 충족해야 READY)

1. 트리 준비 `SETUP_OK` 와 임포트 패스 통과.
2. 10개 take 고프레임과 새 스턴·정지 시트. native 서로 다른 프레임 전부, 색 게이트 통과, 매니페스트와 전 칸 contact 보드.
3. 렌더러: `MOTION_GRIDS` + 시계·진행도, 스턴 최우선, 정지 연결, 시전·상자 출발·공 접촉 정점 계약 유지.
4. 3층 경로 5줄(4x2 승리 포털·공 접촉 시계 부류), 결과 스펙 스모크, 가져온 스프라이트 스모크·QA 갱신(못 가져온 것은 E 기록).
5. 깨끗한 체크아웃에서 3층 보스 시트가 전부 로드된다(반쪽 착지 결함 해소). 헤드리스 로드와 스모크로 증명한다.
6. §0.8 검증 전 항목.
7. `docs/sprites/stage3_yeonmyo.md`, 후보 README 관제탑 인계 절.
8. 격리 브랜치 커밋, 수락 보드 제시, 마지막 줄 `HF-Y READY <SHA>`.

---

## 부록 A. 스턴 프롬프트 틀 (홍련 채택 X자 눈)

`generate_pose`, 이름 "Dizzy X Stun":

```
Same exact character and design, same <STYLE> style, outlines and palette. Full body, STRICTLY facing the camera/player, torso and face square to the camera. <SUBJECT> is knocked dizzy in a cartoon way: both eyes turned into bold dark X-shaped eyes (knocked-out X marks), mouth hanging wide open in a blank dazed soul-leaving stare with the tip of the tongue slightly sticking out, eyebrows raised helplessly, head tilted and lolling to one side, body leaning off-balance on wobbly buckled knees, arms dangling loosely, <PROP STATE>. Keep the same size in frame with generous empty margin. No stars, no birds, no halo, no motion lines, no text, no profile, no 3/4 turn, no motion blur.
```

`generate_spritesheet`: turbo, `raw_prompt: true`, `loop: true`, `first_frame_pose_id` = `last_frame_pose_id` = 위 자세. 600자 이하.

```
2D game sprite, camera locked straight-on, body and face square to the camera, never turning. <SUBJECT> is knocked dizzy: X-shaped eyes stay crossed out, mouth hanging open with the tongue out in a blank dazed stare. <It> wobbles side to side on buckling knees, nearly tipping over, head lolling in a slow circle, arms dangling, <PROP>, <HAIR/EARS> swaying loosely. A continuous woozy sway back to the starting pose. Whole body in frame, feet on one ground line. No stars, no motion lines.
```

## 부록 B. 칠한 치비 화풍 변환 틀 (포웅귀 2안 "Front Step Painted")

`generate_pose` 를 기존 기준 캐릭터에 쓴다. `create_character` 로 글만 주면 얼굴이 커지고 목이 사라진다(거미각시 탈락 사례).

```
Repaint this exact character in a new art style, keeping identity, proportions, costume and the same front-step pose: stylized hand-painted 2D game art for a Korean Joseon folklore fantasy world, soft painterly texture with slight watercolor-like softness, large color masses, simple light and shadow shapes, softly blended shading, clean readable silhouette, restrained detail; a soft painted chibi, NOT pixel art, no stair-stepped pixel outlines. Character: <IDENTITY LIST>. Full body, strictly facing the camera, one foot planted and the other knee softly lifted mid-step, torso and face frontal, <ATTITUDE>. Same size in frame with generous margin. Muted natural colors, no photoreal texture, no 3D gloss, no text.
```

변환 원화는 흰 배경을 테두리에서 이어진 부분만 투명하게 한다(안쪽 흰 면에 구멍 금지). 발에 붙은 그림자는 발 높이 띠의 밝은 회갈색으로 배경을 이어 지운다(포웅귀 사례). 1024 캔버스 64% 채움 새 캐릭터로 올린 뒤 그 캐릭터에서 자세를 만든다. 공통 화풍 문서는 `docs/art/art_direction.md`.
