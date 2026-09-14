# RS-FX-1 — 검기파 칼날 절차 표현 + 접촉 불티 + 보스 적중 파열 (Claude FX 지시문, 2026-09-14)

기준선: 본 트리 `b599abda6`(RS-5 착지) 이후 최신 HEAD 재스냅샷. 브랜치 `claude/viper-ricochet-slash-fx-20260914`.
격리 워크트리·격리 브랜치에서 작업하고 커밋해 SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지.
착지는 관제탑. 새 완전시딩 트리 금지(잠기지 않고 `status --porcelain` 0 인 기존 게이트 트리 재사용;
`E:/claude_tmp/bosspong_sound_gate_db055c3e1` 은 detached `b599abda6`).

절차 FX(베이크한 텍스처 조각 + `.gdshader` + `GPUParticles2D` + `Tween`) = Claude 레인. 게임플레이 상태·판정·
밀기·기력·입력(`viper_skill_ricochet_slash_runtime.gd` 의 `apply_ball_motion`/`try_update_or_activate`)은 **무변**.
보이는 것만 바꾼다.

## 0. 목표 (사용자 실플레이 후속, 2026-09-14)

1. **접촉 불티**: 칼날이 공을 밀고 있는 동안(밀기 접촉 프레임) 칼과 칼이 부딪힐 때 튀는 **아주 미세한 불티**가
   접촉점에서 튄다. 작고 짧고 드문드문. 이탈·해제 프레임엔 조금 더 튀고 끝.
2. **칼날 본체 업그레이드**: 지금은 월담야습 트레일 비트맵을 붉게 틴트한 쿼드 + `draw_line` 잔광(임시). 이걸
   텍스처 조각 + 셰이더 + 파티클 + 트윈 조합으로 올린다. **은은하게** — 대놓고 발광하는 검기가 아니라 날 선
   붉은 강철이 미세하게 숨 쉬는 느낌. 잔광은 선이 아니라 빛(`feedback_godot_vfx_no_cheap_stroke_outlines`).
3. **보스 적중 파열**: 보스가 칼날에 맞는 순간 **팍 하고 튀기는** 파티클. 짧고 강한 방사형 파편 + 한 번의 섬광.
   여기는 은은함의 예외다(적중 확인 신호). 단 0.2초 안에 사그라진다.

## 1. ★현행 구조 (관제탑 실측 — 재조사 금지)

- 상태 컨텍스트 `viper_skill_ricochet_slash_runtime.get_actor_draw_context()`(`:308-`)가 내보내는 키:
  `ricochet_slash_state`, `ricochet_slash_projectiles [{pos, vel, life_ratio}]`, `ricochet_slash_swing_elapsed`,
  `ricochet_slash_facing`, `ricochet_slash_recoil_ratio`, `ricochet_slash_current_pos`(+ 참격 구간 `player_hit_*`).
  검기 엔트리 내부 필드(런타임 소유): `carrying`, `carry_frames_left`, `ball_hit_cooldown`, `boss_hit`, `trail[<=10]`.
  **접촉 상태와 보스 적중 순간이 컨텍스트에 없다** → §2A 에서 표시 전용 키를 추가한다.
- 밀기 접촉 계산(`apply_ball_motion`, RS-5): `normal = normalize(ball_pos - contact_pos)`, 접촉점 = `contact_pos + normal * 14`.
  이탈 = 앞면 70도 이탈 또는 거리 > 반경 합 +6(속도 덮어쓰기 없음). 만료/보스/소멸 해제 = `_queue_carry_release`.
  보스 적중 = `projectile["boss_hit"] = true` 후 그 프레임 필터로 제거 + `_presentation._start_blast_vfx(pos, pos, true)`.
