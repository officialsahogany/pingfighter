# 지시문 피드백23 배치 E — 절차 고품질 FX 2건: 활주/기력 구슬 내부 액체 상향·층 제목 등장/소멸 연출 (Claude 세션)

발행: 관제탑 2026-09-06. 원문: `피드백23.hwpx` 5·11(모션 부분). 참조 `D:/tmp/fb23_ref/image5.png`(현행 활주구슬), `image9.png`(층 제목
목업 — 동심 원호·광선·구름·발광 참고).
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `claude/fb23-e-orb-liquid-title-motion-20260906`(형제 트리 임포트 캐시 씨딩,
트리당 Godot 1개). **금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고(반송이어도 커밋).
레인: 절차 고품질 FX(베이크 조각 + `.gdshader` + 파티클 + Tween/절차 드로우)는 Claude 가 끝까지(작성·배선·프리웜·수명 정리·게이트).
E2 의 명판/인장/구름 비트맵은 배치 D(Codex) 소유 — E 는 그 자산이 오기 전 현행 텍스트로 모션을 만들고, 명판 착지 후 앵커만 맞춘다.

## E1 — 활주구슬·기력구슬 내부 액체 (원문 5)

원문: "활주구슬 내부 액체가 HUD 내부 빈 공간과 거리가 있어 어색. 내부가 꽉 찬 느낌 + 액체 고퀄리티(기력구슬도)".

관제탑 확정 현황:
- 액체는 전부 절차: `scripts/hud/pillar_liquid_drawer.gd` 프레임당 정점색 `draw_polygon` 1회 + `draw_polyline` 표면 글로우 + 파도 띠 2 +
  버블 ≤2. 3단 품질(:44-55): stable-full 48각 원판 / fast LOD(`quality_scale ≤ 0.60`, 13샘플·24각 호) / full(적응 샘플, 최대 260점).
  **플레이어가 실제로 보는 것은 fast LOD**(`BattleRenderQuality` 0.58, :190-193). 정적 HUD LOD 는 글로우만 제거.
- 반경/인셋: 기력구슬 `pillar_gauge_orb_renderer.gd:19 TEXTURED_FRAME_CONTENT_RADIUS_RATIO 1.15` → `pillar_gauge_orb_fill_renderer.gd:21
  inner = radius − 5·scale`. 활주구슬 `pillar_dash_orb_renderer.gd:27-28`(1.15, 토큰 50/55), 아틀라스 활성 시 `get_orb_content_radius`
  = `radius × STATE_ATLAS_INNER_WINDOW_RATIO(≈0.891)`(`pillar_dash_orb_body_renderer.gd:28-43`, 링 내측 70px − 가드 5px = 65px 창) +
  토큰 채움 −5·scale(`pillar_dash_token_fill_renderer.gd:43`). 크롬 링 `pillar_orb_chrome_drawer.gd:6-7`(55/196).
- 자산: `dash_orb_hud_state_atlas_imagegen_v1.png`(720×480, 3×2 셀 240px), `gauge_orb_ki_jade_ornament_imagegen_v1.png`.
- 씰/예산: `pillar_liquid_fast_lod_polygon_smoke`(자기교차 0, GRT-006), `pillar_gauge_orb_stability_smoke`, `pillar_orb_static_layer_cache
  _smoke`(bake-once), `backlog_ei2_dash_orb_state_atlas_smoke`, `stage1_pillar_sensor_orb_bezel_bake_smoke`, `stage3_pillar_hud_lod_smoke`,
  `stage2_pillar_render_budget_smoke`. 이력: `docs/backlog_ei2_rev1_dash_orb_fill_over_atlas_codex_handoff.md`(9/5, 채움이 링을 덮던
  결함 — 원인 `get_orb_content_radius` 가 아틀라스 아래서 raw radius 반환), `docs/stutter_audit_0902_d_orb_liquid_polygon_codex_handoff.md`
  (폴리곤 오류 1,560건 이력).

