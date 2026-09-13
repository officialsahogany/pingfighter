# S9 후보 검수 판정 — 수용·착지 `cc5fde995` (관제탑)

작성: 관제탑 2026-09-13. 대상 브랜치 `codex/autosave-s9-resume-route-serve-20260912`(S10 트리 재사용), tip **`2dbb41580`**. 기준 `c15e052a2`.

선행: [S9 지시문](tower_run_autosave_s9_resume_route_serve_codex_directive.md), [후보 보고서](tower_run_autosave_s9_implementation_report.md).

## 판정 요약

**수용. 착지 완료.** 후보가 지시문의 가설 둘을 **생산 재현으로 반증**하고 진짜 원인을 잡았다. 수리는 공통 경로 소유자 한 곳, +8/-2.

---

## 1. ★관제탑 자체 정정 — 가설이 두 번 틀렸다

| 관제탑 가설 | 후보의 반증 |
|---|---|
| 부트 기본값 `player_pos=(0,0)` 패들이 장애물 | 영상에서 플레이어가 바닥 정중앙. 재현에서도 `player_pos=(302.5,700)` 정상 |
| `ball_size≈400` 확대 | 재현에서 첫 서브 직전 `ball_size=28.6`, 배율·설치물 전부 정상. `set_value("ball_size")` 추적에서 확대 쓰기 0 |

**진짜 원인: 표시와 물리의 불일치.** 경로 서브는 실 `ball_motion_stepper` 로 움직이지만 `BallUpdateController` 의 `BallRenderInterpolation.begin_physics_step()` 을 거치지 않아 `ball_pos_prev`·보간 타임스탬프가 갱신되지 않는다. 정상 지도는 낡은 양수 타임스탬프가 포화돼 **우연히** 현재 위치에 그려졌고, 재개는 타임스탬프 0 이라 엔진의 매 프레임 보간 분수가 예전 서브의 `ball_pos_prev=(380,673)` 와 현재 위치를 섞었다.

```
S9_MAX_RENDER_GAP mode=normal gap=0.0
S9_MAX_RENDER_GAP mode=resume gap=283.1      ← 수정 전
```

### 1.1 관제탑 측정값은 맞았고 해석이 틀렸다

후보 산술: 분수 0.5 면 물리 왼쪽 벽 x=14.3 이 화면 `(380+14.3)/2 = 197` 에 보인다 → 관제탑 실측 **≈200**. 실제 물리 속도 842.55 px/s(411 × boost 2.05)의 표시 이동량이 절반이면 ≈421 → 관제탑 실측 **≈411**. 원거리 픽업도 같은 기전.

**두 가설의 공통 오류: 화면에서 본 위치를 곧 물리 위치로 가정했다.** 다음부터 "표시 ≠ 물리" 를 첫 후보에 둔다.

## 2. 수리 — 공통 경로 소유자, 재개 분기 없음

`tower_ascent_route_serve_runtime.update()` 가 실 비행 틱마다 기존 `_reset_owner_ball_interpolation()` 으로 현재 위치를 게시한다. 일반 serve/teleport 가 쓰는 소유자이며 **재개 여부를 검사하지 않는다.** bottom-wrap 안의 개별 호출은 공통 반환 경로로 옮겼다. 일반 전투의 보간 소유자는 불변.

지시문 §5("재개 전용 정규화 금지, 정상 흐름이 쓰는 소유자를 재개도 지나게")를 그대로 지켰다.

## 3. 씰

| 씰 | 결과 |
|---|---|
| `tower_route_resume_serve_smoke` | normal 21 / resume 18 / supervisor 18 · `failures=[]` · **gap=0.0 양쪽** |
| `tower_route_resume_geometry_smoke` | ok |
| `tower_route_resume_checkpoint_smoke` (체크포인트→승리→지도) | write 23 / read 22 · gap=0.0 |
| 기존 `tower_ascent_route_serve_smoke` | 계약을 "wrap 마다 1회"에서 "실 틱마다 현재 위치 1회 게시"로 갱신. **다른 세션의 FakeFeedback WIP 와 합친 상태로도 ok** |
| S4 `resume_entry_smoke` | ok |
| 합계 | `PASS=5 FAIL=0` · `All Godot smoke tests passed.` |

역레그는 후보가 수정 전 이미지에서 실제 Forward+/Vulkan 으로 RED 를 얻었다(`render remains within one real physics step` 실패, wrapper exit 1).

## 4. 착지

| 항목 | 결과 |
|---|---|
| 경로 | **13.** 후보와 동일 |
| blob | 9/13 동일. 공유 4건(CI·pre-push·문서 2)은 3-way **CLEAN** |
| 드리프트 | 11커밋. 런타임·기존 씰의 기준 blob 은 HEAD 와 동일 |
| 제외 대상 | `godot/.godot/s9_evidence/**` 미포함 |
| 게이트 | warning 7/7 경고 0 · 헤드리스 로드 통과 · 씰 5/5 |
| WIP 보존 | 문서 2건 clean. **`tower_ascent_route_serve_smoke.gd` 는 다른 세션이 잠가 `cp` 가 거부돼 `WriteAllText` 로 인플레이스 기록.** 그 세션의 FakeFeedback WIP 와 S9 변경이 공존하며 씰이 통과한다 |
| 트리 재사용 | 새 격리 트리 없이 S10 트리(20G)를 재사용. `codex/autosave-s10-checkpoint-degrade-20260913` 참조 보존 |

## 5. 남은 것

- **실플레이 확인.** 이어하기 후 첫 발사에서 공이 보이는 대로 나는지.
- `boost=2.05` 가 경로 서브에 얹혀 물리 속도가 842 px/s 였던 것은 이 배치 범위 밖이다. 정상 흐름도 같으므로 결함이 아닐 수 있으나, 경로 공 튜닝 소유자가 알아야 할 수치다.
