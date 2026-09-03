# 지시문 R5-A1 — 스테이지2 보유상태 오너 6종 착지 (26대상)

- 발행: 관제탑 2026-09-04. 기준 HEAD `b706e3db4` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a1_<HEAD7>` (브랜치 `codex/r5a1-stage2-owner-20260904`).
- 금지: 본 트리 편집·통합·**푸시**. 사용자 실창·에디터 종료 금지.
- **격리 브랜치에는 커밋하라.** 반송돼도 커밋본이 남아야 다음 배치가 잇는다.

## 확정 진단

`c2cc477a6` 가 스테이지2 상태-소유권 리팩터의 **소비자 절반만** 착지시켰다.
`stage2_pillar_background.gd` 와 코디네이터 15종은 커밋됐는데, 오너 6종은 HEAD 에서
여전히 **static 헬퍼 전용**이다. 그런데 커밋된 코드는 그것들을 `.new()` 로 만들어
보유 인스턴스로 몬다.

```
ambient_state.reset / ensure_layout / advance_ambient
rock_state.rocks / next_id / claim_next_id / append_rock
rage_state.reserve_crisis / start / ai_mode
rustle_state.ensure_layout / sample_paddle_motion
water_visual_state.reset / advance / append_splashes
chaos_rock_state.reset / refresh / queue_absorbed_entry
```

`Stage2PillarBackground._init()` 이 첫 호출에서 중단되므로, 그 배경을 구성하는
**모든 테스트가 반쯤 만들어진 채 죽는다.** 26건이 그래서 RED 다.

## 선행 시도가 21/26 에서 멈춘 이유 — 잔여 5건의 짝을 관제탑이 찾았다

이전 후보(22파일)는 21/26 까지 갔다. 남은 5건은 **22파일 밖의 짝**을 요구한다.

| 잔여 | 원인 | 짝 |
|---|---|---|
| `stage2_starpoint_coordinator` | stage module catalog 미등록 | `godot/scripts/resources/gameplay_stage_module_catalog.gd` **더티(+84/-0)** |
| `stage2_starpoint_runtime_state` | 같음 | 같음 |
| `stage2_rock_query` | "background source should call rock query directly" | 위임 스모크 갱신본(더티) |
| `stage2_crisis_rock_wall_payload_factory` | crisis-wall 발동 점수 리터럴이 4 → 6 으로 이동했는데 픽스처가 4 를 먹인다 | 픽스처 리터럴 갱신 |
| `stage2_router` | `soul_summon_art_skill_orb` `.ctex` 부재 | **환경 문제**. 자산은 본 트리에서 tracked·clean 이다. import 캐시 수화로 해소하라 |

## 착지 범위

### (1) 오너 6종 — `+426 / -0` 순수 추가

```
godot/scripts/stages/stage2/stage2_ambient_visual_state.gd
godot/scripts/stages/stage2/stage2_boss_rage_state.gd
godot/scripts/stages/stage2/stage2_chaos_rock_absorb_state.gd
godot/scripts/stages/stage2/stage2_rock_runtime_state.gd
godot/scripts/stages/stage2/stage2_rustle_state.gd
godot/scripts/stages/stage2/stage2_water_visual_state.gd
```

삭제가 0줄이다. 기존 static 헬퍼를 지우지 않고 인스턴스 API 를 **더한다.**
이 성질이 깨지면 후보가 잘못된 것이니 즉시 보고하라.

### (2) 카탈로그 등록 — ★헝크 분리 필수

`godot/scripts/resources/gameplay_stage_module_catalog.gd` 는 `+84 / -0` 이고
**두 레인이 섞여 있다.**

- **채택**: `stage2_*` 항목 14종
  (`stage2_boss_rage_coordinator`·`stage2_boss_rage_state`·`stage2_chaos_rock_absorb_coordinator`·
  `stage2_quake_coordinator`·`stage2_quake_runtime_state`·`stage2_rock_frame_coordinator`·
  `stage2_rock_interaction_coordinator`·`stage2_rock_lifecycle_coordinator`·`stage2_rustle_coordinator`·
  `stage2_rustle_state`·`stage2_starpoint_coordinator`·`stage2_starpoint_runtime_state`·
  `stage2_water_cannon_coordinator`·`stage2_water_fragment_player_hit_applier`)
- **제외**: `stage8_minotaur_*` 항목 전부. 별개 레인이며 이 배치의 씰이 요구하지 않는다.

각 `path` 가 가리키는 스크립트가 **HEAD 에 실재하는지 등록 전에 확인하라.**
없는 경로를 등록하면 반대 방향 반쪽-랜딩이 된다.

### (3) 테스트 갱신본

이전 후보의 16종 + 위임 스모크. HEAD 판은 리팩터 이전 위임 문자열과 리브랜드 이전
한국어 카피를 단언하므로 워크트리본이 필요하다. 대상 26종을 전부 돌려 표로 내라.

### (4) 착지 금지

**더티 stage2 렌더러 6종은 넣지 마라.** 이 배치의 어떤 씰도 요구하지 않는다.

## 요구

1. 격리 트리를 만들고 위 범위를 구성하라. 전수 SHA-256 대조표(본 트리본 기준).
2. **대상 26종 전/후 표.** GREEN 이 아닌 잔여는 관측된 첫 오류 원문과 소관 레인을 명시하라.
   범위를 임의로 넓히지 말고 **무엇이 더 필요한지만 보고하라.**
3. 카탈로그 헝크 분리 **적용 후 diff 를 보고서에 그대로 실어라.** 제외한 stage8 항목이
   정말 빠졌는지 관제탑이 눈으로 본다.
4. **형제 회귀.** `stage2_*` 접두 전수 + `stage3`~`stage8` 대표 스모크. 신규 RED 0 을 표로.
   카탈로그는 전 스테이지 공유물이므로 다른 스테이지가 깨지지 않았음을 반드시 보여라.
5. `.ctex` 부재는 소스 해시가 같은 기존 격리 트리의 import 캐시를 **작업 트리에만** 공급해
   해소하고 그 사실을 보고하라. 후보 manifest 에 넣지 마라. 헤드리스 `--import` 금지.
6. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 352 불변.
7. **격리 브랜치에 커밋하고 tip 을 보고하라.**

## 수용 기준

- 대상 26종 전/후 표. 잔여는 첫 오류 원문 + 소관 레인.
- 카탈로그 적용 후 diff, stage8 항목 부재 확인, 등록 경로 실재 확인.
- 오너 6종이 `-0` 삭제를 유지하는지 확인.
- 형제 신규 RED 0.

## 보고 형식

범위 대조표 / 26종 전후 표 / 카탈로그 diff / 형제 회귀 표 / 환경 수화 기록 / 후보 tip.
