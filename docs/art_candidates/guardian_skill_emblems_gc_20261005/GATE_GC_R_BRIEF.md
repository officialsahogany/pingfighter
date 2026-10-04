# 수호령 스킬 엠블럼 게이트 GC + 런타임 R: 두 장 다시 그리기 + 정식 카탈로그 (Claude 인계, 2026-10-05)

- **기준선:** 최신 HEAD 에서 새 격리 브랜치 `codex/guardian-skill-emblems-runtime-20261005`. 본 트리 편집·착지·푸시 금지.
- 지난 게이트: `GATE_GA_BRIEF.md`(규칙 1~8, 판 규격, 카탈로그 계약 원본), `GATE_GB_BRIEF.md`(규칙 9), `GATE_GB_RESULT.md`.

## GB 사용자 판정 (2026-10-05)

Claude 가 GB 후보 25장을 시험판 임시 카탈로그로 실제 1층 전투 화면(4K·1080p 원래 크기)에 띄웠다.
보드: `review_claude/GB_ingame_4k_charging.png`, `GB_ingame_4k_ready.png`, `GB_ingame_1080p_charging.png`.

- **수락(GB 새 그림 16장):** 수옥결계, 월각돌진, 백유영약, 벽력연환포, 천뢰반격, 지맥역류, 축신주, 용염토식, 비룡풍진, 목린변신, 홍사조종술 v2, 목우저주진, 백골호신진, 혼령분신술, 쌍혼소환, 황사진옥.
  - GA 수락분(남색 판, 5장, 재사용 2장)과 합쳐 25장 중 **23장 확정**이다.
  - 목린변신·목우저주진은 GB 자체 판정의 약한 장이었지만 사용자가 그대로 수락했다.
- **다시 그리기 2장(게이트 GC):** 백유연포, 귀각충.

## 1부. 게이트 GC: 두 장 다시 그리기

| id | 이름 | 무엇이 문제였나(게임 크기) | 다시 그리는 방향 |
|---|---|---|---|
| milkring_milk_shot | 백유연포 **v2** | 꼬리 달린 흰 방울 셋이 **올챙이**처럼 보인다(보기에 따라 민망한 오해). | **꼬리 없는 둥근 우유 방울 셋**이 크기를 줄여 가며 비스듬히 일렬로 난다. 광택 하이라이트로 액체임을 보인다. 속도선은 방울 뒤에 **떨어진 짧은 직선 2~3줄**로만 둔다(방울에 붙여 꼬리를 만들지 않는다). 첫 방울 앞에 작은 우유 튐을 둘 수 있다. |
| onimaru_headbutt | 귀각충 **v2** | 끝이 휜 붉은 뿔이 **고추**처럼 보인다. 충격 별은 작아서 안 보인다. | **도깨비 뿔 하나**: 굵은 원뿔이 위로 솟는다. **상아색 바탕에 끝으로 갈수록 붉고**, 가로 뿔 마디 2~3개를 둔다. 뿔 끝에 **큰 노란 충격 별**을 둔다. 녹색 꼭지·매끈한 붉은 몸통·휘어 늘어진 꼬리처럼 고추를 떠올리게 하는 것은 금지. |

- **오해 판독(새로 더함):** 1080p 22px·흑백에서 "무엇처럼 보이는가"를 장마다 한 줄로 적는다.
  - 백유연포: 올챙이·정자·음표로 읽히면 실패다.
  - 귀각충: 고추·당근·불꽃으로 읽히면 실패다.
- 그 밖의 충돌 짝: 백유연포 ↔ 보스 `cotton_throw`·`cotton_bomb`(솜뭉치), 귀각충 ↔ 월각돌진(은빛 초승달).
- 규칙: GA 규칙 1~8 + GB 규칙 9(주 형태 2px 이상). 규격·알파 청소·중심·원본 보존은 GA·GB 와 같다.
- 파일명은 `_imagegen_v2.png` 다. v1 은 지우지 않는다.
- 검수판:
  - GA 1~6 형식.
  - 같은 수호령 짝: 보얀소 두 장(백유영약 수락본 + 백유연포 v2).
  - v1·v2 나란히(4K·1080p·흑백).
  - 보스 충돌 짝.
- 후보 폴더: `docs/art_candidates/guardian_skill_emblems_gc_20261005/`(매니페스트에 두 장 + `alpha_bbox`).

## 2부. 런타임 R: 정식 카탈로그와 프리웜

Claude 의 게이지 런타임은 격리 브랜치 `claude/guardian-next-skill-gauge-20261004`(`7f9bf0032`, 미착지)에 있다.
게이지는 아래 고정 경로의 카탈로그를 프리웜 때 한 번 찾는다. 없으면 판 자리에 빛 띠를 그리고, 있으면 그대로 쓴다.
이번 R 은 그 카탈로그를 만든다. Claude 는 착지 때 두 브랜치를 합쳐 게이지 실창 QA 를 한다.

