# 피드백17 배치 Z 버그 스윕 보고

- 기준선: `b8eb9655f78cf727fea8c957eb9e11c07c5eb1b4` (`ef98cc44b` 이후 최신 HEAD)
- 격리 브랜치: `codex/feedback17-z-bug-sweep-20260901`
- 격리 worktree: `D:\codex_tmp\bosspong_feedback17_z_bug_sweep_b8eb9655f`
- 본 트리 편집/통합/푸시: 없음

## Z1 경로 화폐 충돌 FX 좌표

회귀 계보는 다음과 같다.

1. `1029339cd`와 `2d6ba4310`(2026-08-20)은 Stage 3 하위 렌더러가 caller의
   playfield transform을 identity로 덮는 같은 계열 결함을 수정하고 픽셀 봉인을
   추가했다.
2. `6d60b98b7`(2026-08-31)은 Tower route 충돌 파편을 flow renderer에 도입했다.
3. `d41e3acc3`(2026-09-01)은 고품질 충돌 FX를 전용 helper로 추출하면서 모든
   flare/조각을 `draw_set_transform(center, rotation, ...)` 뒤 identity reset으로
   그렸다. 실제 caller인 `battle_scene_drawer`의
   `draw_set_transform(offset, 0, scale)`까지 지워 이후 FX가 원시 게임 좌표, 즉
   화면 좌측 상단에 나타났다.
4. 기존 Tower 비주얼 QA는 Node2D 자체의 position/scale로 배치해 CanvasItem의
   draw transform 상속 파괴를 재현하지 못했다.

수정은 텍스처를 회전된 4점+UV `draw_polygon`으로 그리고 절차형 fallback도 점을
직접 변환하도록 했다. helper의 `draw_set_transform` 호출은 0개다. GRT-061로
`offset + (position + shake) * scale` 계약과 픽셀 봉인을 기록했다.

## Z2 Ponk aura 노드 잔상

`40185bb974`(2026-08-28)은 같은 battle scene 안에서 Tower 지도로 이동할 때
`tear_down_from_canvas(owner, false)`를 호출하도록 했지만, 정리 대상은 owner의
직접 자식 네 이름뿐이었다. 실제 host는 coordinator가 `call_deferred("add_child")`로
붙이므로 전환 순간 미부착일 수 있고, playfield 하위 canvas에 중첩될 수도 있다.
또한 생성 시 전역 정리 등록은 awaken aura 하나에만 존재했다. 기존 테스트의 fake
host 네 개는 모두 owner 직접 자식이라 이 누락을 가렸다.

수정은 magnetic/meditation/illusion/awaken 네 host 모두를 생성 즉시 약한 host/owner
참조로 등록한다. 전투 reset 및 clear-to-node 경계는 등록 host와 직접 자식 fallback을
instance id로 합쳐 한 번씩 `tear_down(false)`한다. 새 transition 봉인은 실제 네
host를 중첩 canvas에서 deferred 부착한 뒤 활성 envelope/시계/가시성 0과 prewarm
보존을 확인한다. 규칙은 GRT-062에 기록했다.

## Z3 양의회천 충돌 통과

기존 이동 봉인은 `ball_vel * delta`로 공을 먼저 옮겨 `ball_vel`을 px/sec처럼
취급했다. 프로덕션은 반대로 mythic item을 공 이동보다 먼저 update하고, 공 속도는
px/frame이므로 실제 이동은 `ball_vel * delta * 60`이다. 따라서 기존 충돌은 아직
이동하지 않은 한 점만 검사해 고속 공이 같은 tick에 파동 띠를 통과하는 구간을
보지 못했다.

mythic owner가 이번 tick의 실제 공 구간을 `delta * 60`으로 예측하고, 움직이는 파동
전면에 대한 상대 x 및 y 띠의 segment/AABB 진입 시점을 계산한다. 4 px/frame 실제
이동과 190 px/frame 1-tick 터널링 봉인이 모두 반사되며 속력 크기를 보존한다.

## Z4 양의회천 좌우 교차 인상

`97908a66e`의 signed front owner는 이미 left x 감소/right x 증가를 제공했지만,
320px 승인 비트맵의 본체가 생성 직후 약 48~106px 떨어진 전면 뒤로 전부 그려져
발사 원점을 넘어갔다. 그래서 오른쪽으로 움직이는 branch 본체가 왼쪽에, 왼쪽으로
움직이는 branch 본체가 오른쪽에 보여 교차 이동처럼 보였다.

렌더러가 각 branch의 front-to-origin 거리만큼 source back extent를 잘라 본체가
발사 원점을 넘지 않게 했다. 절차형 fallback도 같은 원점 가드로 수평 성장한다.
봉인은 left x속도 < 0, right x속도 > 0, 좌우 발산거리 증가, bitmap inner edge의
원점 보존을 단언한다. 모든 초식 activation을 소비하는 기존 T3 hook은 변경하지
않았다.

## 검증

- 집중 GREEN: `tower_route_serve_wind_target_smoke`,
  `stage4_ponk_fx_host_lifecycle_smoke`, `yangui_hoechun_wave_contract_smoke`,
  `feedback13_v6_yangui_wave_sheet_boundary_smoke`
- deliberate RED: Z1 transform reset, Z2 registered-host cleanup 제거, Z3 px/frame
  segment 예측 제거, Z4 방향 부호 반전이 각각 해당 봉인을 실패시켰다.
- 비헤드리스 Vulkan: Z1 `impact_lit=820`, `raw_top_left_lit=0`; Z4 양쪽 bitmap
  pixel 봉인 `824/2926`(60 FPS 및 144 FPS 동일)
- focused CI/pre-push 목록: `310/310` lockstep 유지
- touched GDScript warning scan: 9/9, 경고 0
- headless load: 작업 트리의 일치하는 `NeoDunggeunmoPro.ttf` import cache를 보충한 뒤
  graceful shutdown 및 wrapper GREEN
- full warning scan: 3,757개 중 450~900 구간에서 수정 범위 밖 기존 폰트·HUD PNG의
  `.fontdata`/`.ctex` import cache 부재로 중단. touched-path 9/9 GREEN과 분리한 격리
  worktree 환경 RED이며, 관련 없는 asset/import 기준선을 수리하지 않았다.
- agent harness 검증 및 `git diff --check`: GREEN