- 현행 드로우 `draw_effects(canvas, shake_offset, node_fx_layout)`(`:230-`): 월담야습 `_presentation`(WallLeap 인스턴스)의
  `_blade_trail_texture`(`viper_air_blade_trail_imagegen_v1.png`, 소스 rect `BLADE_TRAIL_SOURCE_RECT`)를 `draw_primitive`
  쿼드(along -122/+26, across +-32, `BLADE_TINT (1.0,0.34,0.26)`)로, 잔광은 `draw_line` 5px, 반사 스파크는
  `ImpactFlareTextureCache.draw_sparkle`(반경 26), 발사 버스트는 월담야습 `BLADE_BURST_*`, 보스 적중은
  `_draw_blast_vfx_fallback`(주황 불 폴백). 호출부는 `viper_skill_draw_runtime.gd:29`(perf 라벨 `viper.skill.ricochet_slash`).
- FX 호스트 전례: `viper_wall_leap_blast_fx_host.gd`(Node2D, 스크린 좌표 `node_fx_layout.render_scale/game_offset` 변환,
  `_playfield_clip` Control(clip_contents) 로 플레이필드 클립, `prewarm_assets_step`/`prewarm_runtime_nodes`,
  `sync_state(dict, active)`), 생성은 `viper_skill_wall_leap_runtime._get_or_create_blast_fx_host(canvas)`, 프리웜은
  `viper_skill_runtime.prewarm_runtime_nodes(owner)`(`:308`) 에서. `node_fx_layout` 은 draw 호출에 이미 들어온다.
- 텍스처 조각 캐시 전례: `scripts/effects/impact_flare_texture_cache.gd`(sparkle/glow/burst 베이크, 가시 반경은 베이크
  반경의 약 0.55배 = `reference_impact_flare_glow_texture_visible_radius`), `afterglow_fluid_texture_cache.gd`.
  셰이더 전례: `shaders/mythic_arc_flow.gdshader`(흐르는 결), `shaders/stage5_hongryun_flame.gdshader`, 플레이필드 클립용
  `shaders/playfield/*.gdshader`(GRT-046: 캔버스 단위 rect 를 프레임버퍼 픽셀로 변환해 올린다).
- 오디오: 반사 시 `play_wall_hit` 재사용 중. 접촉 불티·파열 오디오 **없음**(이번 배치 무변, 예산 225).
- 함정 요약: ADD 는 프리멀티플라이 금지(GRT-065), 어두운 아트에 ADD 는 빛이 없다(GRT-047), 4점 쿼드는
  `draw_primitive`(GRT-066), detached 호스트는 플레이필드 클립 필수(GRT-045), 드로우 경로 `load`/`new()` 금지(GRT-003),
  드로어는 상태 시계만 소비(GRT-007), 호스트는 score/serve/reset/cancel 정리(GRT-062), 스폰 프레임 보간 글라이드
  (GRT-039: `physics_interpolation_mode = OFF`).

## 2. 구현 계약

### A. 표시 전용 컨텍스트 키 (런타임 파일 최소 접촉)

`get_actor_draw_context()` 의 검기 엔트리에 `"contact": {"active": bool, "point": Vector2, "normal": Vector2, "slip": float}`
와 `"released_frame": bool`(그 프레임에 이탈/해제됨)을 추가하고, 컨텍스트 최상위에 `"ricochet_slash_boss_hit": {"active": bool,
"pos": Vector2, "dir": Vector2, "serial": int}`(보스 적중 프레임에 1회 갱신, serial 증가)를 추가한다. 값은 `apply_ball_motion`
이 이미 계산한 `normal`·`contact_pos`·적중 위치를 엔트리/런타임 필드에 저장해 둔 것을 읽기만 한다(밀기 수식·판정 무변,
`slip` = `1 - dot(normal, dir)` 로 빗맞음 정도). `viper_ricochet_slash_smoke` 의 스키마 씰이 키 집합을 고정하고 있으면 그 씰만
새 키로 갱신한다. 다른 게임플레이 씰 값은 하나도 바뀌면 안 된다(845 checks 그대로 GREEN).

### B. 칼날 본체 = 텍스처 조각 + 셰이더 스프라이트 (호스트 `viper_ricochet_slash_fx_host.gd` 신규)

- 호스트: `Node2D`, 월담야습 폭발 호스트와 같은 스크린 좌표 변환·`_playfield_clip` 패턴. 검기 최대 2발 → 슬롯 2개를
  프리웜 시 미리 만든다(드로우 경로 생성 금지). 슬롯 = `Sprite2D`(칼날) + `Sprite2D`(글로우) + `GPUParticles2D`(불티) +
  `GPUParticles2D`(반사 스파크). 호스트 공용 = `GPUParticles2D`(보스 파열 파편) + `Sprite2D`(파열 섬광).
