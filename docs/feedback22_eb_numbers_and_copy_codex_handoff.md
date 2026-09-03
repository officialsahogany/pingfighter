# 지시문 피드백22 배치EB — 수치·문구 5항목 (Codex)

발행: 관제탑 2026-09-04. 기준 HEAD = 정책 착지 `a521b3edc` 이후 tip.
격리 워크트리 신규 `codex/feedback22-eb-numbers-copy-20260904`.
**금지**: 본 트리 직접 편집·통합·푸시. 보고 후 대기.

⚠ 본 트리는 더티가 매우 많다(타 세션 다수 동시 작업). 착지는 관제탑이 3-way 로
수행하니 후보는 자기 브랜치에만 커밋하라. 미커밋 상태로 보고하지 마라.

## EB-1 — 비천보 수련 활주 거리 3% (원문 2)

- 소유: `godot/scripts/characters/physique_training_catalog.gd:67`
  (`"name": "비천보 수련", "source_perk_id": "dash_jump"`).
- 현재 증가 폭을 읽고 **활주 거리 +3.0%** 로 고정하라(`dash_distance_bonus_pct`).
- 소비 표시: `character_info_overlay_stats_presenter.gd:676` 이 같은 키로 비율을
  그린다. 표시 문구가 수치를 하드코딩하고 있지 않은지 확인하라.
- FB17-15 로 "활주 지속 → 활주 거리" 표기 정정이 이미 착지했다. 그 문구를 되돌리지 마라.

## EB-2 — 유운보 수련 이동 거리 3% (원문 3)

- 소유: 같은 파일 `:73` (`"name": "유운보 수련", "source_perk_id": "common_swiftness"`),
  키 `move_speed_bonus_pct`. **+3.0%** 로 고정.
- 소비 표시: `character_info_overlay_stats_presenter.gd:550`.

## EB-3 — 합일 '득도' 툴팁 문구 (원문 5)

- 소유: `godot/scripts/characters/perk_fusion_localization.gd`
  (`grade_enlightenment` = "득도", 인접한 `*_tooltip` 키).
- 새 문구(한국어 정본): `삼라만상의 이치를 통달하여 상승무공 3개를 체득합니다`
- 기존 문구는 "삼라만상의 이치를 깨우쳐" 계열이다. **통달하여** 로 바꾸는 것이 요지다.

## EB-4 — 합일 '큰 깨달음' 툴팁 문구 (원문 5-2)

- 같은 파일 `grade_great_insight` 계열 툴팁.
- 새 문구: `하늘의 이치를 깨달아 상승무공 2개를 체득합니다`
- 기존은 "하늘의 이치를 깨우쳐" 계열. **깨달아** 로 교체.

### EB-3/4 공통

- 7로케일 동기화 대상이다. 한국어만 바꾸고 나머지를 방치하지 마라
  ([[feedback_godot_localization_copy_sync]] 계열 규율).
- 한국어 카피에 엠대시(—) 금지. 멈춤은 마침표·쉼표로.
- 인접 등급(주화입마·평정·작은 깨달음)의 문구는 FB15-18-2 에서 사용자가 확정한
  것이다. **건드리지 마라.**

## EB-5 — 수호령 생명력 로딩 팁 정정 (잔여 FB17-10)

- 소유: `godot/scripts/core/battle_loading_tips.gd:121`(KO), `:150`(EN).
- 현재 문구가 런타임과 **반대**를 안내한다. FB17-10 로 수호령 지속시간은
  스테이지 클리어 후에도 **이월**되도록 이미 고쳐졌는데, 팁은 여전히
  "스테이지 전환 시 전량 회복" / "refills on stage advance" 라고 말한다.
- 이월 동작에 맞게 KO/EN 을 다시 쓰고, 같은 배열의 ZH/JA/ES/PT/RU 대응 항목도
  전수 확인하라(있으면 함께 정정).
- 런타임 동작은 **바꾸지 마라.** 이건 문구 전용 항목이다.

## 씰

- EB-1/2: 수련 1회 적용 후 유효 비율이 3.0% 인 단언 + 역방향(다른 값으로 바꾼
  사본에서 RED). 기존 수련 스모크가 있으면 기대값을 갱신하라.
- EB-3/4: 로케일 카탈로그에서 새 문구를 읽어오는 단언. 하드코딩 리터럴 비교로
  항진명제를 만들지 말고, 실제 툴팁 조립 경로를 통과시켜라.
- EB-5: 팁 배열에서 "전량 회복" / "refills on stage advance" 부재 단언 +
  이월을 설명하는 새 문구 존재 단언.

## 게이트

표준 전체. `./tools/run_warning_scan.ps1 -Paths` 로 접촉 파일 무경고,
`./tools/run_headless_load_check.ps1`, `git diff --check`, 관련 스모크.
CI/pre-push 에 새 테스트를 추가하면 **양쪽 각 1회** 등재하고 락스텝을 깨지 마라.