설계 목표:
1. **꽉 찬 내부**: 액체 창을 링 내측에 정확히 맞춘다 — 아틀라스 링 내측 65px 창에서 가드 5px + 채움 −5·scale 이중 인셋으로 생긴 틈을
   실측해 링 안쪽 그림자 선까지 채운다(픽셀 캡처로 링 내측 경계 측정 → 상수 1개). 기력구슬도 같은 방법(옥 장식 링 내측).
2. **고품질 액체**: 정점색 폴리곤 대신 **베이크 조각 + 셰이더** — 원형 클립 마스크 안에서 (a) 깊이 그라디언트(위 밝고 아래 진함),
   (b) 표면 메니스커스 곡면 + 하이라이트 띠, (c) 느린 2겹 파도(사인 UV 왜곡, 게임플레이 RNG 미사용, 프레젠테이션 RNG/시간만),
   (d) 상승 기포 3~5(작은 베이크 스프라이트, 파티클 또는 절차), (e) 내벽 프레넬 림(ADD, GRT-065: rgb 에 alpha 미리 곱하지 말 것).
   fast LOD/정적 LOD 에서는 파도·기포를 줄이되 **그라디언트·메니스커스는 유지**(현재 fast LOD 가 실제 화면이다).
3. 채움 비율 변화(득점/소모)는 표면이 수평을 유지하며 내려가고, 활주 토큰 소비 시 짧은 출렁임(sloshing) 0.4초.
4. 비용: 프레임당 draw 호출 ≤ 현행 fast LOD 와 동급(폴리곤 1 + 라인 3 + 원 2 ≈ 6), 셰이더 1패스, 텍스처는 부트 베이크. 정적 레이어
   캐시(`pillar_orb_static_layer_cache_smoke`)는 액체가 동적이므로 그 위 레이어로만.
5. 색은 구슬 종류별 팔레트 유지(활주 = 주사/붉은 옻, 보스 = 자수정, 기력 = 옥 청록) — 기존 채움 색 키 재사용.

지시:
1. 링 내측 실측 → 상수화(활주 아틀라스·기력 옥테 각각), 이중 인셋 제거. `backlog_ei2` 씰의 "채움이 링을 덮지 않음" 계약은 유지(경계
   +0px 까지만).
2. 액체 셰이더/조각 작성(`assets/shaders/pillar_orb_liquid.gdshader` 가칭, 베이크 조각은 부트 스텝 선두), `pillar_liquid_drawer` 를 새 경로로
   교체하되 헤드리스/텍스처 부재 fallback 은 현행 fast LOD 유지(GRT-040: fallback 이 조용히 기본이 되지 않게 receipt 로 route 기록).
3. 씰: `pillar_liquid_fast_lod_polygon_smoke` 유지, 신설 `pillar_orb_liquid_shader_smoke` — 실제 pillar 렌더러 관통 route receipt(shader/
   fallback), 채움 0/0.5/1 에서 창 경계 픽셀(비헤드리스 Vulkan) 링 밖 lit=0·링 안 최상단 lit>0, 정적 LOD 분기, 출렁임 0.4초 종료.
   예산 씰(`stage2_pillar_render_budget_smoke`·`stage3_pillar_hud_lod_smoke`) GREEN. 역방향: 셰이더 경로 제거 시 receipt RED.
4. 캡처: 활주(플레이어/보스)·기력 구슬 각 채움 1/0.5/0 (2020×1246 확대), fast LOD 상태 1장, 출렁임 프레임 1장. 사용자 판정용
   before/after 나란히 1장.

## E2 — 층 제목 등장/소멸 연출 (원문 11 모션)

원문: "나타날 때도 주변 HUD 가 애니메이션처럼 멋있게 등장하고 전체적으로 사라지는 고급스러운 기술".

