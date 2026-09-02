# 피드백20 DC-2 후속 — 이름 변경(잔영회신보→선풍각, 등벽비룡각→무영발) + 선풍각 아이콘 청색 계열 재생성

발행: 2026-09-02 관제탑. 사용자 결정. 대상 세션 `codex/feedback20-dc-serin-chosik-20260902` 후속 커밋.

## 1. 이름 변경 (플레이어 표기만, 식별자 불변)

| 스킬 키 | 현재 | 변경 |
| --- | --- | --- |
| `shadow_step` | 잔영회신보 | **선풍각** |
| `marshal_kick` | 등벽비룡각 | **무영발** |
| `blade_rush` | 자하공인 | 유지 |

- `shadow_step`·`marshal_kick` 식별자·자산 파일명·저장 키·퍽 키는 그대로. 바꾸는 것은 표기 문자열뿐.
- DC-2 이름 배선 때 손댄 경로를 **전부 다시** 훑어라: `viper_skill_config.gd` 의 `korean`·`description`·
  `how_to_use`(다른 초식 설명 안에 인용된 이름 포함), `viper_practice_mode.gd` 메시지·게임패드 메시지 기본값,
  `smasher_skill_orb_tooltip_renderer.gd`, `runtime_perk_catalog.gd`, `battle_update_boss_ai_context_builder.gd`,
  런타임 주석, 테스트 기대값(`feedback20_dc_serin_chosik_smoke.gd`·`viper_practice_mode_smoke.gd` 등).
- 7로케일 동기화: 한국어 외 언어의 대응 표기도 같이 바꾼다(영문 예: 선풍각 = Whirlwind Kick, 무영발 = Shadowless
  Kick — 더 나은 안이 있으면 README 에 제안). `LanguageSettings.translate` 키의 기본값 문자열도 갱신.
- 씰: 3키 × 7로케일 표기 표를 갱신하고, 구 이름 `잔영회신보`·`등벽비룡각` 이 `godot/` 아래 코드·데이터·테스트에
  **0건**(docs 제외)임을 rg 로 증명하는 단언 추가. 역방향 RED.

## 2. 선풍각 아이콘 — 청색 계열로 재생성

사용자 의도: 무영발(자색 유지)과 한눈에 구분되게 **선풍각은 이전 링피아 시절처럼 청색(파랑·시안) 계열**.
- 구도 계약은 현행 승인본과 동일: 256² 오브 프레임, 세린 실루엣 + 회오리 발차기 동세, 32px 판독.
- 팔레트: 본체 `#1e64ff`~`#40c8ff` 청·시안, 하이라이트 흰청 `#cfefff`, 외광 남색 `#0a2a6a`. 자색·마젠타 0.
- 후보 → `docs/art_candidates/feedback20_serin_chosik_icons/` 에 `seonpunggak_skill_orb_imagegen_v1_*` 로
  raw·256 후보·32px 4x 스트립(무영발·자하공인과 나란히) → **관제탑 승인 후** `viper_shadow_step_skill_orb.png`
  교체, `feedback20_dc2_dc3_art_wiring_smoke` 의 SHA 핀 갱신, 캐릭터 선택 툴팁·비급·TAB 실창 캡처 1장.
- 무영발·자하공인 아이콘은 건드리지 않는다.

## 순서

이름 변경(1) 은 즉시 구현·커밋 가능. 아이콘(2) 은 후보 제출 → 승인 → 배선. 진행 중인 진법 v4 후보와 같은 브랜치에
얹되 커밋은 분리하라. 표준 게이트 후 tip 회신.
