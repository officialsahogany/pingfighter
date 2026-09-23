# 연출 보완 여지 조사 보고서 (2026-09-23)

사용자 요청: "연출이 좀 부족하거나 보완해야 할 부분들 조사해줘".

2026-09-08 `vfx_shader_audit_20260908_report.md`의 후속 조사입니다. 그때의
V0~V5는 대부분 닫혔고(§5), 이 문서는 **그 이후 남은 것 + 그때 보지 않았던
영역**(수호령, 광장, 득점 순간, 탑 전환, 음성)을 새로 훑은 결과입니다.

## §0 조사 방법과 범위

- `godot/shaders` 40개와 스테이지·수호령·아이템·캐릭터 렌더러의 **실제 드로우
  프리미티브를 계수**해서 "선/원으로만 그리는 곳"을 기계적으로 뽑았습니다.
- 스테이지별 `fx_host` / `gdshader` / `GPUParticles2D` 참조 수를 교차 대조.
- 게임플레이 이벤트(득점·서브·피격·전환·엔딩)마다 시각·청각·카메라 피드백이
  실제로 붙어 있는지 생산 호출 경로로 추적.
- 아트 에셋은 디스크 실존을 확인(`res://` 경로 대조). 실행 검증은 하지
  않았습니다. 아래 판정은 전부 **정적 소스 + 에셋 실존 근거**입니다.

## §1 한눈에 보는 분포

| 층 | 보스 슬롯 | 전용 셰이더 참조 | GPUParticles2D | fx_host | 진입 인트로 배경 |
| --- | --- | --- | --- | --- | --- |
| 1층 홍진 어귀 | 3/3 | 1 (플레이어 HUD 전용) | 1 (플레이어 화기) | 1 (플레이어 화기) | 회화 O |
| 2층 봉인된 용소 | 3/3 | **0** | **0** | 1 (거미줄) | 회화 O |
| 3층 환몽인형각 | 3/3 | 2 | 3 | 2 | 회화 O |
| 4층 소림사 | 3/3 | 1 | 3 | 7 | 회화 O |
| 5층 홍련각 | 3/3 | 1 | 4 | 5 | **없음 → SF 별밭** |
| 6층 만상기관 | **1/3** | 2 | 2 | 2 | **없음 → SF 별밭** |
| 7층 명부 그늘길 | **1/3** | 3 | 1 | 2 | **없음 → SF 별밭** |
| 8층 흑뢰 미궁 | **1/3** | **0** | **0** | **0** | **없음 → SF 별밭** |

분포가 **아령 모양**입니다. 가운데(3·4·5층)는 두껍고, **가장 많이 보는 앞쪽
(1·2층)이 절차 드로우 전량**, **끝(6·7·8층)은 미완**입니다.

## §2 확정 발견 — 우선순위 순

### P1. 득점 순간의 연출이 화면 맨 위 띠 안에만 갇혀 있다 (눈이 없는 곳)

`scripts/ball/ball_motion_event_processor.gd:119-127`

```gdscript
elif event == "player_scored":
	_close_perk_fusion_overload_cap(scene)
	...
	outcome = "player"
elif event == "boss_scored":
	_close_perk_fusion_overload_cap(scene)
	outcome = "boss"
```

공이 골라인을 넘는 **그 프레임**에 득점 경로가 하는 일은 퍽 캡을 닫고 `outcome` 을
정하는 것뿐입니다. `match_score_event_controller.gd` /
`match_scoreboard_flow_controller.gd` / `battle_scene_match_flow_driver.gd` 를
`shake|flash|hitstop` 으로 훑으면 **0건**입니다.

**피드백이 없는 게 아니라 위치가 틀렸습니다.** 상단 미니 불씨 줄은 득점 순간에
제대로 반응합니다 — `ember_top_mini_row_renderer.gd:226-235` 에서 지는 쪽 불씨
칸이 흔들리고(`center.x += height * 0.10 * sin(...)` + 회전), 흰색으로 뜨고,
`shake + extinguish` 구간에서 오그라들며 꺼지고, `_draw_extinguish_fx` 가 뒤에
붙습니다. 마지막 불씨면 포락이 더 길어집니다(`FINAL_*`).

문제는 그게 **전부 화면 맨 위 불씨 한 칸 크기 안**에서 일어난다는 겁니다. 그
순간 플레이어의 눈은 골라인 근처의 공을 쫓고 있습니다. 필드에서는 아무 일도
일어나지 않습니다 — 카메라 셰이크 0, 히트스톱 0, 골라인 반응 0, 공 파열 0.

