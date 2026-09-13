# 지시문 피드백25 배치 E — Claude 절차 FX 3건: 층 전환 불씨 비행·충전 / 금기개함 개함 광 폭발 / 스테이지 클리어 보스 영혼 승천 소멸 (Claude)

발행: 관제탑 2026-09-13. 원문: `피드백25.hwpx` 2(연출)·4(연출)·6. 참조 `D:/tmp/fb25_ref/image3.png`(명패 목업). 색인 `docs/feedback25_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD(`57f45e2a1` 이후). **E3 부터 착수**(독립). E1 은 배치 B 착지 뒤, E2 는 배치 C 배선 착지 뒤 그 위에서.
격리 워크트리 신규 `claude/fb25-e-fx-20260913`(E3) — E1/E2 는 착수 시점 HEAD 로 별도 브랜치(`claude/fb25-e1-…`, `claude/fb25-e2-…`)를 따도 된다.
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 **커밋** 후 SHA 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
레인: 절차 FX(베이크 조각 + `.gdshader` + `GPUParticles2D` + `Tween`)는 Claude 가 저작·배선·프리웜·수명·게이트까지 끝낸다. 비트맵 imagegen 은 없음(C 가 함 크롬 소유).
규율: ★[[feedback_godot_vfx_no_cheap_stroke_outlines]](선 금지·빛으로), ★[[feedback_vfx_ornament_density_not_minimal]](겹 단위), GRT-003/042(프리웜)·GRT-045/046(클립)·
GRT-047(어두운 아트에 ADD 는 빛이 없다 — 발광 겹은 밝은 채움 레이어)·GRT-062/063(detached 호스트 부모탐색·부트 소유자)·GRT-065(ADD 프리멀티)·GRT-066(`draw_primitive`)·
GRT-039(스폰 프레임 글라이드: 정지 오버레이 호스트 `physics_interpolation_mode=OFF`)·★★RefCounted 소유 Node 수명 함정 3종([[project_feedback22_cf_guardian_spring_fx]]).
선례 호스트: `scripts/hud/ember_victory_fx_host.gd`(`battle_field_fx_host.gd` 기반, prewarm/begin/sample/snap/tear_down, 줄 좌표 `Row.build_side_layout`).

## E3 — 스테이지 클리어: 무혼 보상 연출 뒤·하이라이트 전에 보스가 힘을 잃고 영혼이 분해되어 하늘로 승천하며 증발 (원문 6)

관제탑 확정 현황(줄번호 57f45e2a1):
- 승리 흐름 `battle_scene_match_flow_driver.gd:384-401 _try_start_victory_presentation`: 탑 런 = `_try_start_victory_margin_transform(:411-461)` →
  불씨 모드 `scoreboard_state.start_ember_victory_transform(:293-315)`(E3 착지, 총 ≤5.2s, 스킵 `snap_to_hud`) → finish → `:518-525 _finish_victory_margin_transform`
  → `:464-509 _try_start_victory_highlight_or_loot`(하이라이트 `victory_highlight_playback_state.start(:75)` → `_finish_victory_highlight :529` → 전리품 → 결과).
  비탑(F5 직접 진입)은 margin transform 이 false → `_release_final_victory_scoreboard_handoff` → 같은 `_try_start_victory_highlight_or_loot`.
  **두 경로가 합류하는 `_try_start_victory_highlight_or_loot` 진입 직전이 삽입점**.
- 보스는 승리 뒤 **defeat 포즈**로 그려진다: `battle_draw_actor_context.gd:817-820` 가 `victory_loot_result_context`(`boss_defeat_active / boss_result_frame / boss_defeat_frame`,
  텍스처 `boss_defeat_sheet :791`)를 렌더러 컨텍스트에 합치고, 스테이지 보스 렌더러가 분기한다(stage1 `:231-234`, stage2 `:135`, stage3 `:290`, stage6 `:137`,
  stage7 `:229/:422`, stage8 `:240/:403`; 4·5 는 각자 확인). 보스 draw 진입점은 9 스테이지 액터 렌더러의 `boss_renderer.draw(canvas, context, shake_offset)` 1줄씩
  (`stage1_actor_renderer.gd:69`, stage2 `:96/:98`, stage3 `:100/:103`, stage4 `:109`, stage5 `:74`, stage6 `:84`, stage7 `:80`, stage8 `:77`).
- 하이라이트 리졸버 `victory_highlight_actor_resolver.gd:198-258` 는 걷기 시트만 텍스처로 풀고 나머지 포즈는 실루엣(fail-closed) → 승천 원본으로 부적합.
- 모달/입력/업데이트/드로우/리셋 등록 선례: `battle_scene_modal_gate_controller.gd:8-9`(물리 차단 목록), `battle_frame_flow_controller.gd`(update), `battle_scene_drawer.gd:75/347/915`
  (loot 드로우 분기), `battle_scene_input_controller.gd:180`(하이라이트 입력), `match_reset_controller.gd:114`(리셋), deps `battle_frame_flow_deps_builder.gd` +
  `battle_scene_update_prewarm_key_sets.gd`(★deps get_instance 추가 시 프리웜 키 동반 — 41619c086 교훈), `battle_scene_state.gd DEFAULT_VALUES`(GRT-017).

지시:
1. **비트 상태** `scripts/core/boss_soul_ascension_state.gd`(RefCounted, 물리 차단 모달): `start(owner, registry, finish_callback) -> bool`, `update(delta)`, `handle_input(event)`
   (0.5s 이후 확인 입력 = 스킵 → 끝 상태로 스냅), `is_active()`, `reset()`. 삽입: match_flow_driver 에 `_try_start_boss_soul_ascension(registry, owner, next_callable)` 를
   두고 `_finish_victory_margin_transform` 와 비탑 경로 양쪽에서 `_try_start_victory_highlight_or_loot` **직전**에 호출(finish → 기존 `_try_start_victory_highlight_or_loot`).
   실패(보스 텍스처 없음·온라인·`is_match_won()==false`)면 false → 현행 흐름 그대로(fail-closed). 적용 범위 = 온라인 제외 모든 보스전(색인 "관제탑 제안값", 사용자 회신 시 조정).
   물리 차단·루프 오디오 정지·쿨다운 일시정지는 형제 모달의 훅을 **상속하지 않는다**(GRT-058·034) — 모달 게이트 목록·`gameplay_loop_audio_cleanup` 등록·리셋 목록에 등재.
2. **보스 외형 스냅샷**(권고 = (A), 안 되면 (B)):
   (A) 부트에서 프리웜한 `SubViewport`(512², `transparent_bg=true`, `render_target_update_mode=ONCE`) 아래 CanvasItem 이 비트 시작 프레임에 **현재 스테이지 액터 렌더러의
   `boss_renderer.draw(self, actor_context, Vector2.ZERO)`** 를 1회 호출(CanvasItem `position` 으로 보스 화면 중심을 뷰포트 중심으로 평행이동, 컨텍스트 무편집) →
   `ViewportTexture` 가 영혼 원본. 체력바/상태 오버레이가 같이 그려지면 컨텍스트 플래그로 끈다(캡처로 확인). GRT-005/042: 뷰포트는 부트 소유자가 만들고 비트는 소비만.
   (B) 스테이지 렌더러에 `resolve_boss_sheet_selection(context) -> {texture, region, flip_h, visual_rect}` 공개 API 를 추가해 같은 선택을 읽는다(9 렌더러 감사, 목록 보고).
   둘 다 실패 시 하이라이트 리졸버의 걷기 시트 프레임(폴백, 보고에 명시). 텍스처 획득은 비트 시작 1프레임뿐(드로우 경로 할당 0).
3. **라이브 보스 숨김**: 비트 동안 액터 컨텍스트에 `boss_soul_ascension_hidden=true` 를 싣고 9 진입점(위 줄번호)에 `if not …: boss_renderer.draw(...)` 1줄 게이트.
   그림자·체력바 등 보스 부속도 같은 플래그로 숨긴다(스테이지별 확인). 비트 종료·리셋·전환 경계에서 플래그 해제(GRT-062).
4. **연출(총 2.4s, 스킵 0.5s 이후)** — 호스트 `scripts/effects/boss_soul_ascension_fx_host.gd`(`battle_field_fx_host.gd` 기반, 플레이필드 클립 안 GRT-045):
   - `0.0~0.5` 힘을 잃음: 몸(스냅샷 스프라이트) 채도 −70%·명도 −35% 로 0.35s, 6px 가라앉음, 발밑 먼지 퍼프(`GPUParticles2D` 1겹, 갈색·MIX) + 짧은 저주파 흔들림(카메라 아님, 스프라이트 ±1px).
   - `0.5~1.8` 영혼 분해·승천: 몸에 **디졸브 셰이더**(`.gdshader`: 노이즈 임계 `dissolve` 0→1 을 아래→위 구배로, 경계선 1.5px 에 청백 발광 림 — GRT-047: 림은 밝은 채움 색으로 ADD),
     동시에 같은 스냅샷의 **영혼 사본**(청백 `Color(0.55,0.85,1.0)` 틴트, alpha 0.65, ADD, 프리멀티 금지 GRT-065)이 몸 위치에서 위로 140px×scale 상승(ease-in-out) + 좌우
     3px 흔들림 + 살짝 커짐(1.0→1.12). 사본 뒤에 위스프 파티클 1겹(위로 흐르는 청백 점, 24~40개, 시드 고정 RNG 독립).
   - `1.8~2.4` 증발: 사본이 상단에서 24~40개 영혼 티끌로 부서져(파티클 버스트, 상승·감속·페이드) 흩어지고 소프트 블룸 조각 1(베이크 헤일로) 이 0.3s 부풀며 사라진다.
     끝 0.2s 홀드 뒤 finish → 하이라이트.
   - 겹: 스냅샷 스프라이트 ×2(몸/영혼) + 디졸브 셰이더 1 + 파티클 2겹 + 베이크 헤일로 1. 선 긋기 금지. 어두운 스테이지(4·6·8)에서도 읽히게 영혼 사본의 발광은 스프라이트
     자체 밝기(GRT-047 `intensity` 하한).
   - 오디오: 기존 큐 재사용(영혼/유령 계열 — 후보 `smasher_ghost_possession` 류, 또는 `play_tower_floor_reveal` 의 스윕). 새 합성 금지, 전용 SFX 는 사용자 제공 대기(보고 명시).
5. **저성능 LOD**: `BattleRenderQuality.is_fps_cap_lod_active()/is_high_refresh_lod_active()` 면 파티클 수 절반·헤일로 생략, 타임라인 동일(UI-004).
6. **프리웜·수명**: 셰이더 PSO 프리웜(`battle_pso_prewarmer.gd` 선례 — E3 가 `ember_victory_light` 을 어떻게 등록했는지 따라라), 스냅샷 뷰포트/스프라이트/파티클은
   부트에서 생성(GRT-063 부트 소유자), 비트마다 재사용. `tear_down` 은 score/serve/reset/cancel/scene exit 전부(GRT-062 씰 `battle_fx_scope_contract_smoke` 인벤토리에 등재).
7. **씰** `tests/fb25_e3_boss_soul_ascension_smoke.gd`: (a) 탑·비탑 승리 경로 모두 비트가 하이라이트 **앞**에 1회(콜 순서 단언), 온라인/무텍스처 fail-closed 로 0회 (b) 비트 중 물리
   차단·루프 오디오 정지·보스 숨김 플래그, 종료 후 해제 (c) 스킵 0.5s 이전 무시·이후 즉시 finish (d) 파티클/스프라이트 수명: 종료 뒤 활성 0, 리셋 뒤 0 (e) 프리웜 계획에
   호스트·뷰포트 등재(`battle_boot_resource_prewarm_smoke` 확장). 역방향: 삽입 호출을 뺀 사본에서 (a) RED; 숨김 게이트 1곳 뺀 사본에서 (b) RED.
   픽셀(Vulkan 실창 2020×1246, 스테이지 1·4(어두움)): t=0.4 / 1.2 / 2.0 3장 × 2 스테이지, 영혼 사본 bbox 안 lit(강한 임계) > 0·상단 밖 0(클립).

## E1 — 층 전환 불씨: 명패 배지에서 상단 띠 불씨 줄로 날아가 슬롯을 하나씩 켠다 (원문 2 연출; 배치 B 착지 뒤)

관제탑 확정 현황: 배치 B(`docs/feedback25_b_floor_ember_charge_codex_handoff.md`) 가 arrive_vanish 와 map_fade_out 사이 `ember_charge` 세그먼트, 시각 모델
`get_floor_ember_charge_visual_model()`(§B3: active·count·elapsed_sec·origin·targets·arrival_times·arrived·skipped·hud_available — `targets[i]` 는 기존 점등 옆 슬롯부터 바깥쪽 순서, B rev1 정정), 표시 잔액 마스킹, 도착 오디오, 배지 앵커 영수증을
소유한다. E1 은 **그리기만** 소유한다: 모델을 읽어 origin → targets[i] 비행과 도착 점등 강조를 그린다. 타이밍·수량·경제는 건드리지 않는다.

지시:
1. 호스트 `scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd`(스크린 공간: 풀스크린 지도 위·상단 띠 아래가 아니라 **띠 위**에 그린다 — 후행 띠 패스(F2 `battle_scene_drawer.gd:124`
   부근) 뒤에 부착; 레터박스 포함 뷰포트 전체가 캔버스이므로 GRT-045 클립은 뷰포트 rect). 부트 프리웜, 지도 전환 경계 tear_down(GRT-062).
2. 연출: `elapsed < LEAD` 배지 불꽃이 커지며 떠오름(1.0→1.3, 위로 8px) → 각 i 는 `arrival_times[i]-FLIGHT` 에 출발해 베지어(제어점 = 위로 볼록, 시드 고정 RNG 독립)로
   `targets[i]` 도착, 꼬리 `GPUParticles2D` 1겹(청백, ADD, 프리멀티 금지) + 불꽃 스프라이트(`PIECE_HUD_FLAME_BLUE` 재사용) → 도착 프레임에 베이크 헤일로 팝(0.25s)과
   슬롯 점등은 B 의 재점등 포락이 맡는다(중복 발광 금지: E1 헤일로는 0.25s 만). `skipped` 프레임에 모든 비행체 즉시 소거·마지막 헤일로 1회. `hud_available=false` 면
   targets 폴백 위치로 같은 연출(사라지지 않음).
3. 겹: 스프라이트 count + 꼬리 파티클 1 + 헤일로 조각 1. 선 긋기 금지.
4. 씰 `tests/fb25_e1_floor_ember_charge_fx_smoke.gd`: 모델 픽스처(count 3)로 t 별 활성 비행체 수·도착 후 0·스킵 후 0·경계 tear_down 뒤 자식 활성 0; 역방향: 도착 처리 뺀 사본에서
   비행체 잔존 RED. 픽셀: 2020×1246 세그먼트 중간 1장(비행 2개 + 슬롯 1 점등) + 종료 1장.

## E2 — 금기개함 개함 순간: 빛 폭발·자개 광택·먼지/불티 (원문 4 연출; 배치 C 배선 착지 뒤)

관제탑 확정 현황: C 가 `pandora_casket_layout.phase(t)`(t = `timer_frames/60`) 타임라인·함 몸체/뚜껑/아이템 함 rect 를 소유한다. 뚜껑 열림 시작 t=0.75 가 트리거,
0.95~1.55 아이템 함 튀어나옴. 오버레이 드로우는 `battle_scene_overlay_frame_controller.gd:233-238`(pandora 분기) — E2 호스트는 그 분기에서 C 드로어 **앞뒤 두 패스**로
(몸체 뒤 = 안광, 함 위 = 폭발·불티).

지시:
1. 호스트 `scripts/effects/pandora_casket_open_fx_host.gd`: t 를 C 의 `phase(t)` 로 읽는다(자체 시계 금지 — 스킵 시 C 가 t 를 점프하면 같이 점프).
   - `0.35~0.75` 뚜껑 틈에서 새는 금빛 안광(뚜껑 하단선 따라 얇은 밝은 채움 띠 + 위로 새는 광선 조각 2~3, 알파 0→0.8 맥동).
   - `0.75` 폭발: 베이크 방사 플레어 1(0.35s, 1.0→2.2 배·ADD) + 자개 광택 스윕(함 몸체 위를 지나가는 무지개빛 밴드 셰이더, 0.5s, 몸체 rect 안 클립) + 금가루 파티클
     (60~90개, 위로 분수·감속·반짝임 ADD) + 먼지 퍼프(MIX, 갈색 저알파) 1겹.
   - `0.95~1.55` 아이템 함이 튀어나올 때마다 작은 스파크 팝(각 6~10개) + 착지 먼지.
   - `≥1.55` 함 속 잔광(느린 맥동 0.4~0.6 알파) 유지, 호버/선택 발광은 C 소유(중복 금지). 확정 꼬리에서 잔광 페이드.
2. 겹: 플레어 조각 1 + 광택 셰이더 1 + 파티클 3겹 + 안광 조각. GRT-047: 어두운 함 위의 ADD 발광은 밝은 채움 색. GRT-066: 쿼드는 `draw_primitive`. 프리웜 = C 의 텍스처
   프리웜 단계와 같은 게이트(`pandora_legacy` 장착 런만).
3. 씰 `tests/fb25_e2_casket_open_fx_smoke.gd`: t 경계별 활성 겹, 스킵(t 점프) 뒤 잔존 0, 확정 뒤 tear_down, 미장착 런 프리웜 0. 역방향: t 를 자체 시계로 되돌린 사본에서 스킵 레그 RED.
   픽셀: 2020×1246 t=0.6/0.8/1.2 3장, 플레어 강한 임계 lit > 0·함 밖 클립 0(광택).

## 공통
표준 게이트 전체(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝(새 씰 등재), 실창 Vulkan 캡처. 프레임당 할당 0. 표시 RNG 는 게임플레이 RNG 와 분리.

## 보고
항목별(E3 → E1 → E2) diff 요지, 스냅샷 방식 (A)/(B)/폴백 중 무엇이 실제로 도는지와 스테이지별 표, 씰 정/역 라인, 캡처 목록, 임시 오디오 큐, 브랜치 tip SHA·기준 SHA.