- 칼날 텍스처 조각: 새 비트맵 생성 금지. 베이크로 만든다 — `ImpactFlareTextureCache` 류의 절차 베이크로
  **날 실루엣**(길이 148, 폭 64 의 초승달/낫 모양, 앞이 얇고 뒤가 둥근 채로 페더)을 부트 프리웜 시 1회 베이크해
  `ImageTexture` 로 캐시. 색은 `BLADE_TINT` 계열 강철 붉음(코어 `(1.0, 0.42, 0.34)`, 에지 `(0.62, 0.10, 0.10)`), 알파 최대 0.9.
- 셰이더 `shaders/viper_ricochet_blade.gdshader`(MIX): uniform `flow_time`(호스트 누적), `edge_shimmer`(0.03~0.06, 날끝
  결이 흐르는 얇은 하이라이트), `breath`(0.92~1.08 알파·밝기 숨쉬기, 주기 0.45초), `life_ratio`(수명 끝 0.2 구간에서
  페더 확장·알파 감쇠), `slip`(빗맞음 중 코어가 살짝 흔들림 0~2px). **발광은 별도 얇은 레이어**: 같은 실루엣의 소프트 글로우
  조각(반경 베이크 x0.55 규칙)을 ADD 로 알파 <= 0.28 만(GRT-065: 알파 채널만, rgb 프리멀티 금지). 은은함의 기준: 검기
  본체 픽셀 중 채널 최댓값 >= 0.85 인 픽셀이 본체 면적의 12% 이하.
- 잔광 리본: `draw_line` 제거. 궤적 `trail[<=10]` 을 따라 소프트 글로우 조각을 폭 22→6, 알파 0.30→0 으로 이어 붙인
  `draw_primitive` 스트립(캔버스 즉시 드로우, 호스트 아님; 렌더 스케일 무관)으로 대체. 반사 지점은 리본이 꺾인다.
- 트윈: 발사 순간 칼날 스케일 0.6→1.0(0.10초 ease-out)·회전 스냅, 이탈/해제 프레임 잔광 리본 알파 +0.15 펄스(0.12초),
  보스 적중 시 칼날 스케일 1.0→1.35 알파→0 (0.16초) 뒤 슬롯 회수. `Tween` 은 호스트가 소유, 슬롯당 1개, 재사용
  (`kill()` 후 재생성 금지 → 프리웜 시 만든 Tween 을 `stop()`/재바인딩으로).
- 반사 스파크: 기존 `draw_sparkle` 폴백을 `GPUParticles2D` one-shot(amount 10, lifetime 0.22, 반사 법선 반구 60도,
  속도 140~260px/s, 알파 0.7→0, 크기 3→1px, 색 코어 붉음→흰빛 끝)으로. `restart()` 는 반사 프레임 1회(시리얼 가드).

### C. 접촉 불티 (목표 1)

- 슬롯의 불티 `GPUParticles2D`: 접촉 중(`contact.active`) 매 프레임 `emitting = true`, 방출점을 `contact.point` 로, 방향은
  `-contact.normal` 기준 반구(공 반대편, 칼날 쪽으로 튐) +-50도. amount 14, lifetime 0.14~0.20, 속도 60~180px/s, 크기 1.5→0.5px,
  중력 0, 알파 0.9→0, 색 흰빛(`(1.0, 0.86, 0.72)`)→붉음. **미세하고 드문드문**: `amount_ratio` 를 `slip` 에 비례
  (정면 0.35, 빗맞음 클수록 1.0)해서 잘 물린 공은 조용하고 미끄러지는 공은 불티가 는다.
- `released_frame`(이탈·해제) 프레임: `restart()` 1회로 amount 20 one-shot(짧고 강한 튐), 시리얼 가드.
- 접촉이 끝나면 `emitting = false`(남은 입자는 수명대로 소멸). 검기 슬롯 회수·라운드/서브/리셋/취소에서 `emitting=false`
  + `restart()` 로 잔여 입자 제거(GRT-062).
