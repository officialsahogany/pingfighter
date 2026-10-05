# 지굴왕 비전 · 땅굴파기 아이콘 — Codex 인계서

정본 계약은 `docs/molewang_vision_tunnel_raid_plan.md`다. 이 문서는 비트맵 두 장의 생성과 런타임 배선만
다룬다. CLAUDE.md 분담에 따라 생성·누끼·배치·임포트·로더/프리웜 배선은 Codex, 미감 방향과 검수는
Claude 몫이다.

## 1. 만들 것

| 파일 | 자리 | 쓰는 곳 |
|---|---|---|
| `molewang_vision_tunnel_raid_skill_orb_watercolor_unified_v1.png` | `godot/assets/sprites/skills/` | 전투 5구슬 HUD, 툴팁 |
| `molewang_vision_tunnel_raid_manual_icon_imagegen_v1.png` | `godot/assets/sprites/perks/` | 보상 픽·디버그 피커의 비급 표지 |

크기·여백·투명 처리는 같은 폴더의 비전 아이콘 짝을 그대로 따른다:
`yeonmyo_vision_bonghongwe_skill_orb_watercolor_unified_v1.png`,
`yeonmyo_vision_bonghongwe_manual_icon_imagegen_v1.png`(구슬은 정사각 원형, 비급은 책 실루엣 투명 PNG).

## 2. 그림 방향 (Claude)

- `docs/art/art_direction.md`: 부드러운 손그림 조선 민화풍, 큰 색 덩어리, 절제된 디테일.
- 비전초식 구슬 4장과 같은 계열(2026-10-05 정정, 아래 2-1): 남색 수채 하늘과 먹빛 산 위에 밝은
  주제물 하나, 바닥에 황토 먼지 고리, 놋쇠 테 + 청록 안쪽 테. 처음 이 줄에 쓴 "판 색은 보스 쪽
  (먹·주홍 번짐)"은 보스 스킬 엠블럼 판 규칙을 잘못 옮긴 것이다. 실제 비전 구슬 4장(달지·각시탈·청린귀
  남색, 연묘 보라)은 그렇게 그려져 있지 않다.
- 문양: 흙 둔덕을 뚫고 위로 솟는 두더지 발톱(또는 솟구치는 흙기둥)과, 둔덕 뒤로 이어지는 땅굴 흙 자국
  두세 개. 지굴왕 얼굴·몸은 넣지 않는다(다른 비전 아이콘도 보스가 아니라 기술의 물건을 그린다:
  팽이, 부채, 바위, 상자).
- 색: 흙 `b86e33` 계열을 주색으로, 먹 그림자, 주홍 번짐은 테 쪽에만. 49px(1080p 구슬)에서 둔덕과
  발톱 윤곽이 읽혀야 한다.
- 비급 표지: 다른 비급과 같은 책 표지 틀에 같은 문양.

## 2-1. 1차 후보 검수 (Claude, 2026-10-05) — 반려, 구슬 재생성

후보: `docs/art_candidates/molewang_vision_tunnel_raid_20261005/`. 규격·알파·여백·누끼는 통과다
(흰·어두운 바탕 모두 가장자리 깨끗, bbox 가 봉혼궤와 1~2px 차이).

**살릴 것:** 흙 둔덕을 뚫고 솟는 흰 발톱 셋 + 튀는 흙덩이 구도. 49px 에서도 "발톱이 땅에서 솟는다"가
읽힌다. 얼굴·몸·문자 없음도 맞다. 놋쇠 테 유지.

**고칠 것(구슬):**
1. 바탕을 세트에 맞춘다. 지금은 먹빛 갈색 바탕에 주홍 얼룩이라, 98px 비교판에서 다른 넷(남색·보라 수채
   하늘)보다 한 단계 어둡고 무겁다. 어두운 2층 바닥 49px 에서는 구슬 자체가 바닥에 묻힌다. 청린귀
   지맥진동 구슬(`cheongringwi_vision_dragon_torrent_skill_orb_watercolor_unified_v1.png`)을 직접
   기준으로: 남색 수채 하늘 + 먹빛 산 능선, 중간 명도 바탕 위 밝은 주제물.
