# 피드백24 배치 C 후보 판정 + 배선 지시 — 산적 배경·3포즈 승인 / 강자의 여유 아이콘 승인 (Codex)

발행: 관제탑 2026-09-11. 후보 `codex/fb24-c-sanjeok-art-20260911` @ `b7195b617`(24경로, `docs/art_candidates/feedback24_c_sanjeok_ember/`).
같은 브랜치·같은 워크트리(`E:/codex_tmp/bosspong_fb24_c_sanjeok_art_20260911`)에서 이어서 작업하고 커밋 후 보고.
**금지**: 본 트리 편집·통합·푸시. 헤드리스 `--import` 금지(에디터 포커스 재임포트 폴링).

## 판정

| 후보 | 판정 | 근거·조건 |
|---|---|---|
| C1 `sanjeok_forest_v1.png` 1254×1254 | **승인** | 밤 숲길·달·안개·먹빛 톤이 다른 비전투 배경과 같은 결. 요청하지 않은 건물 제거 확인. 인물 액자가 앉는 좌측 1/3 이 충분히 어둡다. |
| C1 `sanjeok_closed_sleeve_v1.png` 880×1416 | **승인** | 호랑이 가죽 거적·험상궂은 얼굴·팔짱 = 카피와 일치. 220×354 축소에서 줄무늬·표정이 읽힌다. |
| C1 `sanjeok_shadow_v1.png` | **승인** | 기본 포즈 알파 그대로, 밝기 0.08. 첫 대사 "???" 용. |
| C1 `sanjeok_sleeve_raised_v1.png` | **승인** | 얼굴·가죽·체형 정체성이 기본과 이어진다. 주먹 든 자세가 협박 대사와 맞는다. |
| C2 `ember_capacity_v1.png` 1254×1254 | **승인(v1)** | 종이 메달·먹 링·불씨 주황 = 기존 `common_refresh` 규격과 같은 결. 42px 이상에서 화로·불꽃·더하기 구분. 참고: `+` 가 약간 직설적이나 카드 아이콘 크기(≈90px)에서 "증가" 로 읽혀 채택. v2 는 요구하지 않는다. |

정본 승격 시 이름: 배경 `assets/sprites/tower/noncombat/sanjeok_forest_night_background_imagegen_v1.png`, 인물
`assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_{closed_sleeve,shadow,sleeve_raised}_imagegen_v1.png`, 아이콘
`assets/sprites/perks/tower_ember_capacity_perk_icon_traditional_v1.png`. 후보·소스·프롬프트는 `docs/art_candidates/` 에 그대로 보존.

## 배선 지시 (원 지시문 C1-3~5·C2-2~4 그대로, 확정 사항 추가)

1. 배경: `tower_noncombat_node_background_catalog.gd:23 "sanjeok"` → `SOURCE_BITMAP` + 절차 경로를 `fallback_path` 로. 프리웜은 다른 비전투 배경과
   같은 로더 목록(노드 진입 전). 1254×1254 RGB = 1.57MP 로 무손실 한도 1.6MP 안.
2. 인물: 카탈로그 presentation 에 `portrait_kind: "sanjeok"` 추가, 스키마 허용값 등록. `_draw_scripted_event_portrait` 가 kind==sanjeok 이면
   포즈별 텍스처를 액자 rect(220×354 원본 단위) 에 **contain** 으로 그린다(인물 원본이 정강이까지 들어오므로 하단 명판 "???"/"산적" 이 발을
   가리는 것은 허용 — 얼굴·팔이 명판 위에 있어야 한다). 명판·액자 테두리·`generic_npc` 절차 경로 유지. 텍스처는 프리웜 후 캐시 소비만.
   인물 3장은 880×1416 RGBA(각 1.25MP) — 정본은 액자 실표시 크기(2020×1246 에서 약 400×640)의 2배 이내로 축소해 저장(예 440×708),
   VRAM 예산 보고. 원본은 `docs/art_candidates` 에 남는다.
3. 아이콘: `runtime_perk_icon_renderer.gd PERK_ICON_PATHS["tower_ember_capacity"]` + 프리웜 표(`:187` 부근) 등록. `has_icon` true.
   배치 A 의 개명과 독립(id 는 그대로).
4. 씰: 배경 카탈로그 비트맵 존재/크기 상한, `portrait_kind` 스키마·포즈 3종 텍스처 존재·프리웜 포함, 아이콘 `draw_icon` true.
   역방향: 경로 오타 사본 RED(등록 씰), `portrait_kind` 를 빼면 절차 경로로 떨어짐(=폴백 유지 단언).
5. 캡처: 760×750 노드 화면 3장(첫 대사 shadow / 협박 closed_sleeve 또는 sleeve_raised / 결제 후) + 2020×1246 승리 보상 카드 아이콘 1장.
   UI-009 검수(액자 안 여백·명판 겹침).
6. 표준 게이트(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝, LFS 포인터/실바이트 동반.

## 보고
정본 경로·크기·VRAM, diff 요지, 씰 정/역 라인, 캡처 4장, 브랜치 tip SHA.
