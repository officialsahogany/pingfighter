# 지시문 세린 선풍각 락온 표식 — 활주 반경 원 + 공 마커 절차 FX (Claude 세션)

발행: 관제탑 2026-09-07. 짝 지시문(런타임 규칙·상태 필드): `docs/serin_whirlwind_kick_homing_codex_handoff.md`(Codex). 이 배치는
**표시만** 담당한다. 게임플레이 판정·유도·타격은 Codex 필드를 읽기만 한다.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `claude/serin-whirlwind-lockon-fx-20260907`(형제 트리 임포트 캐시 씨딩, 트리당 Godot 1개).
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고(반송이어도 커밋). 레인 플래그 있으면 Godot 게이트 대기.

## 읽는 상태 (Codex 가 `viper_skill_runtime` 에 노출, 없으면 `get()` 기본값으로 비활성)
`shadow_lockon_active`(bool, 활주 중/유예 창), `shadow_lockon_radius`(float, 현재 활주 이동 거리), `shadow_lockon_in_range`(bool),
`shadow_lockon_ball_pos`(Vector2), `shadow_lockon_target_x`(float). Codex 착지 전에는 픽스처로 개발하고, 필드 부재 시 아무것도 그리지 않는다.

## 연출 목표 (원칙: 선 하나로 때우지 말 것 — `feedback_godot_vfx_no_cheap_stroke_outlines`)
1. **반경 원**: 플레이어 중심에 반지름 `shadow_lockon_radius` 의 먹 붓 원환. 베이크 조각(붓 터치 원환 텍스처 1장, 알파)을 `draw_primitive`
   4점 쿼드로 회전·스케일(GRT-066), 안쪽에 아주 옅은 자주(선풍각 색 `Color(100,0,180)/255`) 채움 그라디언트 0.08, 바깥 소프트 글로우
   ADD(알파 미프리멀티, GRT-065). 활주 중 반지름이 커지므로 매 프레임 스케일만 바뀐다(재베이크 0). 등장 0.08초 스케일 인, 유예 창 종료
   /발동 시 0.12초 페이드.
2. **공 마커**: `in_range` 가 되는 프레임에 공 위에 옥빛 문양(작은 인장/룬) 펄스 1회 + 원환이 자주→금박으로 밝아짐. 범위 이탈 시 즉시 소멸.
   마커는 공 위치를 따라가되 프레젠테이션 시간만 사용(게임플레이 RNG 0).
3. **유도 예고**: `in_range` 일 때 `shadow_lockon_target_x` 위치 레인에 얇은 잔상 실루엣(현행 홀로그램 텍스처 재사용, 알파 0.25)을 미리
   세운다 — 어디로 순간이동할지 읽히게. 발동 후엔 Codex 의 실제 홀로그램이 대체.
4. 정적 HUD LOD/고주사 LOD: 글로우·펄스 생략, 원환·마커 본체 유지(UI-004).
5. 예산: 활성 중 프레임당 draw ≤ 4(원환 쿼드·글로우 쿼드·마커·예고 실루엣). 비활성 0. 베이크는 부트 스텝 선두, draw 할당 0(GRT-063: 부트
   소유자 등록 필수).

## 지시
1. 새 드로어 `scripts/characters/viper_shadow_step_lockon_indicator_renderer.gd` 신설, `viper_skill_draw_runtime.gd` 의 세린 스킬 드로우
   순서에서 홀로그램/파동 **앞**(아래 레이어)에 호출. 기존 `viper_skill_shadow_effect_renderer.gd` 는 건드리지 않는다(Codex 접촉 회피).
2. 베이크 조각 + 부트 프리웜 등록(플레이어가 세린일 때만 프리웜해도 됨 — 로드아웃 프리웜 훅 재사용).
3. 정리: 득점·서브 대기·라운드 재시작·리셋·취소에서 표식 즉시 0(`gameplay_loop_audio_cleanup` 과 같은 결의 표시 정리 훅 사용, GRT-062).
4. 씰 `viper_shadow_step_lockon_indicator_smoke`: 필드 부재 → draw 0, active/in_range 조합별 draw 수(≤4), 반지름 변화가 재베이크 0(receipt),
   LOD 축소 분기, 리셋 후 0, 프레젠테이션 RNG 만 사용(게임플레이 RNG 스냅샷 불변). 역방향: 정리 훅 제거 시 리셋 후 잔존 RED. CI/pre-push 등재.
5. 캡처(Vulkan 760×750·2020×1246): 활주 중 원환, 공 진입 순간(마커 펄스·금박), 유도 예고 실루엣, 정적 LOD 1장. 연속 30프레임 gif 가능하면 첨부.

## 범위 밖
유도 판정·타격·연계(Codex), 세린 아트/사운드, 다른 캐릭터.

## 보고
draw 수 표, receipt, 씰 정/역 라인, 캡처, 브랜치 tip SHA·접촉 경로.