즉 **인과가 끊겨 있습니다.** 원인(공이 선을 넘음)이 일어난 자리에는 아무 표시가
없고, 결과(불씨가 꺼짐)는 시선 밖 다른 자리에서 재생됩니다.

불씨 런은 **한 점 = 목숨 한 개**입니다. 벽 충돌 한 번에는 액자 레일 술 장식이
감쇠 진자로 흔들리는데(`battle_feedback_state.gd:10-29`), 목숨이 하나 날아가는
순간에는 필드가 무반응입니다. 중요도가 역전돼 있습니다.

판정: 생산 경로 확정. 실행 미검증.

### P2. 1·2층 보스 초식 전량이 선과 원 — 사용자 규칙 정면 위반

2층은 **셰이더 0, GPUParticles2D 0**입니다. 1층의 1건은 코만도 화기 HUD 테두리로
보스 초식이 아니라 플레이어 쪽입니다.

대표 사례:

- `stage2_water_cannon_visual_renderer.gd:86-88` — 물대포가 **굵기만 다른
  `draw_line` 3겹**입니다. V2가 6층 테트리서 레이저에서 고친 것과 **똑같은 패턴**이
  그대로 남아 있습니다.
- `stage1_pododaejang_skill_renderer.gd:132-133` — 포승줄이 세그먼트마다
  `draw_line` 2겹(어두운 선 + 밝은 선). 밧줄의 꼬임·장력·그림자가 없습니다.
- `stage1_dalji_spinning_top_renderer.gd:189-193` — 연환팽이 발광이 알파만 다른
  `draw_circle` 2겹입니다. 같은 저장소에 `impact_flare_texture_cache.gd`(베이크
  버스트/글로우/스파클)가 있는데 쓰지 않습니다.

1·2층은 **출시된 18보스 중 6보스**가 사는 곳이고 모든 런이 반드시 지나갑니다.
첫인상이 가장 싼 그림입니다.

판정: 드로우 프리미티브 계수로 확정.

### P3. 수호령 초식 23종 중 17종이 평면 원·선

`scripts/lingpet/lingpet_*_renderer.gd` 23개 중 베이크 텍스처·셰이더·파티클을
쓰는 건 6개뿐입니다(`afterglow_leak`, `companion`, `dragon_breath`, `dragon_wing`,
`egg_field`, `hydro_sphere`).

나머지 17개는 `draw_circle` + `draw_line` 만 씁니다:

```
banana_slice  bone_barrier  bubble_trap  doll_curse  duration_field_gauge
gatling_burst ghost_summon  headbutt     moon_orbit  puppet_grab
sand_prison   skeleton_archer solar_bolt  soul_clone star_coil
thunder_orb   wild_roar
```

예: `lingpet_thunder_orb_renderer.gd:31-39` — 뇌령주 폭발 파티클이
`draw_circle(position, size, Color(base.rgb, alpha))` 한 줄입니다. 가산 합성도,
글로우도, 심선도 없습니다. `lingpet_skeleton_archer_renderer.gd`는 620줄 중
선 44 + 원 37, 텍스처 0 — 해골 궁수 전체가 와이어프레임입니다.

수호령은 플레이어 옆에서 **상시** 초식을 쓰는 간판 기능입니다. 보스 초식은
셰이더를 받았는데 수호령은 못 받은, 가장 큰 단일 품질 격차입니다.

판정: 파일별 심볼 대조로 확정.

### P4. 5~8층 스테이지 진입 인트로가 SF 별밭 폴백

`scripts/core/stage_landing_intro.gd:31-59`

`STAGE_BACKGROUND_PATHS` 와 `STAGE_INFO` 둘 다 **1~4층만** 있습니다.
디스크에도 `stage1~4_landing_zoom_background_*.png` 4장뿐입니다.

5층 이상은 `_draw_fallback_space()`(`:452`)로 떨어집니다 — 남색 바탕 + 반짝이는
점 72개 + 청록색 `draw_arc` 한 줄. **리브랜딩 이전 SF 시절 잔재**이고, 조선
민속 수묵이라는 아트 방향과 정반대입니다.

