# 지시문 SP-1 — 수호의 샘터 "기도한다" 결과 연출: 플레이어 캐릭터 중앙 발광 → 빛 폭발 → 대화창 결과 통지(클릭 해제) (Claude 절차 FX 레인)

발행: 관제탑 2026-09-14. 원문: 사용자 실플레이 보고(수호의 샘터 메뉴 캡처, 2000×1170 창).
> "기도한다를 클릭 후 연출이 나타난 뒤에 어떤 효과를 받았는지 플레이어가 인지하기도 전에 바로 공선택 노드 화면으로 넘어감.
> 플레이어의 캐릭터가 가운데 있고 빛나다가 빛이 터지면서 대화창에 '모든 능력치가 3% 증가하였습니다' 이런 걸 알려주는 장치가 필요함."

기준 HEAD: `a9474c7e6` 이후 최신 HEAD. 아래 줄번호는 전부 `a9474c7e6` 기준(인용 파일은 그 시점 워킹과 동일 = clean; `a9474c7e6` 은 샘터 제목 위치만 옮겼다).
격리 브랜치: `claude/spring-prayer-result-reveal-20260914` (착지된 트리 재사용 우선, 새 워크트리면 형제 트리 임포트 캐시 씨딩).
**금지**: 본 트리 `D:/main/bosspong` 편집·통합·푸시·헤드리스 `--import`(에디터 열림). 자기 브랜치에 **커밋** 후 tip SHA 보고. 착지는 관제탑.
레인: 절차 FX(포트레이트 축복 셰이더 + 베이크 조각 + `GPUParticles2D` + `Tween`)와 그 배선(프레젠테이션 상태·입력·대화창·로케일·씰·프리웜)을 한 Claude 세션이 끝까지.
비트맵 신규 생성 없음 — 플레이어 상반신은 기존 정본 `scripts/characters/player_character_portrait_catalog.gd` 6종을 그대로 쓴다.
규율: GRT-003/042(프리웜, 드로우 로드 0)·GRT-045/046(클립은 프레임버퍼 px)·GRT-047(어두운 아트 위 ADD 는 빛이 없다 → 발광은 알파 안 밝은 채움)·
GRT-050(막힌 입력은 폐기, 미루지 않는다)·GRT-062/063(detached 호스트 정리·부트/진입 소유자)·GRT-065(ADD 프리멀티 금지)·GRT-066(4점 쿼드는 `draw_primitive`)·
GRT-022(그린 자리 = 클릭 자리)·★선 긋기 금지, 빛으로(`feedback_godot_vfx_no_cheap_stroke_outlines`)·겹 단위 밀도(`feedback_vfx_ornament_density_not_minimal`)·한국어 존댓말·엠대시 금지.

## 관제탑 확정 현황 (실측)

1. **현행 흐름 = 결과 문구 가시 시간 0.45초.**
   메뉴 "기도한다" 클릭 → `tower_ascent_flow_node_progress.gd:948-953` `begin_guardian_spring_ritual` →
   `tower_guardian_spring_presentation_state.gd:221-245 begin_ritual` PHASE_PRAYER(`PRAYER_DURATION_SEC 2.0` :22) →
   `_advance_timed_phase :423-444` 2초 뒤 `_completed_action_ready` → 선택 갱신 레인 `tower_ascent_flow_runtime.gd:453-454` →
   `_complete_guardian_spring_ritual_if_ready :1380-1395`(`take_completed_action :291-307` 이 PHASE_MENU 복귀 + `_reset_ritual_fx`) →
   `execute_node_action` → `_execute_guardian_spring_action_scoped :1347-1372` → 결과 `message` = `KEY_SPRING_PRAYER_COMPLETED`
   (`tower_ascent_node_modal_localization.gd:356` "모든 능력치가 3.0%p 상승했다!") 가 `record_action_feedback`/상태문구로만 표시 →
   `_arm_guardian_spring_auto_route :1508-1518` → `_advance_guardian_spring_auto_route :1538-1562`: 선택 갱신 2회 ∧
   `GUARDIAN_SPRING_AUTO_ROUTE_HOLD_SEC 0.45`(`tower_ascent_flow_state.gd:272`) 뒤 `_try_enter_route_aim_from_node_modal :965` → ROUTE_AIM.
   사용자 체감 그대로다. 원 계약(`docs/feedback8_guardian_spring_presentation_codex_handoff.md:75` "결과 문구 유지구간")이 0.45초로 구현돼 있었다.