- 파티클 머티리얼은 프리웜 시 1회 `ParticleProcessMaterial` 생성, 슬롯은 `duplicate()` 로 파라미터만 분리(원본 변이 금지).

### D. 보스 적중 파열 (목표 3)

- `ricochet_slash_boss_hit.serial` 이 바뀐 프레임에 1회(시리얼 가드): 공용 파편 `GPUParticles2D` `restart()` — amount 26,
  one-shot, lifetime 0.16~0.24, 방향 `dir`(검기 진행 방향) 기준 반구 120도 + 반대쪽 20% 산개, 속도 260~520px/s, 크기 4→1px,
  알파 1.0→0, 색 흰빛 코어→붉음→어두운 붉음(램프), 약한 감속(damping 8). 파편은 **짧고 빠르게** 퍼져 0.24초 안에 사라진다.
- 같은 프레임 섬광 `Sprite2D`(소프트 글로우 조각, 반경 베이크 x0.55 규칙): 스케일 0.5→1.6, 알파 0.85→0 을 0.14초 Tween.
  ADD 알파 채널만(GRT-065). 은은함 예외 구간이지만 0.2초 이후 잔여 픽셀 0.
- 기존 월담야습 주황 폴백(`_draw_blast_vfx_fallback`) 호출은 검기파 경로에서 제거한다(호스트가 대체). 히트스톱·셰이크는
  Codex 스파인 무변(`trigger_feedback` 그대로).

### E. 정리·경계·예산

- 호스트 표시 전환은 `viper_skill_ricochet_slash_runtime.draw_effects` 에서 `sync_state` 로만(드로어는 상태 시계 소비).
  검기 0 이고 잔여 입자 없으면 호스트 `visible=false`.
- 라운드/서브/리셋/취소: 런타임 `reset()`/`observe_wall_leap_ball_availability` 경로에서 이미 검기가 비워지므로 호스트는
  다음 `sync_state` 에서 전부 정지. 별도 진입점 만들지 마라(GRT-058/062).
- 프리웜: 셰이더 컴파일·베이크·파티클 첫 emit·Tween 생성을 `viper_skill_runtime.prewarm_assets_step` 5단계 옆 새 단계와
  `prewarm_runtime_nodes(owner)` 에서. 드로우 경로 `load`/`ShaderMaterial.new()`/`ImageTexture.create_from_image` 금지(GRT-003).
  프리웜 텍스처 계수를 세는 `loading_i_budget_tripwire_smoke`(357/225/61)와 부트 프리웜 씰이 흔들리면 실측치로 재정렬하고
  보고에 분리 기재.
- 프레임 비용: 검기 2발 + 접촉 불티 중 호스트 sync + 파티클 <= 0.20ms/frame 을 `battle_perf` 라벨로 실측(콜드 1프레임 제외).
- 물리 보간: 호스트·자식 `physics_interpolation_mode = OFF`(GRT-039).

## 3. 씰 (`tests/viper_ricochet_slash_fx_smoke.gd`)

값으로 관측한다.
1. 스키마: `get_actor_draw_context()` 검기 엔트리에 `contact{active,point,normal,slip}`·`released_frame` 이 있고, 정면 밀기
   픽스처에서 `contact.active == true`·`slip <= 0.02`, 접선 18px 빗맞음에서 `slip > 0.1` 뒤 이탈 프레임에 `released_frame == true`
   (이후 프레임 false). 보스 적중 프레임에 `ricochet_slash_boss_hit.serial` +1·`active true`, 다음 프레임 `active false`.
   게임플레이 값(공 위치·속도·기력)은 RS-5 씰과 동일(845 checks GREEN 유지).
2. 불티: 접촉 프레임 `sync_state` 뒤 슬롯 불티 `emitting == true`, `amount_ratio` 가 정면 0.35(+-0.02)·빗맞음 > 0.5,
   이탈 프레임 restart 카운트 1(시리얼 가드: 같은 프레임 2회 sync 해도 1), 이탈 다음 프레임 `emitting == false`.