거기에 `_draw_stage_text()`(`:389`)의 폴백은 부제가 빈 문자열이라 **"STAGE 5"
글자 하나만** 뜹니다. 1~4층은 "조선 골목 / 봉인된 용소 / 환몽인형각 / 소림사"가
붙는데 홍련각·만상기관·명부 그늘길·흑뢰 미궁은 이름조차 안 나옵니다.

부수 발견: 1층 진입 인트로 부제는 "조선 골목"인데 탑 층 이름
(`tower_ascent_floor_title_catalog.gd:10`)은 "홍진 어귀"입니다. 같은 장소의
이름이 두 화면에서 다릅니다.

판정: 소스 + 에셋 실존으로 확정.

### P5. 8층 흑뢰 미궁은 Slice 1 셸 — 초식 0

- `stage8_minotaur_state.gd:277` — `# SLICE-5 SEED — 대지강타 지진. No active
  skill logic in the placeholder shell.` **보스 초식이 하나도 없습니다.**
- `stage8_minotaur_boss_skill_hud_renderer.gd:70` — 스킬카드 텍스처 미배선,
  항상 code-native.
- `stage8_minotaur_pillar_background.gd:22-23` — `pillar_motion_sprites` /
  `pillar_reactive_sprites` **파일이 디스크에 없습니다**(base·center_field는 있음).
  다른 층이 다 가진 기둥 모션·리액션 레이어가 빠진 채로 뜹니다.
- 플레이필드 VFX·셰이더·파티클 전부 0.

반대로 **보스 스프라이트 9종(idle/walk L·R/attack/dash L·R/victory/defeat/stun)은
디스크에 실존하고 git 추적 중**입니다(`assets/sprites/bosses/stage8_minotaur/`).
그런데 렌더러 주석(`stage8_minotaur_boss_actor_renderer.gd:15-21`)은 아직
"the stage8 boss sheets do NOT exist yet … `_textures` stays empty"라고
적혀 있습니다. `ResourceLoader.exists()` 가드라 배선은 자동으로 살아났을 것으로
보이지만 **주석이 낡았고, 이 상태가 실행으로 확인된 적이 없습니다.**

판정: 소스 확정 + 에셋 실존 확정, **스프라이트 분기 활성 여부는 미실행**.

### P6. 탑 전환·엔딩 선택·4천왕 연전이 폴백 폰트 + 사각형

`scripts/tower_ascent/tower_transition_presentation_renderer.gd` — 111줄 전체가
`draw_rect` 9 + `draw_string` 9 + `draw_line` 1 입니다.

- `_draw_ending_choice()`(`:54`) — 게임의 **엔딩 분기**("왕의 시련")가 단색 사각형
  패널 + `ThemeDB.fallback_font` 텍스트입니다. 아트도 애니메이션도 없습니다.
- `_draw_gauntlet_transition()`(`:82`) — **4천왕 연전** 예고가 같은 사각형이고,
  상대 이름은 붉은 상자 안 글자 한 줄입니다. 초상화가 없습니다.
- `_draw_map_transition()`(`:37`) — 경로 이동이 원 2개 + "이동 중" 글자.

같은 저장소가 금기개함 개함 연출, 보스 혼 승천, 진달래 꽃잎 벽 같은 걸 만드는데
**서사의 정점인 엔딩 분기가 가장 싼 화면**입니다.

### P7. 광장이 정지된 그림

`scripts/plaza/plaza_background_renderer.gd` 274줄에 **시간 기반 항이 하나도
없습니다**(`sin`/`cos`/`delta`/`elapsed` 0건, 유일한 `_t`는 세로 그라디언트
보간). 건물 렌더러도 같습니다. 실내 오브젝트·상점 클릭·환전 오오라에만 애니메이션이
있습니다.

구름은 `draw_cloud_band()`로 그려지는데 **흐르지 않습니다.** 등불 깜박임, 꽃잎,
빛기둥, 행인 없음. 매 전투 사이에 반드시 돌아오는 허브가 스크린샷처럼 멈춰
있습니다.

### P8. 보스 음성 18종 중 1종만 존재

`assets/sounds/voice/` 계수:

| 화자 | 대사 수 |
| --- | --- |
| smasher + mika (한미량) | 33 |
| dalji (달지, 1층 보스) | 4 |
| commando (호란) | 4 |
| kohaku (발토르) | 2 |
| viper (세린) | 1 |
| **나머지 보스 17종** | **0** |

