# 노드 경로 wrap 탈출 씰 — 반송 rev1 (관제탑, 2026-09-04)

발행: 관제탑. 후보 `codex/route-wrap-escape-seal-20260904` tip **`a43d9cca9`**
(기준 `d935c1527`). 후보는 보존 목적으로 관제탑이 커밋해 두었다. 그 위에 이어서
작업하라. **새 워크트리를 만들거나 기준선에서 다시 시작하지 마라.**
**금지**: 본 트리 직접 편집·통합·푸시.

## 반송 사유 — 씰이 공허하다

씰은 GREEN 을 내지만, 그 GREEN 은 지키려던 불변식과 무관하다.
관제탑이 후보 파일을 건드리지 않고 계기 사본으로 실측한 결과다.

```
PROBE reasons={ "horizontal_velocity": 86019 }     # target_hit 0건
PROBE adversarial angle= 0.00000 reason=horizontal_velocity elapsed=3.267 escape_vx=0.358501315
PROBE adversarial angle=-0.01000 reason=horizontal_velocity elapsed=0.017 escape_vx=-0.001195551
PROBE adversarial angle= 0.01000 reason=horizontal_velocity elapsed=0.017 escape_vx= 0.001195551
route_wrap_escape: samples=86019 max_sec=3.267 worst_angle_deg=0.00000 worst_wind=calm:0 worst_nodes=2
```

1. **86,019 표본 중 노드에 도달한 표본이 0건이다.** 전부
   `reason=horizontal_velocity` 로 종료했다. 씰은 "공이 노드를 맞힌다"를
   한 번도 관측하지 않았다.
2. **균등 격자 86,016개는 첫 프레임에서 끝난다.** N=4096 을 [-55, 55] 에
   균등 배치하면 step=0.026862°, 최소 |각도|=0.013431° 이고 정확히 `0.0` 은
   **표본에 포함되지 않는다**. 그때 |vx| = 0.001606 px/frame 으로 이미
   `HORIZONTAL_ESCAPE_EPSILON`(1e-06)을 넘는다. 즉 발사 각도가 0이 아니면
   1프레임째에 "탈출" 판정이 나온다. 항진명제다.
3. **적대 표본 ±0.01° 도 1프레임(0.017초)에 탈출 처리**되고 그때 vx 는
   0.0012 px/frame 이다. 72tick 기준 0.086 px/s — 100px 옆 노드까지 약 19분이다.
   이건 탈출이 아니라 **고착의 정의 그 자체**인데 씰은 GREEN 을 준다.
4. 따라서 결론 "수직 고착이 재현되지 않아 최소 |vx| 클램프 불필요"는
   **이 씰로 뒷받침되지 않는다.** 역방향 RED(wrap 직후 vx=0 강제) 역시
   판정식만 검증했을 뿐 불변식을 검증하지 않았다.
5. 원장 문구도 과잉 주장이다 — "seals that route against vertical softlock
   ... under a literal five-second escape ceiling" 은 현재 측정과 어긋난다.

## 지시

1. **탈출의 정의를 노드 명중으로 바꿔라.** `STATUS_HIT` 만 탈출이다.
   `HORIZONTAL_ESCAPE_EPSILON` 경로는 삭제하라. vx 가 0이 아니라는 사실은
   탈출의 증거가 아니다.
2. **표본이 실제로 시뮬레이션되게 하라.** 각 표본은 노드 명중 또는 상한
   도달까지 돌아야 한다. 그 결과 프레임 예산이 커지므로 표본 설계를 다시 하라.
   - 균등 격자는 줄여도 좋다(예: 각도 512 × 바람 3 × 배치 3). 표본 수보다
     **한 표본이 끝까지 도는 것**이 중요하다.
   - 대신 0° 근방을 조밀하게 훑는 밴드를 따로 둬라
     (예: |각도| ≤ 0.5° 를 로그 간격 32점, 부호 양쪽). **정확히 `0.0` 을
     반드시 포함하라.**
3. **패들 개입 없는 레그를 반드시 넣어라.** 현재 0° 표본이 3.267초에
   vx=0.3585 를 얻은 것은 고정 플레이어 패들이 발사 열에 서 있어 튕겼기
   때문이다. 생산에서는 플레이어가 패들을 움직여 **피할 수 있다**.
   패들을 공 열 밖에 주차한 레그에서 같은 표본이 어떻게 되는지 측정하라.
   이것이 진짜 소프트락 시나리오다.
4. **상한은 측정 후에 정하라.** 현재 5.0초는 근거가 없다. 실제 노드 명중
   분포를 먼저 뽑고(중앙값·p95·최댓값), 최댓값에 여유를 둔 리터럴을 박아라.
   터미널 라인에 **사유별 집계**를 반드시 포함하라
   (`target_hit=N miss=M p95_sec=X max_sec=Y worst_angle=Z`).
5. **역방향 RED 를 불변식 기준으로 다시 잡아라.** wrap 을 제거한 사본
   (하단 이탈=라운드 종료)에서 RED, 그리고 노드 히트 반경을 0으로 만든
   사본에서 RED 가 나와야 한다. 판정식이 아니라 불변식을 건드려야 RED 다.
6. 원장 문구를 실측에 맞게 고쳐라. 보장하지 않는 것을 보장한다고 쓰지 마라.

## 결과가 나쁘면

패들 없는 레그에서 근수직 발사가 상한 내에 노드를 못 맞히면, 그것이
**정상적인 반증**이다. 숨기지 말고 그대로 보고하라. 그 경우 최소 |vx| 클램프가
필요하다는 뜻이고, **클램프 값은 사용자 확정 대상**이다(관제탑도 후보도
임의로 정하지 않는다). 사양 되돌리기(비행 예산·자동 회수·랜덤 노드 선택
부활)는 여전히 금지다.

## 유지할 것

- CI(`.github/workflows/godot-ci.yml`)·pre-push(`godot/tools/run_pre_push_checks.ps1`)
  각 1회 등재는 현행이 정확하다(알파벳 위치 1줄 삽입, 형제 누락 0건). 그대로 둬라.
- 씰 파일명·경로도 그대로 둬라.

## 참고

- 착지된 wrap 본체: `57d067438` (`tower_ascent_route_serve_runtime.gd`
  `_wrap_route_ball_from_bottom`)
- 최초 지시문: `docs/route_aim_wrap_vertical_stick_escape_seal_directive.md`
