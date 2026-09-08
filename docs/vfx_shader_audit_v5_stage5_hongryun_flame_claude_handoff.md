# 배치 V5 — stage5 홍련 전용 화염 셰이더 (Claude 레인)

조사 원문: `docs/vfx_shader_audit_20260908_report.md` F5.

## 배경 (근거)

stage5 홍련은 fx_host가 8개나 있는데 전용 셰이더가 0개입니다.

홍련폭염 3단계 호스트가 전부 신화 아이템용 `mythic_writhe.gdshader`를 빌려
씁니다.

- `stage5_hongryun_inferno_charge_fx_host.gd:6` — `WritheEmber` preload
- `stage5_hongryun_inferno_trail_fx_host.gd:16` — 동일
- `stage5_hongryun_inferno_burst_fx_host.gd:10` — 동일

charge 호스트 주석이 스스로 밝힙니다.

> 모듈러 VFX 레이어링 1차 구현 - WritheEmber 셰이더 쿼드 + inward
> GPUParticles2D. playfield_renderer의 direct-draw aura는 fallback으로 그대로
> 유지된다.

즉 1차 구현이 그대로 남아 있고, 화염 보스가 화염 셰이더 없이 신화 아이템의
꿈틀거림 셰이더로 불을 표현합니다. 정작 불꽃 셰이더는
`tower_reward_upgrade_success_flame.gdshader`라는 이름으로 타워 보상 연출용에만
존재합니다.

## 범위

포함

1. 홍련 전용 화염 셰이더를 만든다. 상승 대류, 화심과 외염의 색온도 분리,
   불규칙한 혀 끝, 잔불이 보여야 한다.
2. charge / trail / burst 3단계가 같은 화염 언어를 쓰되 단계별 성격이 달라야
   한다. 응축, 질주, 폭발.
3. `WritheEmber` 의존을 이 3개 호스트에서 걷어낸다. 신화 아이템 쪽 사용처는
   건드리지 않는다.
4. `playfield_renderer`의 direct-draw aura 폴백을 유지할지 제거할지 판정하고
   근거를 적는다.

제외

- `stage5_hongryun_playfield_renderer.gd`, `stage5_hongryun_actor_renderer.gd`,
  `stage5_hongryun_boss_skill_hud_renderer.gd`, `stage5_hongryun_fire_machine_event.gd`.
  전부 본 트리에서 더티다. 이번 범위에서 뺀다.
- 단홍(danhong) 관련 파일 전부. `stage5_danhong_*`와 `stage5_boss_state.gd`는
  미추적 신규 WIP다. 진행 중인 다른 작업이므로 절대 건드리지 않는다.
- `mythic_writhe.gdshader` 자체와 신화 아이템 쪽 사용처.
- 보스 액터 렌더러. 배치 V1이 그쪽을 만진다.

## 소유자 파일

새로 만드는 것

- `godot/shaders/stage5_hongryun_flame.gdshader`

접촉하는 것 (셋 다 본 트리 클린)

- `godot/scripts/stages/stage5/stage5_hongryun_inferno_charge_fx_host.gd`
- `godot/scripts/stages/stage5/stage5_hongryun_inferno_trail_fx_host.gd`
- `godot/scripts/stages/stage5/stage5_hongryun_inferno_burst_fx_host.gd`
- `godot/scripts/core/battle_pso_prewarmer.gd` — 표 + 프리웜 함수

stage5 디렉터리는 진행 중 WIP가 섞여 있습니다. 위 4개 경로 밖으로 나가지
마십시오.

## 구현 요구

- 리디자인은 겹 단위 치환이다. 단순화가 아니다. 현재 3-layer(head sprite +
  dragon ring + ember particles) 구성의 겹 수를 줄이지 않는다.
- `tower_reward_upgrade_success_flame.gdshader`를 먼저 읽는다. 재사용할 수
  있으면 재사용하고, 못 하면 왜 못 하는지 적는다. 새 셰이더를 만드는 것이
  기본값이 아니다.
- 이펙트는 선이 아니라 빛으로 만든다.
- `blend_add`에 rgb×alpha를 넣으면 alpha 제곱으로 죽는다(GRT-065). 어두운 배경
  위 화염은 이 함정에 특히 잘 걸린다.
- 절차 베이크 조각 + `.gdshader` + `GPUParticles2D` + `Tween` 조합을 쓴다.
  베이크는 부트 스텝 선두에서 돈다.
- `_draw`, `_process`, `_physics_process`, 첫 가시 전투 프레임에서 할당하거나
  리소스를 동기 로드하지 않는다.
- 4점 텍스처 쿼드는 `draw_primitive`를 쓴다.
- 스케일·회전이 걸리는 셰이더 스프라이트에 `TextureRect`를 쓰지 않는다.
  `Sprite2D`를 쓴다(GRT-038).
- FX 호스트의 월드 좌표는 기존 공식을 따른다. 임의로 바꾸지 않는다.
- 물리 경로에서는 `request_battle_redraw()`를 부른다.
- 연출 랜덤은 독립 `RandomNumberGenerator`를 쓴다.
- burst는 1회성이고 재트리거 시 직전 burst를 즉시 끝내는 계약이 이미 있다.
  그 계약을 깨지 않는다.
- 득점, 서브, 라운드 재시작, 리셋, 취소에서 세 호스트 모두 정리되는지 확인한다.
- 프리웜 표 편집 규칙(GRT-035 회피). 자기 키 1줄만 정렬 위치에 삽입한다.

## 검증 게이트

1. 포커스 스모크. charge 진입·피크, trail 이동, burst 트리거·연속 재트리거,
   3단계 전부 해제를 덮는다.
2. 역레그 필수. `sync_state(active=false)` 후 자식 스프라이트와 파티클이 전부
   내려가는지 단언하고, 그 단언이 실제로 RED가 될 수 있는지 보인다.
3. 신화 아이템 회귀. `WritheEmber`를 쓰는 다른 사용처가 이 변경으로 영향받지
   않는지 확인한다.
4. `godot/tools/run_headless_load_check.ps1`
5. `godot/tools/run_warning_scan.ps1 -Paths`
6. `git diff --check`
7. 실창(Vulkan) 픽셀 확인. 760x750에서 3단계를 각각 캡처한다. 어두운 배경 위
   발광 예산을 눈으로 확인한다.
8. 냉간 진입과 정상 상태 프레임 비용을 둘 다 잰다.

## 진행 규칙

- 격리 후보 트리에서 작업하고 본 트리를 편집하지 않는다.
- 반송이어도 후보 브랜치에 커밋한다. 워크트리를 지우기 전에 커밋한다.
- 착지는 하지 않는다. 관제탑이 통합한다.
- 측정 레인 플래그가 점유 중이면 배타 측정만 미룬다.
- 커밋은 항상 백그라운드로 돌린다.
- 새 워크트리는 `.godot/imported` 캐시를 형제 트리에서 시딩한다. 트리당 Godot
  프로세스는 1개다.
- 기획에 없는 서사나 대사, 세계관을 추가하지 않는다.

## 완료 보고

- 3단계 각각의 겹 구성표.
- `tower_reward_upgrade_success_flame` 재사용 판정과 근거.
- 실창 캡처 전후 비교. 어두운 배경 위 발광 예산 확인 결과.
- 냉간 진입과 정상 상태 프레임 비용.
- 폴백 aura 처분과 근거.
- 역레그 RED 출력.
- 수리·유예·차단·미검증 구분.