출시된 보스 18종 중 **달지만** 목소리를 냅니다. 플레이어 쪽도 한미량이 33줄인데
세린은 1줄입니다.

부수: `sfx_positional_panning_plan.md`의 Arch B(AudioEffectPanner)는 배선이
끝났지만 문서 상태가 아직 "S3 모니터 재청취 대기"이고, 패닝은
`game_audio.gd:4082` 타격 경로에만 붙어 있습니다. 사운드작업 1~3회차 전부
**청감 검증 미실시**로 남아 있습니다.

### P9. 전역 후처리·블룸 여전히 부재 (9/08 F7·F8, 사용자 결정 대기)

`WorldEnvironment`가 전투 경로에 하나도 없고(유일한 참조는
`stage1_courtyard_3d.gd:120` 3D 안뜰), `project.godot`에 `hdr_2d` 설정이
없습니다. `BackBufferCopy` 소비처는 3곳뿐입니다(퐁크 환영 파문, 패배 색복원,
HUD 구슬 덴트).

히트스톱 색수차, 대쉬 방사 블러, 빙결 성에, 화상 열왜곡 같은 순간 후처리가
여전히 0입니다. 모든 발광을 ADD 절차 드로우와 베이크 소프트글로우로 위조 중이고
GRT-047(어두운 아트 × ADD)·GRT-065의 근본 원인으로 남아 있습니다.

이득이 가장 크지만 전 화면 아트 톤과 72FPS 예산을 동시에 건드립니다.
**아트 방향 결정 사항이라 지시문을 발행하지 않고 사용자 안건으로 올립니다.**
(9/08과 동일한 상태)

### P10. 6·7·8층 보스 슬롯이 1/3 — 후반부가 얇게 느껴지는 구조적 원인

`scripts/tower_ascent/tower_ascent_boss_registry.gd:75-89`

```gdscript
6: [ {테트리서}, null, null ],   # TODO(F6 slot 2/3)
7: [ {아카무 리고}, null, null ], # TODO(F7 slot 2/3)
8: [ {미노타우로스}, null, null ], # TODO(F8 slot 2/3)
```

1~5층은 3슬롯이 꽉 차 있고(15보스), 6~8층은 1슬롯씩(3보스)입니다.
9~12층은 `SPECIAL_FLOOR_ENCOUNTER_SLOTS`의 `STATUS_NEW_DESIGN` / `STATUS_SHELL`
입니다. 순수 연출 결함은 아니지만, **후반 층에서 매번 같은 보스만 나오는 것**이
"뒤로 갈수록 빈약해진다"는 체감의 가장 큰 원인입니다. P4·P5와 같은 구간입니다.

### P11. 발토르(blacksmith)가 초식 아이콘도 전용 연출도 없이 선택 가능

`scripts/ui/character_select_data.gd:1687` — `"skill_icon_paths": []`,
`skill_preview_ids` 없음. 런타임은 `blacksmith_thor_shield_state.gd`(1070줄) 하나만
구현돼 있고 `blacksmith_skill_state.gd`는 **1줄 스텁**입니다. fx_host 0, 전용
렌더러 0. 선택 화면에서 대표 초식 칸이 비어 있고, 전투에서도 시그니처 이펙트가
없습니다.

(옵티머스는 `hidden_in_character_select: true`라 같은 문제지만 노출되지
않습니다.)

## §3 이미 좋은 곳 — 기준선

비교 기준이 있어야 위 판정이 의미가 있어서 함께 적습니다.

- 코어 타격 이펙트(`impact_effects_renderer.gd`)는 베이크 플레어·쇼크웨이브
  텍스처 기반이고 LOD 상한까지 잡혀 있습니다. 가장 자주 보는 랠리 타격은 좋습니다.
- 라운드 종료 불씨 전광판, 진달래 꽃잎 벽, 보스 혼 승천, 금기개함 개함,
  수호의 샘터 기도, 층 전환 불씨 충전, 무공 강화 화염은 전부 전용 연출이 있습니다.
- BGM은 전투 랜덤 풀만 20곡 이상 + 층 노드 BGM 별도.
- 게임패드 진동이 타격 속도에 비례해 곡선으로 붙어 있습니다
  (`battle_feedback_state.gd:31-44`).

## §4 제안 배치 (파일 소유 분리 확인함)

CLAUDE.md의 레인 분담 규칙(절차 FX = Claude, 비트맵/imagegen = Codex) 기준입니다.