2. **기도 2초 동안 그리는 것**: 석상 글로우 + 의식 백플레이트/링/파편 즉시모드(HEAD `tower_ascent_flow_renderer.gd:6494-6542`; 기도는 :6541 에서 return = 아이콘 없음)
   + FX 호스트 `tower_guardian_spring_ritual_fx_host.gd` PHASE_PRAYER(파문 :952-953, rise 파티클·surge 사인 :997-1000, 폭발 겹 금지 :1001-1003).
   플레이어 캐릭터·결과 텍스트 없음. **오디오 없음**(`begin_ritual :231-233` 은 palm 만 재생).
3. **재사용 정본**
   - 플레이어 상반신: `player_character_portrait_catalog.gd PORTRAIT_SPECS` 6종(RGBA 컷아웃, import lossless). 실측 크기·알파 bbox:
     yeonhwa 1024² (230,128)-(744,903) / smasher 1024² (155,38)-(856,989) / soldier 1536² / blacksmith 1024² / optimus 1146×1372 / viper 1536² (247,63)-(1260,1484).
     캐릭터 id 는 샘터 노드가 쓰는 `_character_context.get_owner_character_type(owner)`(`tower_ascent_guardian_spring_node.gd:1622-1623`).
     개인명은 `CharacterInfoOverlayOwnerState.character_display_name(class_label, character_type)`(선례 `scoreboard_overlay_header_renderer.gd:213-219`).
     ★기준 HEAD 에는 이 포트레이트를 배틀/타워에서 프리웜하는 소유자가 **없다**(`scoreboard_victory_portrait` 공급자는 본 트리 미커밋 WIP `battle_resources.gd` 뿐).
     샘터 프리웜 사다리에서 직접 적재해야 한다(아래 지시 4).
   - 대화창: 공용 RPG 대화 `tower_rpg_dialogue_state.gd`(configure/advance_typing/activate/get_pointer_region/build_visual_model, `DIALOGUE_BOX_RECT (48,520,664,170)`)
     + `tower_rpg_dialogue_renderer.gd:113 draw(canvas, model, static_lod, scene_bitmap_ready, chrome_bundle, body_color, portrait_already_drawn)`.
     크롬 번들은 모든 노드 컨텍스트에 이미 실린다(`tower_ascent_flow_node_progress.gd:186-193 rpg_dialogue_chrome_assets`).
     캠프파이어 결과 대사가 같은 계약: 상태 `tower_campfire_presentation_state.gd:137-190`, 입력 `_handle_campfire_owned_input :603-638`, 그리기 HEAD 렌더러 `:4204-4215`.
   - 의식 FX 호스트: 이미 캔버스 자식 Node2D. `sync_on_canvas/sync_ritual :242-311`(phase ∉ RITUAL_PHASES 면 reset), 베이크 조각 7종
     (`tower_guardian_spring_fx_texture_cache.gd` jade_veil/lotus_seal/water_band/ripple_ring/soul_mote/spirit_wisp/jade_shard), 파티클 4겹(ambient/rise/burst/converge), 트윈 5,
     **제외 클립** `_push_confirmation_clip :808-829`(확인 패널 rect 를 프레임버퍼 px 로 변환해 호스트 겹이 패널을 덮지 않게 — GRT-046 이미 적용). 대화창에도 같은 장치를 쓴다.
     호스트 겹은 캔버스 자식이라 **즉시모드보다 위에** 그려진다는 점을 잊지 말 것.
     PSO 프리웜 `battle_pso_prewarmer.gd:164-166`(step30) + `:792 _prewarm_tower_guardian_spring_ritual_shader_states`.
   - 입력 소유 선례: 확인 패널은 우선 오버레이 라우터(`guardian_spring_chosik_swap_input_router.gd:36-49` → flow `has_pending_guardian_spring_confirmation :1398` /
     `handle_guardian_spring_confirmation_input :1406`; `battle_scene_input_controller.gd:269-277`; modal_gate `:181`). 의식 중 노드 모달 입력은
     `_handle_node_modal_input :483-489` 에서 전부 폐기(GRT-050). 결과 대화창 입력은 이 폐기 분기 **앞**에서 캠프파이어 방식으로 소유하면 된다(우선 라우터 불필요).
