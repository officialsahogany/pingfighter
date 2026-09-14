# NR-FX-2 — 근두운비행 도약 연출 + 발밑 구름 절차 표현 (Claude FX 지시문, 2026-09-14)

기준선: 본 트리 `434fc85f3`(NR-1 `b6932fc87` → NR-2 `4dff48f48` → NR-FX-1 `434fc85f3`) 이후 최신 HEAD
재스냅샷. 브랜치 `claude/smasher-nimbus-launch-fx-20260914`. 격리 워크트리·격리 브랜치에서 작업하고
커밋해 SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑. 새 완전시딩
트리 금지(잠기지 않고 `status --porcelain` 0 인 기존 게이트 트리 재사용; `mi_e_bf763d0_20260910` 은
detached `434fc85f3` 로 캐시 시딩 완료).

절차 FX(승인 텍스처 조각 + `.gdshader` + `GPUParticles2D` + `Tween`) = Claude 레인. 게임플레이 상태·
판정·기력·입력(`smasher_nimbus_ride_state.gd`)은 **무변**. 보이는 것만 바꾼다.

## 0. 목표 (사용자 실플레이 후 후속, 2026-09-14)

1. **도움닫기 0.8초 도약 연출**: 지금은 패들이 ease-out 으로 160px 떠오를 뿐이다. 발밑에 구름이 확
   뭉쳤다가(0~0.25초) 터지듯 밀어 올리며(0.25~0.5초) 흩어진 구름 조각이 아래로 처지고(0.5~0.8초)
   그 사이 캐릭터는 이미 떠 있는 "구름을 딛고 도약" 감각. 컷인 없음(NR-1 결정).
2. **발밑 구름 절차 표현**: 지금은 `smasher_nimbus_cloud_host.gd` 의 Sprite2D 3장 + sin 부유(임시).
   풍운천선무 구름의 질감을 잇되 "타고 있는 구름" = 납작하고 넓은 뭉게구름 덩이. 가장자리가 천천히
   끓듯 일렁이고(셰이더 UV 왜곡), 좌우 이동 방향 반대쪽이 살짝 늘어지며, 위아래 이동 시 눌리고
   펴진다(스쿼시). 밑면에서 옅은 구름 알갱이가 조금씩 떨어진다(GPUParticles2D, 낮은 예산).

## 1. ★현행 구조 (관제탑 실측 — 재조사 금지)

- 상태 컨텍스트 `smasher_nimbus_ride_state.get_actor_draw_context()`(`:227`):
  `state`(IDLE 0/LAUNCH 1/FLY 2/LAND 3), `offset_y`, `launch_t`(0→1, LAUNCH 동안 `fps_scale/(60*0.8)` 씩),
  `cloud_host`, `trail_samples`, `smoke_puffs`, `cloud_anchor`(패들 **하단 중앙**, 게임 좌표),
  `paddle_size`, `airborne`. LAUNCH 의 offset 곡선은 `160 * (1 - (1-t)^3)`(`:147`).
- 발밑 구름 host `characters/smasher_nimbus_cloud_host.gd`: `Control(clip_contents)` 760x750, 렌더러가
  매 프레임 `sync_state(canvas, context, view_context, shake)` 로 위치·가시성을 밀어 넣는다
  (`stage1_player_actor_renderer.gd:640-643`). 호스트는 상태가 `prewarm_assets()` 에서 만들고
  `_notification(PREDELETE)` 로 부모 없으면 free. `force_land()` 가 `clear()`(visible=false).
  `canvas.add_child.call_deferred(self)` 로 캔버스 자식이 된다 = **플레이필드 캔버스 안**.
- 구름 텍스처: `smasher_wheel_vfx/pungun_cloud_puff.png`(`smasher_wheel_cloud_fx_host._get_cloud_texture()`,
  부트 프리웜). 풍운천선무 host 가 `_build_swirl_particle_material` / `_build_burst_particle_material`
  (`smasher_wheel_cloud_fx_host.gd:244,271`) 로 `ParticleProcessMaterial` 을 프리웜한다 — **재사용 우선**.