| 배치 | 레인 | 주제 | 소유 파일 | 충돌 |
| --- | --- | --- | --- | --- |
| W1 | Claude | **득점 순간 연출** (골라인 파단·공 파열·히트스톱·셰이크) | `ball_motion_event_processor.gd` + 신규 fx_host | 없음 |
| W2 | Claude | **수호령 초식 17종 빛 전환** (베이크 글로우·가산 심선) | `scripts/lingpet/*_renderer.gd` | 없음 |
| W3 | Claude | **1·2층 보스 초식 셰이더화** (물대포·포승줄·연환팽이) | `stage1/`·`stage2/` 렌더러 | 없음 |
| W4 | Codex | **5~8층 진입 인트로 배경 4장** + 부제 카피 | `assets/sprites/hud/stage*_landing_zoom_*` + `stage_landing_intro.gd:31-59` | 없음 |
| W5 | Codex | **8층 기둥 모션·리액티브 스프라이트 2장** + 낡은 주석 정리 | `assets/sprites/hud/stage8_*` | W4와 파일 분리 |
| W6 | Claude | **엔딩 선택·4천왕 연전 화면 승격** (한지 패널·인장·전환 연출) | `tower_transition_presentation_renderer.gd` | 없음 |
| W7 | Claude | **광장 앰비언스** (구름 흐름·등불 흔들림·꽃잎) | `plaza_background_renderer.gd` | 없음 |
| — | 사용자 결정 | **P9 전역 블룸/후처리** | 전 화면 톤 + 72FPS 예산 | 지시문 미발행 |
| — | 사용자 결정 | **P8 보스 음성**, **P10 6~8층 보스 증설**, **P11 발토르 초식** | 콘텐츠 범위 | 지시문 미발행 |

W1~W3가 체감 대비 비용이 가장 낮습니다. W1은 한 지점이고, W2·W3은 이미 저장소에
있는 베이크 글로우 헬퍼(`impact_flare_texture_cache.gd`, `soft_glow_texture.gd`)를
재사용하면 새 셰이더 없이도 크게 올라갑니다(PSO 단계 증설 회피).

**W6의 상대 초상은 별건입니다.** 보스 초상 비트맵은 달지 1종
(`assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png`)뿐이고 나머지는
스킬카드·워킹 시트만 있습니다. 한지 패널·인장·전환 연출은 절차 드로우라 Claude
단독으로 완결되고, 출시 보스는 기존 idle 시트 프레임 재사용(런타임 배선)으로
붙일 수 있습니다. 새 초상을 뽑는 건 Codex 레인이고, 4천왕은
`STATUS_NEW_DESIGN`이라 보스 설계가 선행돼야 합니다.

배치 레인은 **픽셀을 어떻게 만드느냐**로만 갈립니다(CLAUDE.md, 사용자 결정
2026-09-04). 절차 FX는 Claude가 프리웜·생명주기 정리·표준 게이트까지 끝까지
들고 가고, 비트맵/imagegen은 Codex가 생성부터 임포트·로더 경로까지 들고
갑니다. 게이트를 피하려고 다른 레인으로 넘기지 않습니다.

## §5 9/08 조사에서 닫힌 항목

| 항목 | 상태 |
| --- | --- |
| F1 프리웜 씰 재귀화 + 미프리웜 3종 | 닫힘 (`battle_pso_prewarmer.gd:155` step33 등) |
| F2 보스 피격 바디 플래시 | 닫힘 (`shaders/boss_hit_flash.gdshader`) |
| F3 6층 레이저·크리스탈 | 닫힘 (`stage6_tetriser_beam/crystal.gdshader`) |
| F4 7층 잔상·홀로그램 | 닫힘 (`stage7_akamu_afterimage/hologram_glitch.gdshader`) |
| F5 5층 전용 화염 | 닫힘 (`stage5_hongryun_flame.gdshader`) |
| F6 상태이상 오버레이 선→빛 | 닫힘 (V4) |
| **F7 화면 전역 후처리** | **열림 → P9** |
| **F8 전역 블룸/글로우** | **열림 → P9 (사용자 결정)** |

셰이더 총수 23 → 40개로 늘었습니다.

---

조사만 수행했고 코드·에셋은 건드리지 않았습니다. 실행 검증(스모크·실창 캡처)은
배치 발행 시점에 붙입니다.
