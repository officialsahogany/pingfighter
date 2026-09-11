# 지시문 무공 카드 문구 재작성 착지 (Codex) — MC 배치 A·B·C

발행: 관제탑 2026-09-12. 기준 HEAD = 최신 tip(착수 시 `git rev-parse HEAD` 를 보고서에 적어라).
격리 워크트리 신규 `codex/mugong-card-copy-20260912`. **본 트리 직접 편집·통합·푸시 금지.**
세 배치는 헝크 분리 커밋 3개로 같은 브랜치에 쌓고, 각 커밋 SHA 를 보고하라. 착지는 관제탑.

정본 표: [`docs/mugong_card_copy_rewrite_2026_09_12.md`](mugong_card_copy_rewrite_2026_09_12.md)
§2 (rev2, 사용자 전량 승인 2026-09-12). 문구는 이 표의 "새 본문"·"툴팁 세부(fine_print)"
열을 **글자 그대로** 옮긴다. 다시 쓰지 마라. 표에 없는 문장을 만들지 마라
(서사·비유는 사용자 소유).

⚠ 본 트리는 더티가 많다(타 세션 동시 작업). 인덱스에 남의 스테이징이 있어도 건드리지 마라.
격리 브랜치에만 커밋하고 미커밋 상태로 보고하지 마라.

## 공통 규칙

- 한국어 카피에 엠대시(—) 금지. 멈춤은 마침표·쉼표.
- 식별자·저장 키·리소스 경로 불변(`jetpack_*`, `dash_spirit`, `laser_chance` 등은 그대로).
- 상대는 "적". "보스"는 무공 문구에서 금지("적진" 허용).
- 새 용어: 레이저 잔상 → **운기장막**, 제트팩 → **능공허도**, 비병결 "폭발 +" → **"폭발 범위 +"**.
  플레이어 노출 문자열만 바꾼다.
- 게이트: `./tools/run_warning_scan.ps1 -Paths` 접촉 파일 경고 0, `./tools/run_headless_load_check.ps1`,
  `git diff --check`, 관련 스모크 배치 종단선 `All Godot smoke tests passed.` + `SCRIPT ERROR` 0.
  표준 래퍼 `-AllowDuringPlay`. 로그 백업 선행. 측정 레인 플래그가 있으면 기다린다.
- CI/pre-push 두 리터럴 목록에 새 씰을 **각 1회** 등재, 락스텝 유지. 실패하는 씰은 넣지 마라.
- 새 테스트·툴은 반드시 브랜치에 커밋(미추적 방치 금지).

## MC-A — 문구 착지 + fine_print 필드 + 툴팁 소비자

소유: `godot/scripts/characters/runtime_perk_catalog.gd`.

1. `detail` 96건을 표 §2 "새 본문"으로 교체. 판정 대상 81건이 계약이고, 수련 이관·은퇴·비활성
   15건(§0-1, §4-1)도 같은 열대로 바꾸되 씰·캡처 대상은 아니다.
2. 표의 "툴팁 세부" 열에 값이 있는 24건에 `"fine_print": "..."` 를 추가한다. 카드 면
   (`_ensure_card_desc_cache`)은 이 키를 읽지 않는다.
3. `fine_print` 소비자 2곳:
   - 강화 툴팁 `runtime_perk_overlay_renderer._draw_perk_status_tooltip` 의 `left_body`:
     detail 뒤 빈 줄 하나 + fine_print.
   - 캐릭터 정보 툴팁 `character_info_overlay_perk_presenter` 의 detail 표시 뒤 동일.
   - 둘 다 줄 예산 안에서 실제 append 된 행 수를 단언(GRT-021). 넘치면 잘라 그리지 말고
     fine_print 통째로 생략.
4. 로케일: `LanguageSettings.localize_perk_data` 가 비한국어에서 detail 을 요약문으로 대체하므로
   `fine_print` 도 비한국어에서는 **제거**한다(한국어 누출 금지). 번역은 이번 범위 밖.
5. 옛 문구를 박은 씰 락스텝: `common_mugong_cheolsan_yuun_rebrand_smoke`,
   `common_mugong_dash_rebrand_smoke`, `common_mugong_item_rebrand_smoke`,
   `common_mugong_foundation_rebrand_smoke`, `perk_fusion_source_cards_tooltip_smoke`.
   하드코딩 비교로 항진명제를 만들지 말고 "옛 문구 부재 + 새 문구 존재" 양쪽 단언.
6. 신규 씰 `mugong_card_copy_style_smoke.gd`: 판정 대상 81건 전수에 대해
   (a) detail 이 자기 이름(또는 이름+으로/로/의/가/이)으로 시작하지 않음,
   (b) 엠대시 없음, (c) "Godot"·"포트" 없음, (d) 종결부호(. ! ?) 3개 이하,
   (e) 옛 이름·옛 용어 없음: 초월자의 왕관·점화·스매셔·바이퍼·레이저·제트팩·**보스**,
   (f) 삼재개문 `{chance}` 자리표시자 보존, (g) fine_print 24건이 비어 있지 않음.
   반증 레그: 한 항목을 옛 문구로 되돌린 사본에서 RED.
7. S2 씰 `_verify_worst_case_description_stays_inside_card`(버려진 행 0)를 새 문구로 재실행.
   최장 새 본문이 카드 안에 들어가는지 실제 wrap 캐시로 판정. 사독귀일·혈영참·철포결 포함.