- **카탈로그(경로 고정):** `godot/scripts/lingpet/guardian_skill_emblem_catalog.gd`.
  - 보스 `scripts/stages/common/boss_skill_emblem_catalog.gd` 와 같은 정적 API 이름·인자·반환이다.
  - 게이지가 실제로 부르는 것: `peek_plate()`, `peek_emblem(skill_id)`, `get_symbol_alpha_rect(skill_id)`.
  - 함께 둘 것: `has_emblem`, `get_plate_inner_rect`, `get_plate_ring_anchor`, `prewarm_ids`, `prewarm_step`, 디버그 스냅샷.
  - peek 은 준비된 참조만 돌려준다(로더·파일 일 없음).
- **메타데이터:** 보스 `boss_skill_emblem_manifest.gd` 처럼 GDScript 메타데이터(그리기 경로에서 파일 읽기 없음) + 자산 폴더의 JSON 매니페스트.
- **자산:** `godot/assets/sprites/hud/guardian_skill_emblems/`.
  - 남색 판 1장 + 23장 + 1부의 v2 두 장 = 새 PNG 26장.
  - 재사용 2장(`monkeyring_banana_slice`·`monkeyring_wild_roar`)은 보스 문양 PNG 경로를 그대로 가리킨다. 복사본을 만들지 않는다.
  - id = 수호령 스킬 id 그대로다(카드 레일과 같은 id).
- **1부 두 장:** 사용자 수락 전이다. 런타임 매니페스트에 `user_accepted: false` 로 따로 표시한다.
  - 수락되면 Claude 가 착지 때 표시를 바꾼다.
  - 다시 그리게 되면 그 두 파일만 바꾼다.
- **임포트:** 보스 엠블럼과 같다(무손실, 밉맵, 밉맵 선형 필터 CanvasTexture 로 감싼다).
  - 에디터가 열려 있으면 headless `--import` 를 하지 않는다(AGENTS.md 임포트 규칙). 격리 트리 안에서만 임포트한다.
- **프리웜:** 전투 진입 로딩 공통 11단계(`battle_boot_resource_prewarm_controller`, 보스 엠블럼 바로 옆)에서 판 + 25장 전부를 한 단계에 한 장씩 준비한다.
  - 전투 중 알 부화·수호령 교체로 바뀌는 수호령도 바로 그려야 한다(수호령 카드 레일 그림도 같은 단계에서 전부 준비한다).
- **진입 로딩 예산(AGENTS.md):** 진입 경로에 일을 더하므로 `godot/tools/run_entry_loading_budget.ps1` 을 돌린다.
  - `read_mib`·`quiet_cpu_seconds` 변화를 결과에 적는다.
  - 예산 JSON 을 올려야 하면 올리지 말고 결과에 적는다(사용자 승인 사항).
- **씰(새 스모크, CI·pre-push 목록 락스텝 + 집중 스모크 인벤토리 통과):**
  - 카탈로그 id 25개 = `lingpet_catalog` 의 발동형(launch) 액티브 스킬 id 전부. 권한형 `baekrin_saddle` 은 제외.
  - 판 192x256, 문양 256x256, 매니페스트 `alpha_bbox` = 실제 알파 경계.
  - 프리웜 뒤 peek 이 null 이 아니고, peek 은 로드를 일으키지 않는다.
  - 재사용 2장의 경로 = 보스 문양 경로.
  - 반대 다리(프리웜 전 peek = null)와 반증(id 하나 빼기 → RED)을 둔다.
- **건드리지 않는다:**
  - Claude 게이지 파일(`lingpet_next_skill_gauge.gd`, `lingpet_egg_runtime.gd`, `boss_next_skill_presentation.gd`).
  - `lingpet_catalog.gd`(본 트리 WIP 가 크다).
  - 보스 판·보스 문양.

## 완료 조건 (전부 충족해야 끝)

1. GC: 백유연포 v2·귀각충 v2 를 만든다. 규격·알파·중심·원본 보존과 검수판(오해 판독 포함)을 갖추고, GC 후보 매니페스트를 쓴다.
2. R 자산·임포트: 26장 + 재사용 경로. 격리 트리에서 임포트를 확인한다.
3. R 코드: 카탈로그·GDScript 메타데이터·공통 11단계 프리웜.
4. R 씰: 새 스모크(반대 다리·반증 포함). CI·pre-push 목록과 집중 스모크 인벤토리를 통과한다.
5. 표준 관문(사설 프로젝트 기준, 결과 줄 포함):
   - 헤드리스 로드, 손댄 `.gd` 경고 검사(`-Paths`), `git diff --check`.
   - 진입 로딩 예산 실행 결과.
6. 격리 브랜치에 커밋한다(LFS 포인터·객체 확인).
7. 결과 문서 `D:/tmp/guardian_skill_emblems_20261004/GATE_GC_R_RESULT.md` 를 쓴다.
   - 커밋 SHA, 검수판 경로, GC 두 장의 규칙 1~9·오해 판독 자체 판정.
   - R 관문 결과 줄과 예산 변화.

막히면 막힌 항목을 분류해 결과 문서에 기록하고 다음 항목으로 넘어간다. 기록된 막힘은 끝난 항목으로 친다.

## 금지

- HEAD 착지·병합·푸시
- 본 트리 편집
- 보스 판·보스 문양 변경
- 수락된 23장 덮어쓰기
- Claude 게이지 파일·`lingpet_catalog.gd` 수정
- 예산 JSON 상향
- 새 이름·서사 문구
- imagegen 외 생성기