4. **씰 현황**: `tower_guardian_spring_presentation_smoke.gd:396-406`(기도 2.0s 뒤 1회 디스패치) ·
   `tower_ascent_guardian_spring_node_smoke.gd:713-800`(★`execute_node_action` **직접 호출** 뒤 0.10+0.36s 에 ROUTE_AIM, wind roll +1 — 직접 호출 경로는 결과 연출 없이 그대로여야 한다) ·
   `:777` 및 `tower_guardian_spring_slot_and_prayer_smoke.gd:740-743`(receipt 문구 "3.0%p") · `tower_node_modal_side_overlay_shortcut_smoke.gd`(의식 중 TAB/M 차단) ·
   `tower_guardian_spring_ritual_fx_smoke.gd`(호스트 수명·LOD·리셋 계수). 본 트리 워킹의 `presentation_smoke`(MM)·`ritual_fx_smoke`(M)·
   `tower_ascent_flow_renderer.gd`(M, 7271줄 삭제 = 렌더러 분할 WIP: 샘터 그리기가 미추적 `tower_guardian_spring_renderer.gd:46-115` 로 이동)는 타 세션 WIP — 기준은 HEAD.

## 지시

1. **프레젠테이션 상태**(`tower_guardian_spring_presentation_state.gd`) — `PHASE_PRAYER_RESULT := "prayer_result"` 를 `RITUAL_PHASES` 에 추가한다
   (그래야 자동 경로 대기 :1545, 사이드 오버레이 차단 :270-283, 의식 입력 폐기 :483-489 가 공짜로 따라온다).
   API: `begin_prayer_result(result_line: String, portrait: Texture2D, speaker_name: String = "") -> bool`(PHASE_MENU 에서만 수락; phase=PRAYER_RESULT, 국면 시계 0, RPG 대화 configure 1줄),
   `is_prayer_result_active()`, `is_prayer_result_dialogue_ready()`(t ≥ BURST_AT), `activate_prayer_result() -> String`(RPG `activate()` 위임: 타이핑 중=전부 표시, 완료=dismiss),
   `dismiss_prayer_result()` → PHASE_MENU + `_reset_ritual_fx()` + RPG reset + 포트레이트 참조 해제. `advance()` 에서 결과 국면은 `_phase_duration_sec()==0` 으로 홀드(현행 :423-428 그대로),
   대사 타이핑은 BURST_AT 이후에만 `_rpg_dialogue.advance_typing(delta)`. `close_scene()` 이 결과 국면도 지우고 `forced_cleanup_count` 를 센다(:145-166 계약 유지).
   타임라인 상수: `PRAYER_RESULT_RISE_SEC 0.45` / `PRAYER_RESULT_BURST_AT_SEC 1.40` / `PRAYER_RESULT_FLASH_SEC 0.35` / 대사 무한(클릭 해제).
   시각 모델(`build_visual_model :358`)에 `prayer_result` 키 추가: {active, t, stage(rise|charge|burst|dialogue), portrait_texture, portrait_rect, veil_alpha, charge, flash,
   rpg_dialogue(=`_rpg_dialogue.build_visual_model(view_size)`; `npc_portrait_rect`/`nameplate_rect`/`nameplate_chrome_rect` 는 빈 Rect2 — 캠프파이어 :312-316 방식),
   input_policy="prayer_result_owned"}. 포트레이트 rect(base 760×750): 중심 x 380, 높이 440, 바닥 y 512(대화창 520 위) → `_scale_rect`.
   결과 국면은 저장에 싣지 않는다(`export_state` 무변; 복원은 메뉴). `take_completed_action()` 이 기도 뒤 호스트를 리셋하므로 결과 진입에서 호스트 재진입이 한 프레임 컷이 된다 —
   `keep_fx: bool = false` 인자를 두어 기도→결과 연속을 택해도 좋다(선택). 어느 쪽이든 결과 종료 뒤 호스트 활성 겹 0 을 씰로 잠근다.