3. 파열: 보스 적중 프레임 파편 restart 1·섬광 Tween 시작, 같은 serial 로 2회 sync 해도 1, 0.30초 뒤 파편 `emitting false`·
   섬광 알파 0.
4. 칼날 셰이더/텍스처/파티클/Tween 이 프리웜 뒤 존재하고, 이후 `sync_state` 200프레임 동안 `ShaderMaterial`·
   `ParticleProcessMaterial`·`ImageTexture`·`Tween` 신규 생성 0(인스턴스 id 고정).
5. 슬롯 회수: 보스 적중 → 0.16초 트윈 뒤 슬롯 `visible == false`, 검기 0 + 입자 0 → 호스트 `visible == false`.
   `reset()` → 즉시 호스트 정지(emitting 전부 false).
6. 은은함: 실창 캡처(760x750, content scale DISABLED)에서 칼날 본체 bbox 안 픽셀 중 채널 최댓값 >= 0.85 비율 <= 12%,
   본체 픽셀(알파 > 0.2) 수는 임시 표현 대비 >= 1.0배(작아지지 않음). 파열 캡처는 적중 +3프레임에 밝은 픽셀(>= 0.85)이
   본체 캡처의 4배 이상, +15프레임에 0. OFF 대비 델타 인용(GRT-047 강한 임계).
7. 플레이필드 클립: 검기를 우측 벽 x=752 에 두고 렌더 스케일 1.25 로 캡처 → 플레이필드 밖 픽셀 0(GRT-045/046).
8. RNG 차분 시드: 발사·밀기·이탈·적중 200프레임 동안 전역/게임플레이 RNG 상태 불변(파티클 랜덤은 엔진 내부).
9. 잔광 `draw_line` 호출 0(드로우 경로 grep + 캡처의 선 픽셀 부재), `_draw_blast_vfx_fallback` 호출 0.

반증(각각 RED 로그 인용): 이탈 restart 시리얼 가드 제거 → 레그 2 RED / 파열 시리얼 가드 제거 → 레그 3 RED /
`sync_state` 에서 머티리얼 매번 생성 → 레그 4 RED / 글로우 ADD 를 rgb 프리멀티로 → 레그 6 발광 픽셀 델타 RED /
`_playfield_clip` 제거 → 레그 7 RED.

실창 캡처 6장(`ricochet_slash_windowed_qa.gd` 에 `--fx1` 레그): 발사 직후 칼날 / 정면 밀기 중 불티 / 빗맞음 이탈 프레임 /
벽 반사 스파크 / 보스 적중 +3프레임 파열 / 적중 +15프레임(잔여 없음).

## 4. 게이트·보고

`viper_ricochet_slash_fx_smoke`(신규, CI/pre-push 락스텝), `viper_ricochet_slash_smoke`(845 그대로), `wall_leap_blast_vfx_smoke`,
`vfx_forge_v2_smoke`, 부트/PSO 프리웜 씰 중 호스트·텍스처를 계수하는 것(`battle_boot_resource_prewarm_smoke`·
`loading_i_budget_tripwire_smoke`, 기준선 RED 면 분리 보고), 접촉 파일 warning scan, headless load, `git diff --cached --check`.
셰이더 컴파일 경고 0. 보고: 기준 HEAD·브랜치·SHA·파일별 요약·반증 RED 5건·캡처 6장·프레임 비용·착지 보류 항목.

---

# RS-FX-1 rev1 — 후보 `0fd80ff03` 검수 회신 (2026-09-14): RS-6 캡슐 판정 위로 재기준

후보 `0fd80ff03` 은 `73f54a156` 기준이고, 그 뒤 본 트리에 **RS-6 캡슐 판정이 착지했다(`95e5c1c0b`)**. 관제탑이 두
레인을 3-way 로 합쳐 프로브 커밋 **`e21c12ea6`**(부모 `95e5c1c0b`, 브랜치 미갱신)을 만들었다. 런타임 충돌 1건은
`EXIT_BALL_HIT_COOLDOWN(4)` 유지 + 표시 전용 `released_frame/release_serial` 블록으로, 표시 접촉점은
`contact_pos + normal × PROJECTILE_RADIUS` → **`closest + normal × PROJECTILE_RADIUS`**(캡슐 축 최근접점, 반지름 22)로
옮겼다. QA 도구 8건·ps1 2건은 `--rs6`/`--fx1` 양쪽 레그 합집합. CI/pre-push 락스텝 0 차이, diff --check OK.

