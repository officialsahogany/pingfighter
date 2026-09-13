# 근두운비행 실플레이 1차 피드백 지시문 2건 (2026-09-14)

착지 기준: 본 트리 `b9956fa8d`(NR-1 본체 `b6932fc87` + 예산 `b9956fa8d`). 두 지시문은 서로 다른 파일을
만지므로 병렬 진행. 각각 격리 워크트리·격리 브랜치에서 작업하고 커밋해 SHA 를 보고하라.
본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.

사용자 실플레이 결정 (2026-09-14):
1. 비행 중 이동속도 **+10% → +80%**.
2. 잔상은 "캐릭터+구름의 환영 분신"이 아니라 **이동 궤적 뒤에 뭉게구름 궤적이 짧게 남았다 사라지는**
   느낌이어야 한다. 판정(공 반사)은 그대로, **보이는 것만** 바뀐다.

---

## NR-2 (Codex 레인) — 비행 이동속도 +80%

브랜치 `codex/smasher-nimbus-speed-20260914`. 게이트 트리 `C:/codex_gate_trees/mi_e_bf763d0_20260910`
(현재 detached `b9956fa8d`, 캐시 시딩 완료) 재사용. 새 완전시딩 트리 금지.

| 파일 | 할 일 |
| --- | --- |
| `characters/smasher_nimbus_ride_state.gd:196` | `* 1.10` → `* 1.80`. 상수로 빼라: `FLY_SPEED_MULT := 1.80`. 역방향 0.77(1/1.3)은 그대로 |
| `characters/smasher_skill_config.gd:63,387` | 설명 "이동속도 +10%" → "+80%", EN "+10%" → "+80%" |
| `core/language_settings_data.gd:2678,2715,2752,2789,2826` | ZH/JA/ES/PT/RU 설명의 10% → 80% |
| `hud/smasher_skill_orb_tooltip_renderer.gd` 근두운 컨트롤 행 | 속도 표기가 있으면 갱신(없으면 무변) |
| `tests/smasher_nimbus_ride_smoke.gd:141` | NR-06 기대값 1.1 → 1.8. 7 로케일 설명에 "80%" 포함·"10%" 미포함 레그 추가 |
| `docs/smasher_nimbus_ride_skill_codex_directive_2026_09_14.md` §0 표 | 이동 +10% → +80% 한 줄 (문서 동기) |

- 기본 `paddle_max_speed` 6.0 × 1.8 = 10.8px/frame. `player_movement_state.update_horizontal` 의 클램프
  `clamp(player_pos.x, play_left, play_right - paddle_width)` 가 벽 관통을 막는지 확인하고, 한 프레임
  10.8px 이동에서 잔상 샘플 간격(`MIN_SAMPLE_DISTANCE 5`, `sample_interval 120ms`)이 여전히 4샘플을
  만드는지 NR-10 수치를 다시 인용하라.
- 반증: 1.8 을 1.1 로 되돌리면 NR-06 RED, 설명 레그 RED.
- 게이트: `smasher_nimbus_ride_smoke`, `smasher_wheel_port_smoke`, 접촉 파일 warning scan, headless load,
  `git diff --cached --check`. 실창 캡처 1장(FLY 횡이동 중, 잔상 4샘플 보이게).

---

## NR-FX-1 (Claude FX 레인) — 잔상을 캐릭터 분신이 아니라 뭉게구름 궤적으로

브랜치 `claude/smasher-nimbus-cloud-trail-20260914`. 절차 드로잉(승인 텍스처 조각 + 런타임 blit)이라
Claude 레인. 판정·샘플링·소비·기력은 **손대지 않는다**(`smasher_warp_gate_afterimage_state.gd`,
`smasher_nimbus_ride_state.gd` 무변).

### 현행 (관제탑 실측)

- `stages/stage1/stage1_player_actor_renderer.gd:606-612`: 근두운 컨텍스트로 발밑 구름 host 동기화 →
  소비 연기 `_draw_afterimage_smoke` → `_draw_warp_gate_afterimages(...)`.
- `:1357 _draw_warp_gate_afterimages` 가 `sprite_context.warp_gate_afterimage_samples` 를 돌며 **현재
  캐릭터 스프라이트 region 을 샘플 위치에 blit** 한다. 근두운 샘플은 `:1401` profile_scale(0.6×0.5)과
  `:1407` 흰 tint 만 다르다 → 사용자가 본 "캐릭터 환영 분신"이 이것이다.
- 샘플 dict: `player_pos`(패들 좌상단), `paddle_size`, `alpha`(0.56→0, pow 1.35 감쇠), `scale`(1.0→0.88),
  `spawn_msec`, `id`, `source`, `width_scale`, `height_scale`. 근두운 프로파일 600ms·4샘플·120ms 간격.
  `battle_draw_actor_context.gd` 가 근두운 비행 중 `warp_gate_afterimage_samples` 를 근두운 샘플로 덮는다.