- 오디오: 도약 큐는 `game_audio.play_nimbus_launch()` = 기존 대시 원샷 재사용. 이번 배치 무변.
- 궤적(NR-FX-1)·소비 연기는 렌더러 `_draw_afterimage_trail_layers` 즉시 드로우. 무변.
- 셰이더 전례: `scripts/effects/*.gdshader` 와 `effects/writhe_ember_material.gd`(끓는 UV 왜곡 계열).
  ADD 는 프리멀티플라이 금지(GRT-065), 밝은 텍스처에 ADD 면 하얗게 날아감(GRT-047) → 구름 본체는 MIX,
  발광은 별도 얇은 레이어로.

## 2. 구현 계약

### A. 발밑 구름을 셰이더 스프라이트로 (`smasher_nimbus_cloud_host.gd` 개작)

- Sprite2D 3장 → **`Sprite2D` 1장 + `ShaderMaterial`(`effects/nimbus_ride_cloud.gdshader`)** 로. 텍스처는
  같은 승인 퍼프. 셰이더 uniform: `boil_time`(호스트가 sync 때 누적), `boil_amp`(0.012~0.02 UV),
  `stretch_dir`(-1..1, 이동 반대쪽 늘림), `squash`(-1..1, 상승 시 눌림/하강 시 펴짐),
  `edge_soft`(가장자리 알파 페더), `tint`. 본체 MIX. 밑면에 얇은 하늘빛 언더글로우 1장(별도 Sprite2D,
  `SoftGlowTexture` 조각, alpha ≤ 0.35, ADD 는 GRT-065 대로 alpha 채널만).
- 입력값은 상태 컨텍스트에서만: `stretch_dir` = 이전 프레임 `cloud_anchor.x` 와의 차분 부호×클램프
  (호스트 내부 1프레임 기억, 게임플레이 영향 없음), `squash` = `offset_y` 차분. **`player_speed` 등
  물리값을 새로 컨텍스트에 실지 마라**(스키마 확장 금지, GRT-017).
- 밑면 알갱이: `GPUParticles2D` 1개, amount ≤ 12, lifetime 0.6, 아래로 12~24px/s, 알파 0.35→0,
  풍운천선무 swirl 머티리얼을 `duplicate()` 해 파라미터만 바꾼다(캐시된 머티리얼 원본 변이 금지).
  `emitting` 은 FLY/LAND 에서만.
- 물리 보간: 호스트와 자식 노드는 생성 시 `physics_interpolation_mode = OFF`(GRT-039).
- 프리웜: 셰이더 컴파일·머티리얼·파티클 첫 프레임 스톨을 부트 `prewarm_assets()` 에서 흡수
  (`GPUParticles2D` 는 프리웜 시 1프레임 emit 후 정지, PSO 프리웜 패턴은 `battle_pso_prewarmer` 참조).
  드로우 경로에서 `load`/`ShaderMaterial.new()` 금지(GRT-003).

### B. 도약 연출 (LAUNCH 0.8초)

`launch_t` 로 구동하는 3막. 시계는 상태의 `launch_t` 하나(GRT-007: 별도 타이머 금지).

| 구간 | 발밑 구름(A 스프라이트) | 파티클 | 캐릭터 |
| --- | --- | --- | --- |
| 0.00~0.25 | 폭 0.7→1.25 배, 높이 0.6 배로 납작하게 뭉침, `boil_amp` 2배, 밝기 +15% | 없음 | 상태가 올린 y 그대로(무변) |
| 0.25~0.50 | 폭 1.25→0.95, 높이 0.6→1.0 (펑) | **버스트 1회**: 풍운천선무 `_build_burst_particle_material` 재사용, amount 28, 반구 아래쪽 45°, 속도 90~160px/s, lifetime 0.45, 조각은 퍼프 텍스처 | 무변 |
| 0.50~0.80 | 정상 크기로 정착, 언더글로우 0.5→0.35 | 버스트 잔여 낙하 | 무변 |

- 버스트는 `launch_t` 가 0.25 를 **처음** 넘는 프레임에 `restart()` 1회(시리얼 가드, 풍운천선무
  `_sync_hit_burst` 의 `_last_burst_serial` 패턴). 같은 LAUNCH 에서 두 번 터지지 않는다.
- 바닥 도약 순간(0~0.25) 구름 위치는 **바닥 y 기준**(`cloud_anchor` 는 이미 상태가 올린 y 를 따라가므로
  이 구간만 `cloud_anchor.y + offset_y` 로 바닥에 되돌려 "구름이 아래서 밀어 올린다"로 보이게), 0.25
  이후 `lerp` 로 패들 밑으로 따라붙는다(0.5 에서 합류). 판정은 상태 소유라 무관(표시 전용 레이어).