프로브 결과: `viper_ricochet_slash_smoke` 938 GREEN(게임플레이 무변 확인), chaos/감사/릴리스 파서 GREEN, **`viper_ricochet_slash_fx_smoke`
78 checks / 9 failures** — 전부 픽스처가 RS-5 원 판정(반경 14·중심 기준) 기하를 전제한 탓이다.

```
leg1 contact point on the same-time blade radius actual=48.0000 expected=22.0000   # 접촉점이 캡슐 앞끝(축 +26)+22 위에 있음
leg1 glancing contact begins / exit frame released_frame true                     # push_scene(…, 18.0) 이 캡슐 옆면에 놓여 capture 규칙이 달라짐
leg2 glancing … (amount_ratio·release restart·ribbon pulse·no second restart)     # 위 픽스처 종속
```

## 해야 할 일

1. **기준 이동**: 격리 트리를 프로브 `e21c12ea6` 로 옮겨(`read-tree -m -u` + `symbolic-ref`/`update-ref`, 체크아웃 금지) 거기서
   이어서 작업하고 `claude/viper-ricochet-slash-fx-20260914` 에 새 SHA 를 커밋하라. 프로브의 런타임 병합은 관제탑 판단이니
   문제가 보이면 고치고 보고서에 적어라(특히 접촉점 정의).
2. **씰 재기준(캡슐 기하)** — `tests/viper_ricochet_slash_fx_smoke.gd`:
   - 레그 1 접촉점: `contact.point` 가 **캡슐 축 최근접점**에서 정확히 22 떨어져 있고(`(point − closest).length() == 22`), 정면 픽스처
     에서는 최근접점이 앞끝(`pos − vel + dir×26`, 같은 시점)이라 `point == front + dir×22`.
   - `push_scene` 의 정면/빗맞음 배치를 캡슐 기준으로: 정면 = 앞끝에서 `dir × (22 + r)`; 빗맞음 = 앞끝 중심 기준 접선 오프셋
     18px(반경 합 36.3 원 위, `along = sqrt(36.3² − 18²)`)로 두면 법선이 앞끝 반구 위에서 기울어 RS-5 와 같은 "빗맞음 → 이탈"
     경로를 탄다. 옆면(축 옆) 배치는 같은 프레임 이탈(RS-6 착지 보고의 알려진 한계)이라 빗맞음 픽스처로 쓰지 마라.
   - 나머지 레그(파열·프리웜 고정·회수·은은함·클립·RNG·grep)는 값 그대로 다시 GREEN 이어야 한다. 78 checks 유지.
3. **불티 위치 노브**: 접촉점이 캡슐 앞끝 기준으로 옮겨져 "칼날 아트 앞 1/3 위에서 튐" 문제는 자연히 완화된다. 캡처로
   확인하고 여전히 앞으로 치우치면 `+normal 오프셋` 이 아니라 `closest` 기준을 그대로 두고 아트 앞끝 오프셋(26)만 맞춰라.
4. 게이트: `viper_ricochet_slash_fx_smoke`·`viper_ricochet_slash_smoke`(938)·`chaos_spear_hit_release_smoke`·`perk_fusion_character_skill_edge_smoke`,
   접촉 파일 warning scan, `git diff --cached --check`, 캡처 6장 재촬영(`--fx1` 레그, 캡슐 기하), 은은함/파열/클립 픽셀 수치 재인용,
   프레임 비용 재측정. 헤드리스 로드·부트 프리웜 씰은 관제탑이 본 트리에서 착지 뒤 실행(sparse 트리 환경 RED 재보고 불필요).

`vfx_forge_v2_smoke` 부재·파편 크기 해석·이탈 emitter 분리는 통과. 보고: 새 SHA·9건이 GREEN 으로 바뀐 로그·캡처 경로·수치.

