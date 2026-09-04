# 지시문 수리R6 — 화면 흔들림 호출자 파리티 재도출 (폭화탄·바주카·딸기 3종) (Codex)

발행: 관제탑 2026-09-05. 사용자 실플레이 보고("폭화탄·폭렬화통 흔들림이 많이 길어짐").
격리 워크트리 신규 `codex/repair-r6-shake-caller-parity-20260905`. **금지**: 본 트리 편집·통합·
푸시. 자기 브랜치에 커밋 후 보고. 완전 체크아웃 + 임포트 캐시 씨딩.

## 배경

9/3 `402321e86` 이 공용 감쇠 채널을 원본 사각 포락으로 복원했다(`screen_shake` 동안 `intensity`
그대로, `delta` 1배 감산, 하드 스톱). 그 전에는 진폭 = 강도 × 남은 초, 감쇠 2배속이었다.
포팅 당시 여러 호출자가 **옛 감쇠 채널에 맞춰 값을 보정**해 두었다 — "수류탄 선례:
Python 40f/35 → Godot amount 40/30, intensity 9.0". 이 보정값들이 사각 포락 위에서는 전부
2배 길고, 강도는 python px 의 1/4 수준이다. 9/2 감사표(`docs/screen_shake_activation_audit_20260902.md`)
는 이들을 "유지"로 판정했는데, 그 판정이 틀렸다.

## 원본 정본 (pingfighter.py, 60 FPS, `draw_shaking_screen()` 83040~83065)

| 채널 | 타이머 | 진폭식 | 포락 |
|---|---|---|---|
| `bazooka_screen_shake_timer` | 10f (`:98404`) | `intensity=t/25`, x ±15·i, y ±12·i | **선형 감쇠**(피크 x 6, y 4.8) |
| `grenade_shake_timer` (폭화탄) | 40f (`:44524`, 재발동 `max(,25)` `:77873`) | `intensity=t/40`, x ±12·i, y ±10·i | **선형 감쇠**(피크 x 12, y 10) |
| 공용 `screen_shake_timer` | 호출자별 | x,y ±`screen_shake_intensity` 상수 | **사각** |

공용 채널 호출자 원본값: 폭렬화통 `40f/35`(`:191232`, 메인 루프 dynamite explosion_events),
딸기 꼭지 `12f/15`, 딸기 폭탄 `8f/12`, 뿔 돌진 `24f/35`(`:34789`).
(`:130368` 의 `grenade_shake_timer/15` 는 `_draw_viper_blade_rush` 전용 소비처라 폭화탄 정본이 아니다.)

## 현재 Godot 값과 판정

| 호출자 | 현재 | 원본 환산(사각 의미론) | 판정 |
|---|---|---|---|
| 폭화탄 `active_item_throw_controller.gd:35-36` → `throw_grenade_flare.gd:218` | `40/30 s, 9 px` 사각 | 40/60 s **선형 감쇠**, 피크 x12/y10 | **결함** (2배 길고 감쇠 없음) |
| 바주카 `commando_firearm_hit_feedback_dispatcher.gd:8-9` | 폭화탄 상수 재사용 `1.33 s, 4.5 px` | 10/60 s 선형 감쇠, 피크 x6/y4.8 | **결함** (8배 길다) |
| 딸기 꼭지 `horn_strawberry_eat_state.gd:20-21` | `12/30 s, 3.86 px` | 12/60 s, 15 px 사각 | **결함** |
| 딸기 폭탄 `horn_strawberry_bomb_state.gd:27-28` | `8/30 s, 3.09 px` | 8/60 s, 12 px 사각 | **결함** |
| 뿔 돌진 `horn_strawberry_horn_charge_state.gd:22-23` | `24/30 s, 9 px` | 24/60 s, 35 px 사각 | **결함** |
| 폭렬화통 `active_item_throw_dynamite.gd:151` | `0.67 s, 35 px` 사각 | 40/60 s, 35 px 사각 | **파리티 일치** — 아래 판정 참조 |

## 지시

1. **감쇠 채널 API 신설**: `battle_feedback_state.gd` 에 `max_decaying_screen_shake(duration_sec,
   peak_x_px, peak_y_px)` 를 추가한다. 진폭 = 피크 × (남은/전체), `delta` 1배 감산, 0 에서 하드
   스톱. 최종 오프셋은 기존 사각 채널·지속 채널과 축별 **max** 로 합친다. 축별 피크를 못 받는
   구조면 x 피크 하나로 두되 y 는 원본 비율(10/12, 12/15)로 곱한다. 기존 `max_screen_shake`
   의 사각 의미론은 **건드리지 마라**(9/3 착지 유지).
2. 폭화탄·바주카를 감쇠 채널로 옮기고 위 표의 원본값으로 재도출하라. 바주카가 폭화탄 상수를
   공유하는 구조는 끊는다(각자 정본을 쓴다). 폭화탄 재발동 `max(,25)` 규칙도 옮겨라.
3. 딸기 3종은 사각 채널 그대로 두고 `frames/60`, 강도는 python px 로 바꾼다. "선례" 주석을
   원본 줄 번호 인용으로 교체하라.
4. **폭렬화통은 값을 바꾸지 마라.** 관제탑이 사용자 판정을 받는 중이다(파리티 유지 vs 단축).
   판정이 오면 별도 한 줄 수정으로 처리한다.
5. 감사표 `docs/screen_shake_activation_audit_20260902.md` 의 해당 행(9·10·25·26·36·37·38)
   판정을 갱신하고, **"선례 40/30" 을 참조한 호출자가 더 없는지** 전수 grep 으로 확인해 표에
   넣어라(`/ 30.0`, `9.0 / 35.0`, `GRENADE_SCREEN_SHAKE`).
6. 씰: `battle_feedback_screen_shake_envelope_smoke` 에 감쇠 채널 레그(피크→0 선형, 하드 스톱,
   사각 채널과 max 병합). 호출자 5종의 amount/intensity 를 원본 환산값으로 핀하는 단언
   (기존 `viper_*_port_smoke` 패턴). 역방향: 폭화탄을 사각 채널로 되돌리면 RED.
7. 게이트 표준 전체 + 실창 캡처 대신 **프레임별 오프셋 로그**(폭화탄·바주카 1회 발동의
   진폭 시계열, 0.67 s 안에 0 도달)를 제출하라.

## 보고
채널 API diff 요지, 호출자 5종 전/후 표, 씰 라인(정/역), 오프셋 시계열, 감사표 갱신 행.