- 셰이크·카메라·히트스톱 없음(Codex 스파인 무변). 오디오 무변.

### C. 정리·경계

- `force_land()`/`clear()` 시 파티클 `emitting=false`, 버스트 시리얼 리셋, 셰이더 `boil_time` 유지.
  라운드/서브/리셋/취소 경계에서 호스트가 보이지 않아야 한다(GRT-062: 기존 `clear()` 경로가
  전부이므로 새 진입점을 만들지 말고 그 안에서 처리).
- 호스트는 계속 캔버스 자식(`clip_contents`) — 플레이필드 밖 누출 금지(GRT-045). 버스트 조각이
  바닥선(750) 아래로 그려지지 않게 파티클 `visibility_rect` 를 클립 안으로.

## 3. 씰 (`tests/smasher_nimbus_launch_fx_smoke.gd`)

값으로 관측한다.
1. LAUNCH `launch_t` 0.10 / 0.40 / 0.70 에서 구름 스프라이트 `scale.x` 비율이 1.25 근처 → 0.95 근처 →
   1.0, `scale.y` 0.6 → 1.0 (단조 구간별). 0.10 에서 구름 y 가 바닥(패들 하단 y+offset) 기준, 0.70 에서
   패들 밑.
2. 버스트: `launch_t` 0.24→0.26 전이에서 `GPUParticles2D.emitting` true 로 1회, 같은 LAUNCH 에서
   0.26→0.6 재호출해도 restart 카운트 1(시리얼 가드).
3. FLY 에서 좌우 `cloud_anchor.x` +12px 변화 → `stretch_dir` 음수(반대쪽), 정지 2프레임 → 0 으로 감쇠.
   `offset_y` +4 → `squash` 부호, -4 → 반대 부호.
4. 셰이더/머티리얼/파티클이 `prewarm_assets()` 뒤 존재하고, 이후 `sync_state` 100프레임 동안
   `ShaderMaterial`/`ParticleProcessMaterial` 신규 생성 0(인스턴스 id 고정).
5. `force_land()` 뒤 `visible == false`, 파티클 `emitting == false`, 버스트 시리얼 리셋 → 다음 LAUNCH
   에서 다시 1회 터진다.
6. 컨텍스트 스키마 불변: `get_actor_draw_context()` 키 집합이 현행 8키와 같다(새 키 금지).
7. RNG 차분 시드: 도약·비행 100프레임 동안 전역/게임플레이 RNG 상태 불변(파티클 랜덤은 엔진 내부).

반증(각각 RED 로그 인용): 버스트 시리얼 가드 제거 → 레그 2 RED / 0~0.25 바닥 기준 되돌림 제거 →
레그 1 RED / `sync_state` 에서 머티리얼을 매번 새로 만들면 → 레그 4 RED / `force_land` 의 emitting
정지 제거 → 레그 5 RED.

실창 캡처 4장(760x750, `content_scale_mode` DISABLED, `smasher_nimbus_ride_windowed_qa.gd` 에
`--nimbus-fx2` 레그): 도약 0.15초(뭉침) / 0.35초(버스트) / FLY 횡이동(늘어짐+알갱이) / 하강 중(펴짐).
GRT-047 대로 **강한 임계** 픽셀 카운트로 발광·구름 픽셀을 단언하고 OFF 대비 델타를 남겨라.

## 4. 게이트·보고

`smasher_nimbus_launch_fx_smoke`(신규, CI/pre-push 락스텝), `smasher_nimbus_ride_smoke`,
`smasher_nimbus_cloud_trail_render_smoke`, `smasher_wheel_cloud_fx_smoke`, 부트/PSO 프리웜 씰 중 호스트를
계수하는 것(`battle_boot_resource_prewarm_smoke` 등, 기준선 RED 면 분리 보고), 접촉 파일 warning scan,
headless load, `git diff --cached --check`. 셰이더는 `.gdshader` 컴파일 경고 0. 프레임 비용: FLY 정상
상태에서 호스트 sync + 파티클 ≤ 0.15ms/frame 을 `battle_perf` 라벨로 실측해 보고(콜드 1프레임 제외).
보고: 기준 HEAD·브랜치·SHA·파일별 요약·반증 RED 4건·캡처 4장·프레임 비용·착지 보류 항목.