2. **흐름 배선**(`tower_ascent_flow_node_progress.gd`) — `_complete_guardian_spring_ritual_action :1389-1395` 에서 `action_result` 가 accepted∧applied 이고
   `payload.operation == "prayer"` 일 때만 `_node_modal_state.begin_guardian_spring_prayer_result(line, portrait, speaker)`(node_modal_state 위임 1줄씩 — :354-358 선례) 를 호출한다.
   ★`execute_node_action` / `_execute_guardian_spring_action_scoped :1347` 는 무변(직접 호출 경로 = 디버그·씰·F5). 자동 경로 arm 은 기존 자리 그대로이고,
   결과 국면이 RITUAL_PHASES 라 `_advance_guardian_spring_auto_route :1538` 가 해제될 때까지 기다린다(0.45s 홀드는 해제 뒤부터 — 기존 계수 유지).
   입력: `_handle_node_modal_input :466` 의 의식 폐기 분기(:483-489) **앞**에 `_handle_guardian_spring_prayer_result_owned_input(event, view_size)` 를 두고 캠프파이어 :603-638 과 같은 계약 —
   `KEY_ENTER/KEY_KP_ENTER/KEY_SPACE` 프레스(echo 제외), 좌클릭·터치는 press/release 가 같은 `get_pointer_region` 영역일 때만 activate(드래그 무시).
   BURST_AT 이전 입력은 **폐기**(true 반환, 미루지 않음 — GRT-050). ESC 는 dismiss 가 아니라 폐기(스탯은 이미 적용, 되돌릴 것이 없다). dismiss 뒤 `record_action_feedback` 상태문구는 그대로 둔다.
   자동저장은 기존 커밋 시점(`_request_run_autosave` :1371) 그대로; 결과 국면 중 저장이 떠도 복원은 메뉴(정상).
