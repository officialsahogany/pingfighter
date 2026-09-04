# 지시문 CG — 상승무공 「잔향」 이펙트 절차 고품질 재구축 (Claude 레인)

발행: 관제탑 2026-09-05(사용자 지시 "잔향 이펙트도 지금 꺼 없애고 클로드로 고퀄리티로 업그레이드").
정책 `a521b3edc`: 절차형 FX 는 Claude 레인. 격리 워크트리 신규 `claude/reverb-vfx-20260905`
(완전 체크아웃 + 형제 트리에서 임포트 캐시 씨딩). **금지**: 본 트리 편집·통합·푸시. 자기
브랜치에 커밋 후 보고. 기준은 착수 시점 최신 HEAD.

## 대상과 현재 상태

- 잔향 = 무공 융합 부산물 `reverb`(`perk_fusion_byproduct_catalog.gd:38`): "초식 사용 뒤 3초 동안
  이동 속도 +70%". 게임플레이 수치·지속은 **불변**.
- 시각 소유자: `godot/scripts/characters/perk_fusion_reverb_vfx_state.gd`(211줄). 지금은
  **즉시모드 선만** 쓴다 — `draw_arc` 6·`draw_line` 5, 셰이더·파티클·트윈·텍스처 0.
  겹: 잔상(호 2 + 셰브론 선 2 + 레인 선 3) / 상시 바람 인장(호 2 + 획 선) / 발동 플래시(링 2 +
  광선 12). 전부 폐기 대상이다("절차로 그은 둘레선·뻗은 선" 금지 규칙 위반).
- 호출 사슬: `battle_playfield_scene_drawer._draw_perk_fusion_byproduct_effects`(perf 라벨
  `01c.perk_fusion_byproduct`) → `runtime_perk_state.draw_perk_fusion_byproduct_effects` →
  `runtime_perk_fusion_runtime_state.draw_byproduct_effects` → `perk_fusion_byproduct_runtime.draw`
  → `_reverb_vfx_state.draw(canvas, shake_offset)`. 가시성 게이트는
  `has_perk_fusion_byproduct_visible_effects`.
- 씰: `perk_fusion_reverb_vfx_smoke.gd`(활성 샘플 대기·플래시 arm·트리거 카운트·방향 인지 잔상·
  정지 프레임 무스폰·상한 6·순간이동 정리·라운드 리셋·미보유 시 무출력·+70% 불변·재트리거
  갱신·만료 틱 동시 소멸·coalesced redraw 1회)와 `perk_fusion_reverb_vfx_visual_qa.gd`.
  **상태 계약과 스냅샷 키(`reverb_vfx_*`)는 유지**하고 그리기만 바꾼다. 단언은 지우지 말고,
  겹 교체로 의미가 바뀌는 단언만 새 겹 이름으로 갱신하라.

## 디자인 방향 (Claude 가 미학을 주도한다)

「잔향」은 초식이 남긴 **소리의 여운**이다. 한미량이 달릴 때 뒤에 남는 것은 선이 아니라
**공기가 울리는 층**이어야 한다.

- 잔상: 패들 실루엣이 **빛으로 찍힌 잔상 판**(패들 크기의 부드러운 캡슐 조각, 가운데가 차고
  가장자리는 안개처럼 풀리는 발광) 이 이동 방향 반대로 늘어지며 사라진다. 첫 잔상은 밝은
  청록, 뒤로 갈수록 금빛 여운으로 식는다(현재 팔레트 청록 (0.36,0.96,1.0)·금 (1.0,0.80,0.24)
  유지, 겹으로 재해석).
- 상시(3초 동안): 패들 주위에 **동심 음파 고리**가 바깥으로 번지며 옅어지는 층(셰이더로
  파문 밴드·미세 노이즈), 이동 방향 뒤로 흐르는 **입자 여운**(GPUParticles2D, 작은 빛점·짧은
  꼬리, 속도 벡터를 이동 방향에 묶는다).
- 발동 순간(0.46초): 소리가 터지듯 **충격 파문 1겹 + 코어 백열 + 흩날리는 빛가루**. 링을
  선으로 긋지 말고 조각(ripple_ring 류) ADD 로. 히트스톱·화면 흔들림 추가 금지.