2. 테 둘레 주홍 얼룩은 뺀다(피·불처럼 읽힌다). 테는 놋쇠 + 청록 안쪽 테로 세트와 같게.
3. 흙 둔덕 아래에 황토 먼지 고리(청린귀의 먼지 소용돌이와 같은 붓질)를 둘러 움직임과 밝기를 준다.
   발톱은 지금처럼 상아색, 흙은 `b86e33` 계열 황토.
4. 질감: 흙과 바탕의 각진 모자이크 얼룩을 줄이고, 젖은 가장자리가 번지는 큰 색면으로. 기존 구슬
   수준의 부드러운 수채여야 한다.
5. 땅굴 자국: 49px 에서 안 읽혀도 된다. 넣는다면 둔덕 뒤 왼쪽 위로 흐린 작은 둔덕 둘 정도.

**비급:** 책 틀·색은 통과. 재생성한 구슬 문양으로 표지 메달만 바꾼다.

**다음:** 같은 후보 폴더 안 `v2/` 하위 폴더에 다시 만든다(1차 후보는 덮지 않는다). 파일 이름은 1절
런타임 이름 그대로 두고, 같은 49px·98px 비교판(밝은 흙·어두운 2층 바닥, 기존 4장과 나란히)과 알파
확대판도 `v2/review/` 에 다시 만든다. 런타임 승격·배선은 여전히 수락 뒤다.

## 2-2. v2 검수 (Claude, 2026-10-05) — 수락

후보: `docs/art_candidates/molewang_vision_tunnel_raid_20261005/v2/` 구슬·비급 두 장을 수락한다.

- 구슬: 세트 계열(남색 수채 하늘·먹빛 산·황토 먼지 고리·놋쇠 + 청록 테)에 맞다. 49px 밝은 흙·어두운 2층
  바닥 모두에서 흰 발톱 셋과 먼지 고리가 읽히고, 가장 가까운 청린귀(회색 바위)와도 구분된다. 밝기는
  다섯 중 가장 밝은 편이지만 세트 범위 안이다. 흙 질감의 잔 얼룩은 청린귀 바위와 같은 수준이라 둔다.
- 비급: 메달만 바뀌었고 책 실루엣·위치·색이 1차와 같다. 알파 가장자리 깨끗하다.

다음(3절): 승격·임포트·배선은 땅굴파기 본체가 HEAD 에 착지한 뒤 그 커밋 위에서 한다. 아이콘 씰
확장(`chosik_watercolor_icon_smoke` 공통 6종)이 본체의 카탈로그 항목을 전제하기 때문이다. 상위의
`runtime_wiring_UNAPPLIED.patch` 는 1차 기준이라 다시 만든다.

## 3. 런타임 배선 (아이콘 착지와 같은 커밋)

없는 경로를 그리기 경로에 미리 넣지 않는다(GRT-004). 지금은 구슬이 절차적 대체 문양
(`smasher_skill_orb_symbol_renderer._draw_molewang_vision_tunnel_raid_symbol`)으로, 비급 표지가
기본 그림으로 그려진다. PNG 와 임포트가 착지할 때 아래를 함께 고친다(봉혼궤 자리와 같은 모양).

- `godot/scripts/resources/battle_skill_icon_paths.gd`: `SMASHER_SKILL_ICON_PATHS`,
  `VIPER_SKILL_ICON_PATHS`, `PAINTERLY_ICON_PATHS`, `COMMANDO_SKILL_ICON_PATHS` 네 곳.
- `godot/scripts/hud/smasher_skill_orb_slot_renderer.gd`: ID 상수·preload 와
  `_resolve_skill_icon_texture` 분기(옵티머스·벼리는 캐릭터 지도가 없어 이 분기로 떨어진다).
- `godot/scripts/hud/runtime_perk_icon_renderer.gd`: `SKILL_ICON_PATHS`, `MANUAL_ICON_PATHS`.
- 검증: 구슬·비급이 프리웜 목록(`battle_resources`, `battle_pso_prewarmer`)으로 데워지는지, 5구슬
  HUD·툴팁·보상 픽 카드 실창 캡처, 표준 게이트. 진입 로딩 예산(`run_entry_loading_budget.ps1`) 변화 보고.

## 4. 검수

Claude 가 49px·98px 검수판(밝은 흙 바닥과 어두운 2층 바닥)에서 나머지 비전 아이콘 4장과 나란히
보고 판정한다. 수락 전 후보는 승격하지 않는다.
