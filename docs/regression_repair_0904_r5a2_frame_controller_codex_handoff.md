# 지시문 R5-A2 — 프레임 컨트롤러 분해 3-way 재구축 (13대상)

- 발행: 관제탑 2026-09-04. 기준 HEAD `b706e3db4` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a2_<HEAD7>` (브랜치 `codex/r5a2-frame-controller-20260904`).
- 금지: 본 트리 편집·통합·**푸시**. 사용자 실창·에디터 종료 금지.
- **격리 브랜치에는 커밋하라.**

## ★선행 후보는 소실됐다. 처음부터 다시 한다

R5-A 통합 배치에서 이 3-way 를 이미 한 번 풀었다(충돌 15건). 판정은 반송이었고,
그 뒤 격리 워크트리가 **커밋 없이 삭제되어 결과가 사라졌다.**
그래서 이번에는 **반드시 커밋하라.** 반송돼도 커밋본은 남아야 한다.

## 확정 진단

오너 모듈 13종은 전부 tracked·HEAD 에 있다. 그런데
`godot/scripts/core/battle_scene_frame_controller.gd` 가 아직 **1,298줄 모놀리스**라
그중 어느 것도 조립하지 않는다. 13개 씰이 전부 같은 모양으로 실패한다.

```
frame_source.contains("<Owner>.new()")
```

**형제 군과 다른 점이 하나 있다.** 이 파일은 본 트리 워크트리에도 없다.
HEAD 와 바이트 동일하다. 그래서 이 13건은 N-FAIL 이다(다른 군은 N-PASS).

## 재료 — 관제탑이 실재를 확인했다

| 출처 | 줄 수 | 확인 |
|---|---|---|
| 공통조상 | `a5e1c4edd91c2f0ebe0d30ea6ec7b64ec735f7db` | merge-base |
| 보존 분해본 | `f86896206:godot/scripts/core/battle_scene_frame_controller.gd` | **499줄, 실재 확인** |
| 동일 사본 | `D:/main/bosspong_web_demo/godot/.../battle_scene_frame_controller.gd` | **499줄, 동일** |
| 현행 모놀리스 | `HEAD:...` | **1,298줄** |

## ★평문 checkout 은 금지다 — 조용히 되돌아가는 4커밋

499줄 판을 그대로 얹으면 9/1~9/2 착지분이 사라진다.

```
8a5408557  Z2R detached-FX cleanup
a67651f1f  feedback16 D HUD
22725d90a  batch C prewarm / draw.frame.intro_lookup
80bdc7bbc  first-draw cache seal 계열
```

**실 git object 3-way 로 병합하라.** 분해 소유권을 취하되 위 4커밋의 동작을 보존한다.

## 동반 착지 — 없으면 HEAD 가 파스 실패한다

```
godot/scripts/core/battle_modal_pause_runtime_state.gd       [미추적]
godot/scripts/core/battle_modal_pause_runtime_state.gd.uid   [미추적]
```

분해된 컨트롤러가 이것을 `preload` 한다. 컨트롤러만 착지하면 **HEAD 파스가 깨진다.**
반드시 같은 커밋에 넣어라.

## ★판정 기준을 바꾼다 — "커밋별 grep 손실 0" 은 폐기한다

선행 시도에서 관제탑이 요구한 "도입 line 이 exact 생존" 기준은 **분해 리팩터에 부적합했다.**
`80bdc7bbc` 의 63줄 중 34줄만 남았는데, 나머지 29줄은 소실이 아니라 **오너로 이동·개명**된 것이었다.
줄 단위 생존은 이 작업에서 아무것도 증명하지 못한다.

대신 **기능 보존**을 증명하라. 4커밋 각각에 대해 다음을 낸다.

1. 그 커밋이 도입한 동작을 검증하는 **기존 씰의 이름**과 후보에서의 PASS 결과.
2. 씰이 없으면 그 동작이 어느 오너의 어느 함수로 옮겨갔는지 **파일:행**으로 지목.
3. 어느 쪽도 불가능한 항목만 "손실 후보"로 보고하라. 그 목록이 관제탑의 판정 대상이다.

## 요구

1. 격리 트리를 만들고 실 git object 3-way 로 분해본을 재구축하라. 충돌 해소 내역을 요약하라.
2. **대상 13종 전/후 표.** 13/13 이 목표다.
3. **형제 회귀.** `battle_scene_*`·`battle_*_coordinator_*`·`battle_*_presenter_*` 접두 전수와
   물리/모달/컷인 경로 스모크. 신규 RED 0 을 표로. 선행 시도에서 기존 GREEN 10/10 이
   재통과했으니 그 이상을 유지해야 한다.
4. 4커밋 기능 보존표(위 3항 형식).
5. `battle_modal_pause_runtime_state.gd` 와 `.uid` 가 같은 커밋에 있는지 확인하고,
   그것 없이 컨트롤러만 있는 상태가 파스 실패임을 **반증 레그로 보여라.**
6. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 352 불변.
7. **격리 브랜치에 커밋하고 tip 을 보고하라.**

## 수용 기준

- 13/13 GREEN, 형제 신규 RED 0.
- 4커밋 기능 보존표. "손실 후보"는 목록으로만 내고 임의로 되살리지 마라.
- 모달 상태 파일 동반 확인 + 부재 시 파스 실패 반증.
- 3-way 충돌 해소 내역.

## 보고 형식

3-way 내역 / 13종 전후 표 / 형제 회귀 표 / 4커밋 기능 보존표 / 파스 반증 / 후보 tip.