관제탑 확정 현황: `_draw_floor_reveal_title`(`tower_ascent_flow_renderer.gd:2123`) 텍스트만, 알파 선형(카탈로그 `TITLE_FADE_IN_END
0.16`/`HOLD_END 0.78`, 2.0초, 스케일 애니 없음). 상태 `tower_ascent_floor_reveal_state.gd`(진행 0..1, `MAX_VISIBLE_STEP_SEC 0.1`,
검은 막 아래 소모 금지, 클릭 스킵 = 진행 1.0). 애니 드라이브 `tower_ascent_flow_map_overlay_runtime.gd:305-341`. 씰
`tower_floor_entry_title_production_smoke`(starts==1·alpha>0.99·obscured 0·duration≈2.0·스킵·RNG 불변·Vulkan 레그),
`tower_map_floor_reveal_cloud_contract_smoke`(구름 걷힘 계약), `tower_ascent_map_overlay_render_smoke:568`(예산).

설계 목표(목업 image9 참고):
1. 등장(0~0.35초): 먹 번짐 마스크 셰이더로 명판/제목이 안쪽에서 바깥으로 드러남 + 금박 동심 원호 2개가 반대 방향으로 회전하며
   펼쳐짐 + 십자 광선 4개가 중심에서 뻗음(얇은 ADD, GRT-065) + 먹 구름 4~6 조각이 좌우에서 흘러들어 옴(느린 드리프트·저알파).
2. 유지(0.35~1.6초): 원호 아주 느린 회전, 구름 미세 드리프트, 제목 금박 하이라이트 스윕 1회.
3. 소멸(1.6~2.0초): 명판이 먹으로 번져 사라지고(마스크 역재생) 구름은 바깥으로 흩어지며 원호는 축소 + 알파 0. 지도 구름 걷힘
   (`floor_reveal_cloud_contract`)과 타이밍이 겹치지 않게 순서 유지.
4. 총 길이 2.0초·1회 표시·클릭 스킵·검은 막 아래 소모 금지·RNG 불변은 **그대로**(FB2-9 계약). 스킵 시 0.15초 안에 전부 소멸.
5. 정적 HUD LOD/고주사 LOD 에서는 원호·광선 생략, 마스크 번짐은 유지(UI-004 축소 변형).

지시:
1. 연출 계층을 `tower_ascent_floor_reveal_presentation.gd`(가칭, 지도 오버레이 호스트 자식)로 분리하고 `_draw_floor_reveal_title` 은
   여기 위임. 베이크 조각(원호·광선·구름 마스크)은 부트/지도 프리웜 스텝 선두, draw 할당 0(GRT-063: 프리웜 소유자 등록 필수).
   명판 비트맵(배치 D)이 오기 전에는 현행 텍스트 위에 같은 모션을 건다.
2. 정지 프레임 삼각분할 금지(GRT-066): 원호는 `draw_primitive`/베이크 텍스처, 구름은 텍스처 쿼드.
3. 씰: `tower_floor_entry_title_production_smoke` 전 레그 GREEN + 신설 `floor_reveal_presentation_smoke` — 진행 0/0.2/0.9/1.0 에서 각
   요소 알파·스케일 receipt, 스킵 0.15초 소멸, LOD 축소 분기, 프리웜 소유자 부재 시 RED(부트 플랜에서 제거 → RED).
   `tower_ascent_map_overlay_render_smoke:568` 예산 락스텝.
4. 캡처: 등장 0.15초·유지·소멸 0.3초 3장(2020×1246), 정적 LOD 1장. 가능하면 60프레임 연속 캡처를 gif 로.

## 공통
표준 게이트 전체(접촉 .gd 경고 스캔·headless load·diff --check), CI/pre-push 락스텝, 부트 워밍업 플랜 등록. RefCounted 가 소유하는
Node 호스트 수명 함정(자기 free 거부·무한 프리웜 사다리·트리 밖 잔존) 주의 — 샘터 FX(CF) 기록 참조.

## 보고
E1 링 내측 실측표·before/after 캡처·receipt·씰 정/역 라인, E2 타임라인 표·캡처, 브랜치 tip SHA·접촉 경로.