3. **연출** — 호스트 `tower_guardian_spring_ritual_fx_host.gd` 확장 + 새 셰이더 `shaders/tower_spring_prayer_blessing.gdshader`. `RITUAL_PHASES :36-43` 에 `prayer_result` 추가,
   `_on_phase_entered/_apply_phase_state :935-1012` 에 분기, 컨텍스트로 `prayer_result` 모델과 대화창 chrome rect(제외 클립용)를 받는다.
   - 겹(위→아래): 대화창(렌더러 즉시모드, 호스트 전 겹 제외 클립) / 섬광 채움(셰이더 `flash`) / 폭발 파티클(기존 `_burst_particles`: jade_shard+soul_mote, ADD, 프리멀티 금지) /
     충격 링(ripple_ring 1.0→2.6배·0.5s 페이드) / **포트레이트 Sprite2D**(축복 셰이더) / 후광(lotus_seal 금색 틴트 `SOUL_GOLD`, 회전 0.08rad/s, 숨 12%) + 상승 티끌(`_rise_particles` 재중심) /
     어둠 장막(전 캔버스 1장, `Color(0.01,0.04,0.035)` alpha 0→0.55).
   - 타임라인: `0.00~0.45` rise — 장막 0→0.55(ease-out), 포트레이트 alpha 0→1·scale 0.94→1.0·y +18→0(ease-out cubic), 후광 alpha 0→0.6.
     `0.45~1.40` charge — 셰이더 `charge` 0→1: 림 라이트 금-옥 `rim_color (1.0,0.86,0.55)` + 몸 안쪽 밝은 채움 `mix(rgb, glow_color, charge*0.35*breath)`(GRT-047: 알파 안 밝은 채움, 어두운 픽셀에 ADD 하지 않는다),
     후광 scale 1.0→1.22, 상승 티끌 on, 석상 surge 0.22→0.6, 스프라이트 ±1px 저주파 흔들림(카메라 아님).
     `1.40` burst — `flash` 1→0(0.35s) 화이트-골드 채움, `_fire_burst(portrait_center)`(BURST_AMOUNT 그대로, LOD 절반), 충격 링 1회, `_fire_surge_spike(1.0, 0.4)`, `_fire_flash(0.42)`, 오디오 1회(아래).
     `1.40~∞` dialogue — 대화창 등장(기존 RPG 크롬·타이핑 30cps), 포트레이트 `charge` 0.55 유지·후광 숨, 티끌 off.
     dismiss — 장막·포트레이트·후광 즉시 컷 허용(자동 경로 0.45s 홀드와 겹침; 0.25s 페이드를 택하면 보고에 명시).
   - 셰이더 uniform 계약: `charge`, `flash`, `breath`, `rim_color`, `glow_color`, `exclusion_enabled`/`exclusion_rect_px`(기존 3 셰이더와 **같은 이름** — `_set_exclusion :826-829` 가 그대로 먹게).
     림 라이트는 스프라이트 알파의 이웃 샘플 차(4~8탭)로 만든다. 선 긋기 금지.
   - 포트레이트 배치: 텍스처 전체를 높이 440·중심 x 380·바닥 y 512(base) 에 맞춘다. 6종 알파 bbox 편차는 실창 캡처로 확인하고 필요 시 캐릭터별 로컬 y 오프셋 표(호스트 상수)로만 보정 —
     정본 `player_character_portrait_catalog.gd` 는 수정 금지.
   - 오디오: 신규 합성 금지. burst 순간 `play_tower_spring_chosik_learn` 을 프레젠테이션 상태 `_play_audio` 로 1회(선례 :231-233). 전용 SFX 는 사용자 제공 대기(보고 명시).
4. **프리웜·수명** — 포트레이트 텍스처는 `tower_ascent_flow_state.gd:617 prewarm_guardian_spring_presentation_assets()` 에서 현재 캐릭터 1장을
   `ProjectResourceLoader.load_texture(PlayerCharacterPortraitCatalog.get_portrait_path(type))`(경로 캐시 공유 → 캐릭터 선택에서 이미 올렸으면 히트)로 적재해 프레젠테이션 상태에 보관한다.
   드로우·첫 결과 프레임에 로드 0(GRT-003/042). 타워 진입 콜드 프리웜 usec 전후 델타를 측정해 보고. 캐릭터 타입은 flow 의 `_active_owner` 로 해석(샘터 노드 :1622 와 같은 컨텍스트).
   셰이더는 `RitualFxHost.prewarm_shaders :154` 목록 + `battle_pso_prewarmer.gd:164-166`(step30) / `:792` 등재(`battle_shader_pso_coverage_seal_smoke` 인벤토리 개정).
   포트레이트 Sprite2D·장막·후광은 `_build_children :444` 에서 만들고 텍스처만 결과 시작 시 대입(드로우/sync 경로 할당 0). 종료·`close_scene`·스테이지 전환·강제 정리에서
   텍스처 참조 해제·파티클 off·트윈 kill(GRT-062). LOD 는 `_apply_quality_lod :1110` 규칙 그대로(파티클 절반; 후광은 스프라이트 1장이라 유지).
