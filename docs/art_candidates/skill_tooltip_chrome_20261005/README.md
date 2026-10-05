# 초식 툴팁 크롬 (2026-10-05)

사용자 요청 "지금 초식 툴팁 너무 허접하지않나" → "한번에하는게낫지 할거면" → 틀 시안 게이트 "A 안 · 절제".

## 무엇

초식(스킬 구슬) 툴팁의 그림 틀 한 벌. 전투 구슬 툴팁과 보상 화면 초식 카드 툴팁이 같은 렌더러로 쓴다.

| 조각 | 용도 | 자르기 |
|---|---|---|
| frame | 툴팁 본체(옻칠 남색 + 묵은 금 이중테 + 작은 매듭, 윗변 구름문) | 세로 3분할 |
| header_plate | 제목 명판 띠 | 세로 3분할 |
| section_plate | 입력 안내 상자, 초식 소켓 종파 상자(종파 색으로 곱해 씀) | 9분할 |
| preview_window | 이펙트 미리보기 창틀(가운데 투명 구멍) | 9분할 |
| preview_backdrop | 창 안 밤 먹물 산수 바탕 | 통째 |
| seal_plate | "초식" 진사 낙관 판(글자는 런타임) | 가로 3분할 |
| keycap | 입력 키캡 | 9분할 |
| icon_qi, icon_cooldown | 기력(비취 기운), 쿨타임(놋 모래시계) | 통째 |

## 출처

- 생성: Codex 내장 imagegen(`image_gen.imagegen`), 18회. 지시서 = `brief.md`, 프롬프트 = `codex_prompts.json`,
  보고 = `codex_report.md`, 실측 = `codex_manifest.json`(source_rect·자르기 값, 원본 px).
- 재질 참조: `godot/assets/ui/runtime_perk/tower_reward_upgrade_chrome_imagegen_v1.png`(이미 승인된 보상 강화 화면).
- 누끼: `.claude/skills/sprite-generation/chroma_key.py`.
- `pieces/` = 채택한 A 안 조각의 누끼본(원본 해상도). B 안(비취 구름문 모서리)은 툴팁이 위아래로 약 110px(1배) 길어져
  채택하지 않았다. 비교판 = `gate_compare_before_A_B.png`(같은 2배 배율, 무영발).

## 런타임

- 아틀라스: `godot/assets/ui/skill_tooltip/skill_tooltip_chrome_atlas_imagegen_v1.png`(2048×1460) +
  `_manifest.json`. 다시 묶기: 저장소 루트에서 `py -3 tools/skill_tooltip/pack_skill_tooltip_chrome_atlas.py`
  (4K 툴팁 배율 2.88 에 맞춰 조각을 줄이고 프리멀티플라이 알파로 리샘플한다). 출력 rect 를
  `godot/scripts/hud/skill_tooltip_chrome.gd` 의 `PIECES` 로 옮긴다.
- 예열: `battle_resources._get_core_texture_specs()`(전투 진입). 툴팁은 `_draw` 에서 캐시만 엿보고, 아틀라스가
  없으면 예전 배치로 절차식 판을 그린다.
- 임포트: 다른 HUD 크롬과 같은 VRAM 압축(BPTC 고품질, 밉맵 없음)을 쓴다.