---

# RS-FX-2 — 칼날 그림 롤백 (사용자 실플레이 4차, 2026-09-14, 착지 `42897f441` 뒤)

기준선: 본 트리 `6e0e9be34` 이후 최신 HEAD 재스냅샷. 브랜치 `claude/viper-ricochet-slash-fx2-20260914`. 격리 트리
`E:/claude_tmp/bosspong_sound_gate_db055c3e1`(671b7eee4 → 기준 HEAD 로 이동) 재사용. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.
RS-7(Codex, 게이트·capture 블록)과 병행 — **`draw_effects`/`sync_fx_host`/호스트/텍스처 캐시/셰이더/FX 씰만 접촉**.

## 사용자 결정

RS-FX-1 의 **칼날 본체 디자인(베이크 초승달 조각 + `viper_ricochet_blade.gdshader` + ADD 헤일로)이 오히려 별로다 → 셰이딩
이전으로 롤백.** 즉 칼날 그림은 RS-2/RS-3 의 **월담야습 트레일 비트맵 붉은 틴트 쿼드**(along -122/+26, across +-32,
`BLADE_TINT`, `draw_primitive`)로 되돌린다. **접촉 불티·이탈 one-shot·반사 스파크·보스 적중 파열·글로우 리본 잔광은 유지**
(사용자가 요청한 것들이고 불만은 칼날 본체뿐).

## 계약

- 호스트 슬롯의 칼날 `Sprite2D`(셰이더) + 글로우 `Sprite2D` 는 **비활성**(`visible=false`, 드로우 비용 0).
  칼날 본체는 런타임 `draw_effects` 의 즉시 드로우 쿼드로 복원(RS-3 착지 `1101d6764` 의 `draw_effects` 쿼드 블록 그대로:
  `_presentation._blade_trail_texture`, `WallLeap.BLADE_TRAIL_SOURCE_RECT`, `BLADE_TINT`). 발사 버스트도 RS-3 방식
  (`_presentation` 버스트 텍스처, `lerpf(0.9, 1.4)`) 유지.
- 셰이더·베이크 조각(`viper_ricochet_blade.gdshader`, `blade`/`blade_glow` 조각)은 남기면 PSO 커버리지 씰이 "모든 gdshader 는
  소유자 선언"을 요구하므로 등재도 남겨야 한다. 권장 = 셰이더와 blade/blade_glow 베이크·슬롯 칼날/글로우 스프라이트를
  **제거**(파일 삭제 + PSO step 25 등재 삭제 + 텍스처 캐시 5조각 → ribbon/ember/shard 3조각), loading budget 재실측.
  사용자가 다시 원하면 `42897f441` 에서 복구 가능.
- 트윈: 발사 스케일/보스 적중 스케일-페이드는 칼날 스프라이트가 없어지므로 제거. 이탈 리본 펄스·파열 섬광 Tween 은 유지.
- 씰 `viper_ricochet_slash_fx_smoke`: 칼날 슬롯 관련 레그(셰이더 존재·은은함 12%·본체 픽셀 >= 레거시)를 롤백에 맞춰 교체 —
  "칼날 쿼드가 즉시 드로우로 그려진다"(캡처 bbox 안 붉은 픽셀 >= RS-3 캡처 수치)·"슬롯 칼날 스프라이트 없음/비활성"·불티/파열/
  클립/프리웜 고정/RNG 레그는 그대로. `draw_line` 0 유지(리본은 글로우 스트립).
- 캡처 3장: 발사 직후(롤백 칼날) / 정면 밀기 불티 / 보스 파열. 프레임 비용 재측정(<= 0.20ms).

## 게이트·보고

`viper_ricochet_slash_fx_smoke`·`viper_ricochet_slash_smoke`(938 무변)·`battle_shader_pso_coverage_seal_smoke`(셰이더를 지우면 기준선
RED 집합이 `main_menu_title_reveal` 1건으로 돌아가야 함, 그 1건은 분리)·`loading_i_budget_tripwire_smoke`, 접촉 파일 warning scan,
`git diff --cached --check`, 캡처 3장, 새 SHA.