- 승인 구름 텍스처: `res://assets/sprites/skills/smasher_wheel_vfx/pungun_cloud_puff.png`
  (`smasher_wheel_cloud_fx_host._get_cloud_texture()`, 부트 프리웜 완료). 근두운 발밑 구름 host 도 이걸 쓴다.
- 소비 연기 `smasher_warp_gate_presentation._draw_afterimage_smoke`(`:359`)는 이미 흰 puff 를 그리므로
  "반사되면 흩어지는" 순간은 그대로 둔다.

### 목표 비주얼

- 캐릭터·발밑 구름의 분신은 **0장**. 대신 궤적 샘플마다 뭉게구름 조각이 남았다가 0.6초 안에 옅어지며
  살짝 작아지고 위로 4~8px 떠오른다. 이동 방향 반대쪽으로 꼬리가 길어 보이게 샘플당 puff 2~3장을
  겹친다(중앙 1장 크게, 좌우 ±paddle_w×0.18 에 작게).
- 크기: 중앙 puff 폭 = 샘플 rect 폭(`paddle_size.x × width_scale` ≈ 93px)의 0.75, 높이 비율은 텍스처
  종횡비 유지. 알파 = `sample.alpha × 1.3` 을 0.75 로 클램프(현재 캐릭터 blit 0.78 과 같은 급).
- 색: 흰 구름 그대로에 아주 옅은 하늘빛 tint `Color(0.90, 0.96, 1.0)`. MIX 블렌드(ADD 금지, GRT-047/065:
  텍스처가 밝아 ADD 면 하얗게 날아간다). 실루엣 선 그리기 금지(feedback: 선 금지·빛으로).
- 지터: 샘플 `id` 로 시드한 결정적 오프셋(±3px, 회전 ±8°). 게임플레이 RNG 전진 금지.
- 건곤환문 환문잔영(source == "warp_gate")은 **현행 캐릭터 blit 그대로**.

### 구현 지시

1. `_draw_warp_gate_afterimages` 루프 첫머리에서 `source == "nimbus_ride"` 샘플은 `continue`. 근두운
   전용 `_draw_nimbus_cloud_trail(canvas, samples, paddle_size, shake_offset, visual_msec)` 를 `:612` 앞
   (소비 연기 뒤)에 호출. 퍼프는 `canvas.draw_texture_rect` / 회전이 필요하면 `draw_set_transform` 대신
   미리 회전한 4점 `draw_primitive`(GRT-061/066). 샘플 4 × puff 3 = 최대 12 blit.
2. 텍스처는 `SmasherWheelCloudFxHost._get_cloud_texture()` 를 통해 얻고 렌더러 `_static_init`/부트
   프리웜에서 한 번 캐시. `_draw` 에서 load 금지(GRT-003/004).
3. 근두운 발밑 구름 host 는 무변. 소비 연기(`_draw_afterimage_smoke`)도 무변.
4. `player_sprite_modulate`(피격 플래시 등)는 구름에 적용하지 않는다.

### 씰 (`tests/smasher_nimbus_cloud_trail_render_smoke.gd`)

값으로 관측: 기록형 fake CanvasItem(기존 렌더러 스모크의 fake canvas 패턴)으로
1. 근두운 샘플 4개 컨텍스트 → 구름 텍스처 blit 수 = 샘플 수 × 퍼프 수, **캐릭터 텍스처 region blit 0**.
2. 같은 샘플을 `source = "warp_gate"` 로 바꾸면 캐릭터 region blit = 4, 구름 blit 0 (건곤환문 무변).
3. `alpha 0.56` 샘플과 `alpha 0.10` 샘플의 퍼프 크기·알파가 단조 감소, 알파 상한 0.75.
4. 같은 id 두 번 그리면 오프셋·회전 동일(결정적), 전역 RNG 상태 불변(차분 시드).
5. 프레임당 텍스처 load 호출 0(`ResourceLoader` 스파이 또는 `_get_cloud_texture` 캐시 정적 플래그).
반증: (a) `continue` 를 지우면 레그 1 RED(캐릭터 blit 4) (b) 시드를 `randf` 로 바꾸면 레그 4 RED.
실창 캡처 2장(760x750, content_scale DISABLED): FLY 횡이동 중 궤적 / 반사 직후 연기. 캐릭터 실루엣이
궤적에 남지 않는지 눈으로 확인하고 보고서에 첨부. 기존 `smasher_nimbus_ride_windowed_qa.gd` 에
`--nimbus-fx1` 레그 추가.

### 게이트

`smasher_nimbus_cloud_trail_render_smoke`(신규, CI/pre-push 락스텝 등재), `smasher_nimbus_ride_smoke`,
`warp_gate_afterimage_smoke`, `warp_gate_afterimage_visual_qa`(있으면), 접촉 파일 warning scan,
headless load, `git diff --cached --check`.