- 과하지 않게: 잔향은 3초짜리 상시 버프라 매 초식마다 뜬다. 상승무공 HUD 발동(CA)보다
  존재감이 크되 경화수월(CC)보다는 작아야 한다. 발동 순간만 밝고 상시 층은 은은하게.

## 조합 (공통 계약)

절차 베이크 조각(`ImageTexture`, 프리웜에서 굽기) + 전용 `.gdshader` + `GPUParticles2D` +
`Tween`. 정본 참조: `stage3_alice_mirror_fx_host.gd`(호스트·조각 캐시·프리웜 사다리, CC),
`perk_fusion_spellbreaker_ward_fx_host.gd`(부트 프리웜 컨트롤러가 생성·바인딩하는 분리 호스트,
CB), `smasher_warp_gate_fx_host.gd`(슬롯별 one_shot 파티클, CE). 잔향은 **CB 와 같은 소유
체인**을 쓴다: `perk_fusion_byproduct_runtime` ↔ `runtime_perk_fusion_runtime_state` ↔
`runtime_perk_state` 에 bind/get/snapshot, 부트 프리웜 컨트롤러가 조각 베이크 후 호스트를
생성해 씬에 붙이고 바인딩(GRT-063 봉인), `battle_playfield_scene_drawer` 가 sync.

### 금지
- 선 금지: `draw_line`/`draw_arc`/`draw_polyline` 로 둘레·광선·셰브론을 긋지 마라. 채움 다겹·
  광대·빛점으로.
- `draw_colored_polygon`/`draw_circle` 호출당 비용(GRT-066): 4점 쿼드는 `draw_primitive`,
  작은 정적 마크는 구워서 blit.
- ADD 에 rgb×alpha 프리멀티플라이 금지(GRT-065). 어두운 배경에서 발광 예산 먼저(GRT-047).
- `_draw`/`_process`/첫 가시 프레임 할당·동기 로드 금지. 연출 RNG 는 독립 `RandomNumberGenerator`.
- 플레이필드 밖 누출 금지: 잔상이 벽 근처에서 레터박스로 새지 않도록 플레이필드 클립 호스트
  아래에 두거나 프래그먼트 클립(GRT-045/046).
- 비트맵 자산 생성 금지(Codex 레인). `reverb_orb.png` 는 HUD 아이콘이라 건드리지 않는다.

### 필수
- 정리 경로: 득점·서브 대기·라운드 재시작·리셋·취소·스테이지 전환·만료 틱. 기존 상태 계약의
  `reset_round`/`reset_all`/`clear_visuals`/만료 동시 소멸을 호스트까지 관통시켜라.
- 잔상 상한 6, 순간이동(180px 이상 점프) 시 잔상 전량 정리, 정지 프레임 무스폰 — 상태 계약
  그대로. 잔상 조각은 슬롯 풀로 재사용(매 스폰 `new()` 금지).
- 프레임 비용 before/after(잔상 6장 + 상시 층 + 발동 순간). HUD 상시 예산 락스텝(GRT-043).

## 씰
- 기존 `perk_fusion_reverb_vfx_smoke` 전 단언 GREEN(겹 이름 갱신만 허용).
- 호스트 생성 소유자 씰(CB 패턴): 부트 사다리 완주 후 호스트 존재·부모·바인딩·중복 부착 0.
- 비헤드리스 픽셀 씰: 발동 순간 코어 발광 델타 > 임계, 상시 층 델타 > 0, 만료 틱 이후 델타 == 0,
  플레이필드 밖 델타 == 0. 역방향: 호스트 생성 호출을 끊으면 RED, 클립을 끄면 누출 단언 RED.
- 신규 씰은 CI·pre-push 각 1회, 락스텝.

## 게이트
표준 전체 + 실창 Vulkan 캡처: 발동 순간 / 이동 중 잔상 / 정지 중 상시 층 / 만료 직후 4장,
그리고 현재 구현과 같은 프레임 before/after 비교.

## 보고 (공통 형식)
겹 표(조각·역할·셰이더 유니폼·파티클·트윈 엔벨로프), 프리웜 지점·정리 경로, 프레임 비용
before/after, 캡처 4장, 역방향 RED 라인.