5. **로케일 7종**(ko/en/zh/ja/es/pt/ru, `tower_ascent_node_modal_localization.gd`) 신규 키 `KEY_SPRING_PRAYER_RESULT_LINE := "tower_ascent.node_modal.guardian_spring.prayer_result_line"`:
   ko "모든 능력치가 {bonus}% 증가하였습니다." / en "All stats increased by {bonus}%." / zh "所有属性提升了{bonus}%。" / ja "すべての能力値が{bonus}%上昇しました。" /
   es "Todas las estadísticas aumentaron un {bonus} %." / pt "Todos os atributos aumentaram {bonus}%." / ru "Все характеристики повышены на {bonus}%."
   `{bonus}` 는 정수 서식("3"; 3.5 면 "3.5") — 공용 헬퍼 `format_bonus_pct(value: float) -> String` 을 두고 결과 대사에 쓴다.
   기존 receipt `KEY_SPRING_PRAYER_COMPLETED`("{bonus}%p 상승했다!")·카드 설명 `{bonus}%p` 는 **문구·서식 무변**(씰 3곳 "3.0%p" 잠금 유지; 표기 통일은 사용자 결정 대기 — 아래 D1).
   명패(speaker) 는 비운다(시스템 통지). 두 번째 대사 줄은 넣지 않는다(D3).
6. **렌더러** — HEAD `tower_ascent_flow_renderer.gd:6231-6246`(분할 WIP 착지 시 동일 헝크는 `tower_guardian_spring_renderer.gd:79`): 의식 국면 목록에 `"prayer_result"` 추가 →
   석상(:6241) 그린 뒤 `_draw_guardian_spring_ritual`(prayer_result 면 백플레이트/링/파편/모트 생략) → 호스트 sync(컨텍스트에 `prayer_result` 모델 + 대화창 `dialogue_chrome_rect` 제외 클립) →
   대화창은 `TowerRpgDialogueRenderer.draw(canvas, rpg_model, static_lod, true, chrome_bundle, body_color, true)`(scene_bitmap_ready=true·portrait_already_drawn=true → 절차 초상 안 그림).
   **신규 그리기 코드는 새 모듈 `scripts/tower_ascent/tower_guardian_spring_prayer_result_renderer.gd`(static) 에 두고 god 파일에는 위임 ≤10줄**(분할 WIP 충돌 최소화).
   대화창 chrome rect 안에 호스트 발광 픽셀이 0 이어야 한다(확인 패널 선례와 같은 제외 클립; 캡처로 판정).
