# 지시문 GS — 빙혼비격 순간이동 앵커 파리티 수리 (좌상단→중심)

발행: 2026-09-01 관제탑. 기준선: `da0d66cc1` 이후 최신 HEAD. 격리 브랜치.
본 트리 편집·통합·푸시 금지. **밸런스 조정(read-failure 부여·대쉬 너프 등)은
이 지시문 범위 밖** — 수리·재측정 보고 후 관제탑이 별도 결정한다.

## 배경 (확정 결함)

- 원본: `pingfighter.py` Phase 3은 `boss_cx = BOSS.centerx`(**보스 중심**)
  기준으로 `±randint(250,400)` 지점에 순간이동한다.
- 현행: `godot/scripts/characters/smasher_ghost_shot_state.gd`
  `_schedule_final_teleport()`(294~297행)는 `context["boss_pos"]`(**패들
  좌상단** — `battle_update_boss_ai_context_builder.gd`의 boss_center_x 환산
  주석으로 확증)의 `.x`에 거리를 더한다. 패들 폭 100 기준 **앵커가 중심에서
  -50px 이탈**: 우측 순간이동은 중심 기준 200~350px(압축), 좌측은
  300~450px(과다)로 비대칭. fallback `Vector2(380,60)`은 중심값이라 의미도
  혼재. 최초 포팅부터 존재. GRT-052(패들-상대 오프셋 포팅 트랩) 계열,
  판정 규율은 GRT-053.
- clamp 경계도 상이: 원본 `[BALL_RADIUS, WIDTH-BALL_RADIUS]`(≈14.3/745.7)
  vs 현행 `[35, 725]`.

## GS-1 — 앵커 수리 (중심 기준 복원)

- `_schedule_final_teleport`의 기준점을 **보스 패들 중심**으로 수정.
  context에 중심 환산 재료(`boss_paddle_width` 등)가 없으면 실 생산
  호출 체인(볼 경로 context)에 키를 공급하라 — 형제 소비자 회귀 금지.
- fallback 값도 중심 의미로 통일하고 주석으로 명시.
- ⚠`feedback_parity_restore_design_decision_check`: 좌상단 기준이 기록된
  설계 결정인지 먼저 대조하라(현재까지 발견된 기록 없음 — 없으면 결함 확정).

## GS-2 — clamp 경계 파리티 판정

- `[35, 725]` vs 원본 `[14.3, 745.7]` 차이의 기록된 결정 여부를 대조.
  기록이 없으면 원본 경계로 정본화하고, 의도적 차이면 이유를 코드 주석과
  이 문서 후속 보고에 남겨라.

## GS-3 — 생산 경로 씰 + 재측정

- **RED 반증 필수**: 수정 전 코드로 "우측 순간이동의 중심 기준 실거리
  < 250px 발생"을 실 생산 호출 경로(볼 경로 → `apply_ghost_shot_motion` →
  `_schedule_final_teleport`) 관통으로 실증한 뒤, 수정 후 GREEN(양측 250~400
  보장·대칭)으로 뒤집어라. 함수 직접 호출 단독은 불충분(GRT-048/053).
- 씰 CI/pre-push 락스텝 등재(현 308).
- **가드율 재측정**: 수리 후, 실 컨텍스트에 가깝게(가능하면 2.6초 난무
  프리앰블 포함) 대쉬 ON/OFF × clamp 발생/비발생 레그를 분리해 리그별
  가드율을 보고하라. ⚠격리 브랜치(HEAD)에는 본 트리의 boss_ai_state.gd
  WIP(+245/-9, 간파대쉬 등)가 없다 — 재측정 수치가 라이브 체감과 다를 수
  있음을 보고에 명시할 것.

## 완료 기준

표준 게이트(경고 스캔 focused·헤드리스 로드·diff --check), 씰 RED→GREEN
증거, 락스텝, 재측정 표, 격리 후보 커밋 제출 후 대기.