## MC-B — 보상 카드 무공 호버 툴팁 (신규)

지금은 시작 카드·승리 보상 카드에서 초식 카드만 호버 툴팁이 뜬다
(`_draw_hovered_tower_chosik_tooltip`, 8/20 S5). 무공 카드에도 같은 자리에 툴팁을 붙인다.

1. 기존 소유자 재사용: 강화 띠가 쓰는 이중 패널 `_draw_perk_status_tooltip`
   (왼쪽 = 이름·성급·detail·fine_print, 오른쪽 = 능력치). **새 툴팁을 만들지 마라.**
2. 오른쪽 패널에는 제공 성급 한 줄이 아니라 **1성부터 최대 성급까지** `descriptions` 전부를
   놓고 제공 성급 행을 강조한다. 오버플로 성급은 `RuntimePerkOverflowDescriptions` 로 생성.
   성급 무공이 아닌 카드(비급·절세·화기)는 오른쪽 패널 없이 왼쪽만.
3. 대상: `start_card_kind == "mugong"` 인 시작 카드, `reward_pick_kind == "mugong"` 인 보상
   카드, 절세무공 카드. 초식·합일·새로고침·골드·불씨 카드는 뜨지 않아야 한다(부정 레그).
4. 배치: S5 의 좌·우·상·하 후보 순서와 뷰포트 클램프를 그대로. 다른 카드를 가리지 않는다.
   GRT-044: 트리 안에서는 `canvas.get_viewport_rect().size` 우선.
5. 씰: 2020x1246 구조 씰에서 무공 카드 호버 시 패널 rect 가 세 카드와 비중첩·화면 안, 왼쪽에
   fine_print 행이 실제 append 됨, 오른쪽에 성급 행 수 == max_level, 초식 카드 호버 시
   무공 툴팁 상태가 비어 있음.

## MC-C — 용어 치환(수치 줄 락스텝) + 취금결 튜닝

1. 수치 줄(`descriptions`) 문구 변경 3건. 오버플로 씰 `runtime_perk_overflow_description_smoke`
   가 카탈로그 문구와 템플릿을 글자 그대로 대조하므로 **같은 커밋**에서 락스텝:
   - 잔영호법 `dash_spirit`: "활주시 N% 확률로 레이저 잔상" → "…운기장막".
     `runtime_perk_overflow_descriptions.gd` `LINEAR_PATTERNS.dash_spirit.suffix` 동기.
   - 승운신법 `jetpack_enhance`: "제트팩 최대 게이지" → "능공허도 최대 게이지"
     (3성급 + 오버플로 생성기 `jetpack_enhance` 분기 + `runtime_perk_stat_text.gd`).
   - 비병결 `commando_arm`: "폭발 +N%" → "폭발 범위 +N%" (3성급 +
     `CONVERTED_TEMPLATES.commando_arm.format`, 키 `explosion_range_pct` 그대로).
2. 비한국어: `runtime_perk_localization.gd` 는 한국어 절 텍스트를 키로 번역한다. 바뀐 절
   3종(운기장막·능공허도·폭발 범위)의 6로케일 절 번역을 찾아 갱신하라. 표를 못 찾으면
   요약문 폴백으로 한국어가 새지 않는지 7로케일 스냅샷으로 확인하고 보고.
3. 제트팩 → 능공허도 전면: `viper_jetpack_tutorial_hint.gd`, `viper_input_reader.gd` 의
   플레이어 노출 문자열. 씰 `viper_jetpack_tutorial_hint_smoke`,
   `viper_marshal_kick_jetpack_landing_smoke`, `mobile_touch_accept_channel_smoke` 의 문구
   기대값 락스텝. 식별자·키 이름은 그대로.
4. 레이저 → 운기장막은 **잔영호법 문구에 한정**. 스테이지6 테트리서 레이저는 별개.
5. 취금결 튜닝(사용자 결정): `runtime_perk_progression.gd:231`
   `"route_contact_gold_bonus_pct": _converted_lane([15.0, 30.0, 45.0], 15.0)` →
   `_converted_lane([40.0, 80.0, 150.0], 70.0)`. 수치 줄은 레인에서 생성되므로 문구 변경 없음.
   기대값을 박은 씰(`gold_digger_port_smoke`, `perk_conversion_catalog_smoke`,
   `perk_polish_amplify_smoke`, `remaining_mugong_collection_rebrand_smoke` 등 grep 으로 전수)
   갱신. 반증: 옛 값 사본에서 RED.

## 검증과 보고

- 배치별 씰 + `-Paths` 경고 0 + 헤드리스 로드 + `git diff --check`.
- 2020x1246 Vulkan 캡처 4장: 시작 카드, 승리 보상 카드(rev2 변경 카드 1장 이상 포함),
  보상 무공 카드 호버 툴팁(fine_print + 전 성급 수치 보이는 프레임), 강화 띠 툴팁의 fine_print.
- 보고서 `docs/mugong_card_copy_codex_report_2026_09_12.md`: 커밋 3개 SHA, 게이트 결과,
  캡처 경로, blocked/unverified 구분. 상태판 과장 금지: 수락 RED 는 RED 로.
- 격리 브랜치에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 보고 후 대기.