7. **씰** `tests/tower_guardian_spring_prayer_result_smoke.gd`(CI/pre-push 락스텝 등재, `print("...: ok")` 종단 라인):
   (a) 의식 경로: begin_ritual(prayer) → 2.0s → `_complete_guardian_spring_ritual_if_ready` → phase==prayer_result, prayer_count 1(1회 적용), `has_active_guardian_spring_ritual()` true,
       선택 갱신 10×0.10s 뒤에도 NODE_MODAL(자동 경로 미발화).
   (b) 입력: t<1.40 의 Enter/클릭 폐기(phase 유지·dispatch 0), t≥1.40 첫 activate = 타이핑 스킵(visible_character_count==length), 둘째 = dismiss → PHASE_MENU → 이후 0.10+0.36s 에 ROUTE_AIM,
       wind roll 정확히 +1(기존 `:713` 파리티 헬퍼 재사용). press/release 영역 불일치(드래그)는 무시. ESC 는 phase 유지.
   (c) 직접 경로 무변: `execute_node_action(prayer)` 직접 호출은 결과 국면 없이 0.10+0.36s 에 ROUTE_AIM(기존 `:760-800` 이 그대로 GREEN 임을 함께 확인).
   (d) 수명: dismiss / close_scene / 스테이지 전환 뒤 호스트 활성 파티클 0·트윈 0·포트레이트 텍스처 null·visible false; 결과 중 close_scene 은 forced_cleanup_count +1.
   (e) 프리웜: 타워 진입 프리웜 뒤 포트레이트 캐시 존재, 결과 첫 프레임 ResourceLoader/파일 프로브 0(기존 프레젠테이션 씰의 계수 방식 재사용), 새 셰이더 PSO 목록 등재.
   (f) 사이드 오버레이: 결과 중 `can_open_node_modal_side_overlay()` false(`tower_node_modal_side_overlay_shortcut_smoke` 확장 또는 본 씰).
   (g) 로케일 7종 키 존재·`{bonus}` 서식 "3"·receipt 문구 무변.
   역방향(반증, 공허 GREEN 증명 동반): (i) `_complete_guardian_spring_ritual_action` 의 begin 호출을 뺀 사본에서 (a) RED; (ii) 결과 국면을 RITUAL_PHASES 에서 뺀 사본에서 (a) 자동 경로 미발화 레그 RED;
   (iii) 입력 게이트의 BURST_AT 비교를 뺀 사본에서 (b) 폐기 레그 RED.
   기존 씰 개정: `tower_guardian_spring_ritual_fx_smoke.gd` 의 RITUAL_PHASES 계수/인벤토리, `presentation_smoke :396-406` 은 HEAD 기준 GREEN 유지 확인(워킹 MM 은 타 세션).
   픽셀: Vulkan 실창 2020×1246, 새 QA `tools/tower_guardian_spring_prayer_result_visual_qa.gd` + 래퍼 `run_tower_guardian_spring_prayer_result_visual_qa.ps1`
   (`run_tower_guardian_spring_ritual_fx_visual_qa.ps1` 복제: `-AllowDuringPlay`·BelowNormal·PID/시각 고유 로그, content_scale DISABLED). t=0.3 / 1.0 / 1.45 / 2.4(대사 완료) 4장 × 2캐릭터(smasher 1024², viper 1536²):
   포트레이트 bbox 안 lit(강한 임계) > 0, 대화창 chrome rect 안 호스트 발광 픽셀 0, 1.45 프레임 평균 휘도 > 1.0 프레임, 레터박스 밖 겹 0.
8. **공통 게이트**: 접촉 .gd `./tools/run_warning_scan.ps1 -Paths`, `./tools/run_headless_load_check.ps1`, `git diff --check`, 프레임당 할당 0(sync/draw 경로), CI/pre-push 락스텝(새 씰 등재),
   기존 샘터 씰 12종(현황 4 목록 + `tower_ascent_guardian_spring_node_smoke`) 전부 GREEN. 본 트리 WIP(렌더러 분할·presentation_smoke MM·battle_resources 포트레이트 spec)와 겹치지 않게 HEAD 기준으로만.

## 사용자 결정 대기 (관제탑 제안값 — 회신 없으면 제안값으로 진행)

- D1 문구·표기: 결과 대사는 사용자 예시 그대로 "모든 능력치가 3% 증가하였습니다."(존댓말). 기존 receipt/카드는 "3.0%p" 유지(feedback8 결정). 표기 통일("%p"↔"%", "3.0"→"3")은 별건 회신.
- D2 스킵: burst 전 1.4초는 스킵 불가(기도 2초와 같은 정책), 대사는 2클릭(타이핑 스킵 → 해제).
- D3 명패·줄 수: 명패 없음(시스템 통지), 한 줄. 대안 = 캐릭터 개인명 명패 + 둘째 줄("샘의 기운이 몸에 스며듭니다" 류 — 서사 문구는 사용자 소유라 관제탑이 짓지 않는다).
- D4 전용 SFX: 없음 → `tower_spring_chosik_learn` 재사용.

## 보고

파일별 diff 요지, 타임라인 실측 t 표, 포트레이트 6종 배치 표(bbox·로컬 오프셋), 재사용 오디오 큐, 씰 정/역 라인(래퍼 종단 라인·PASS/FAIL 수치), 캡처 8장 경로,
타워 진입 콜드 프리웜 델타, 기존 샘터 씰 12종 결과, 브랜치 tip SHA·기준 SHA, D1~D4 중 제안값과 달리 한 것.
