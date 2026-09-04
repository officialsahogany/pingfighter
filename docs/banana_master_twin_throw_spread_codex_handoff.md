# 지시문 — 바나나의 달인 2발을 서로 다른 착지점으로 (Codex)

발행: 관제탑 2026-09-05(사용자 지시 "비슷한 위치에 도착하게 던지는 게 아니라 서로 다른 위치로.
현재 2개가 너무 가까이 붙어 있음"). 격리 워크트리 신규 `codex/banana-master-spread-20260905`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고. 완전 체크아웃 + 임포트 캐시 씨딩.

## 현재 코드 (관제탑 확인)

`godot/scripts/items/active_item_throw_banana.gd:18-31` — `banana_master` 보유 시 발사체 2개를
같은 `target_pos.x` 의 **±18px**(총 36px 간격)에 떨어뜨린다. 착지 바나나의 보스 접촉은
`update_landed` 의 `boss_rect.intersects(banana_rect)` 이고 보스 패들 폭이 약 155px 이라, 36px
간격은 사실상 한 자리다(둘 다 같은 프레임에 밟히거나 둘 다 빗나간다). 원본 pygame 에는 이
퍽이 없다(`banana_target_x = BOSS.centerx ± 50` 단발뿐) — 파리티가 아니라 **설계 수정**이다.

## 지시

1. **간격 상수를 두어 두 착지점을 분명히 가른다.** `BANANA_MASTER_TWIN_GAP_PX` 를
   `active_item_throw_controller.gd` 상수부(`BANANA_*` 옆)에 선언하고 목표점 좌우로 ±gap/2.
   기본값은 **보스 패들 폭보다 크게** 잡아 두 바나나가 서로 다른 레인이 되게 하라(실측한
   `banana_rect` 폭·보스 패들 폭 155 를 근거로 수치를 정하고 주석에 근거를 적어라. 관제탑
   추정 140~180px). 절대 `18.0` 리터럴을 그대로 두지 마라.
2. **벽 클램프가 간격을 무너뜨리면 안 된다.** 목표점이 벽 근처(x<30+gap/2 또는
   x>field−30−gap/2)면 두 점을 **쌍으로 안쪽으로 밀어** 간격을 유지한다. 지금처럼 각각
   clamp 하면 벽 쪽에서 다시 붙는다.
3. 비행 궤적: 두 발사체의 `vel.x` 는 각자 목표에 맞춰 다시 계산(`travel_frames` 공유). 착지
   위치는 `target_position` 을 그대로 쓰는 현 구조 유지. 발사 순서·연출 RNG(`_build_throw_presentation_rng`)
   는 결정적으로 유지해 씰이 흔들리지 않게 하라.
4. 단발(퍽 미보유)은 **불변**. 링펫 바나나(`lingpet_banana_slice_*`)·원숭이 바나나(stage2) 는 범위 밖.
5. 캠프파이어 요리로 `banana_master` 를 얻는 경로(`active_item_runtime.gd:340~`)는 건드리지 않는다.

## 씰 (`active_item_throw_banana_smoke.gd` 확장)
- 퍽 보유 시 두 착지 x 의 차 == gap(±1px), 둘 다 필드 안.
- 벽 케이스 2건(목표 x=35, x=725): 두 점 모두 [30, field−30] 안이고 차 == gap 유지.
- 단발 케이스: 착지 x == 목표 x(회귀 없음).
- 역방향: gap 을 36 으로 되돌리면 첫 단언 RED.
- CI·pre-push 등재 변경 없음(기존 씰 확장). 락스텝 유지.

## 게이트
표준 전체(경고 스캔 `-Paths`, headless, `git diff --check`, 접촉 스모크). 실창 캡처 1장: 퍽
보유 상태에서 던진 직후 두 바나나가 떨어져 놓인 화면(보스 패들과 나란히 보이게).

## 보고
간격 수치와 근거, 벽 케이스 처리 diff 요지, 씰 라인(정/역), 캡처.
