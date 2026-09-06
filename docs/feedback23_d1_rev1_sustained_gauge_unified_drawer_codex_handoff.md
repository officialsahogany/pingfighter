# 지시문 피드백23 D1 rev1 — 지속형 게이지 17 호출처를 v1 크롬 공용 드로어로 통일 (Codex)

발행: 관제탑 2026-09-07. 선행: 배치 D 판정 2(`docs/feedback23_d_bitmap_chrome_gauge_swap_floor_title_codex_handoff.md` 말미) — **D1 v1 유지**
확정. D2·D3 는 `d7f427670` 착지 완료. 원문: `피드백23.hwpx` 2.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb23-d1-rev1-gauge-unified-drawer-20260907`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고(미검증이어도 커밋). 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
아트 변경 없음 — v1 크롬(`assets/ui/hud/active_item_duration_gauge_frame_imagegen_v1.png`, FB16 T5)을 그대로 쓴다.

## 확정 현황 (배치 D 문서 D1 절 그대로)
- 그리기 소유자 17곳: 액티브 아이템 7(`items/active_item_timer_gauge_renderer.gd` :58~:538, v1 크롬 경로 있음, 행 span 2) +
  초식/퍽 10(`characters/smasher_recovery_renderer.gd:504-563` 경신보, `smasher_warp_gate_presentation.gd:654-688` 건곤환문 170×14,
  `smasher_cleanse_renderer.gd:234`, `smasher_wheel_state.gd:1047`, `dalji_vision_chosik_renderer.gd:91`,
  `runtime_perk_hyeonmun_charyeok_renderer.gd:16`, `viper_skill_timer_gauge_renderer.gd`(:168/:188), `items/horn_strawberry_timer_gauge
  _renderer.gd`, `items/mythic_item_armor_field_renderer.gd:128`, `items/mythic_item_field_effect_renderer.gd`) — 초식/퍽 10곳은 비트맵
  경로 0(평면 사각형, 사용자 체감 원인).
- 공용 행 배정기 `hud/horizontal_timer_gauge_stack.gd`(`claim_rows`), 공통 기하 `TIMER_BAR_SIZE(150,12)`·`MARGIN(16,28)`·`SPACING 18` 8파일
  중복. 디스패치 `core/battle_playfield_effects_drawer.gd:625-685`, `items/active_item_runtime_render_facade.gd:318-384`.
- v1 크롬 상수/레이아웃 헬퍼: `active_item_timer_gauge_renderer.gd:23-31, :607-664, :671`(`DURATION_GAUGE_*`).
- 씰: `feedback16_t5_active_item_duration_gauge_smoke`, `horizontal_timer_gauge_stack_smoke`, 각 렌더러 씰(recovery·rebrand·cleanse·warp·
  viper ignition·adversity armor·hyeonmun·active_item facade/direct/cache).

## 지시
1. `hud/sustained_timer_gauge_drawer.gd` 신설: 입력 = 행 인덱스·비율·아이콘(텍스처 또는 콜백)·라벨·팔레트 키(채움 색만 다르고 크롬 동일)·
   `reduced_lod`. v1 크롬 레이아웃 헬퍼와 `DURATION_GAUGE_*` 상수를 이 드로어로 이관(액티브 렌더러는 위임만). 행 span·스택 간격은
   배정기와 한 곳(공통 기하 상수 8파일 중복 제거). 건곤환문 170×14 예외는 공용 기하로 통일하고 라벨은 채널 안 좌측.
2. 17 호출처 전부 공용 드로어 호출로 치환(복붙 본문 삭제). 정적 HUD LOD 는 글로우만 내리고 크롬 유지. 텍스처 로드는 부트 워밍업 플랜
   1회(이미 등록돼 있으면 재사용), draw 경로 로드 0(GRT-003/004).
3. 비용: 스택 3행 활성 기준 프레임당 draw 호출 수를 현행/신규 표로(GRT-043). 현행 이하.
4. 씰 신설 `sustained_timer_gauge_unified_smoke`(CI/pre-push 등재): 17 호출처 각 route receipt 1, 행 배정 불변, 비율 0/0.5/1 채움 rect,
   정적 LOD 분기, 7로케일 라벨 폭. 역방향: 한 호출처를 옛 절차 본문으로 되돌리면 receipt 부재 RED. 기존 씰 전부 GREEN(기하 상수 참조로
   갱신, 리터럴 금지).
5. 캡처(Vulkan): 경신보+금강결계+흡인진 동시 3행(760×750·2020×1246), 정적 LOD 1장, ru 라벨 1장.
6. 표준 게이트 전체. 본 트리엔 타 세션 WIP 가 많으니(egg_runtime·flow_renderer 등) 최소 헝크.

## 보고
호출처 17 → 드로어 치환 표(파일:줄), draw 호출 수 표, 씰 정/역 라인, 캡처, 브랜치 tip SHA·접촉 경로.
