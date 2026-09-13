# S11 R2 — §6.2 supervisor 마커 경로 수리

**GREEN: 본 트리 표준 래퍼 OFF 169.960초 / ON 286.884초, 모두 exit 0.**

제품 코드는 수정하지 않았다. `tower_ascent_settlement_no_resume_smoke.gd`의
마커 기준을 부모 `OS.get_user_data_dir().get_base_dir()`에서
`OS.get_data_dir()`로 바꿨다. 자식 `PrivateProject`가 설정하는 custom user dir은
Windows에서 `%APPDATA%/<token>/`이므로 supervisor의 프로젝트 설정과 무관하게
같은 `kill_ready.cfg`를 찾는다. PID 대조·실제 kill·300초 래퍼 제한은 그대로다.

브랜치는 `codex/autosave-s11-settlement-no-resume-20260914`, parent는
`32a315da47f164305f85c17cf206d110238520cd`다. 기존 E: 트리를 재사용했고,
본 트리 소스 편집·통합·푸시는 하지 않았다.

## 본 트리 표준 래퍼 검증

실행 cwd 및 `ProjectPath`는 모두 **`D:/main/bosspong/godot`**이다.
`-Tests`만 격리 트리의 수정 파일을 직접 지정했다. 따라서 supervisor의
`res://`, autoload, `user://` 설정과 자식 사설 프로젝트의 원본은 본 트리다.
본 트리 테스트 파일 교체나 별도 검증 프로젝트로 우회하지 않았다.

```powershell
# cwd: D:/main/bosspong/godot; TOWER_ASCENT_EMBER_RULES=0 또는 1
./tools/run_smoke_tests.ps1 -ProjectPath D:/main/bosspong/godot `
  -Tests E:/codex_tmp/bosspong_autosave_s6_9c44dfecf/godot/tests/tower_ascent_settlement_no_resume_smoke.gd `
  -PerTestTimeoutSec 300
```

두 모드 각각 supervisor **51 단언/0 실패**, 자식 5종의 실제 handshake kill,
새 reader 각 11/0, 계약 30/0 및 `Smoke summary: PASS=1 FAIL=0 TOTAL=1`을
확인했다. 일반 정산 4종은 저장/이어하기 없음, 지연 worker 폴백은 직전 저장
잔존을 그대로 단언한다. 준비 시간을 포함한 외부 Stopwatch도 각각 300초 미만이다.
앞선 병렬 OFF 실행은 테스트 제한 300초·래퍼 0이었지만 준비 포함 326.463초였다.
이를 300초 미만 측정으로 계산하지 않고 단독 OFF 결과와 구분해 보존했다.

최종 소요·exit·terminal·마커 실제 경로는
[R2 결과](qa_evidence/autosave_s11_20260914/r2_results.json), 원시 로그·자식 로그·
마커·실행 스크립트는 [R2 원시 증거](qa_evidence/autosave_s11_20260914/r2_logs.zip)에 있다.
표준 래퍼의 `-AllowDuringPlay` 가드와 BelowNormal 확인을 유지했고,
실행 후 호출자 우선순위를 `finally`에서 복원했다. 사용자의 게임은 유지했다.

## 반증과 범위

본 트리에서 이전 경로식을 쓰는 별도 사본은 자식이 `durable_at_marker=true`,
진입 136.225ms, 실패 0의 마커를 남겨도 이를 감지하지 못했다. 마커는
`%APPDATA%/tower_s6_s11_defeat_55120_1785797/kill_ready.cfg`에 있고,
이전 식의 `Godot/app_userdata/<token>/kill_ready.cfg`는 없다.
reader 11/0·계약 30/0인데 supervisor 14개 단언 중
`writer force-killed at open handshake: kill_defeat`만 실패, 래퍼 exit 1이다.
이 반증 사본만 패배 1종·자식 한도 30초로 축소했다. 커밋된 씰은 원래
5종·자식 한도 120초를 유지한다. 처음의 10초 사본은 마커 생성 전에 기동을
끊었으므로 유효한 반증에서 제외하고 증거에 별도로 보존했다.

접촉 warning scan은 기존 캐시를 재사용하는 구문 검증 프로젝트에서 1/1 무경고,
래퍼 exit 0이다. `git diff --check`도 통과했다. 제품 load·S0a–S10·Vulkan은
제품 변경이 없는 이번 씰 수리에서 재실행하지 않고 판정문 §6.1을 인용한다.
본 트리 실행의 기존 에셋 및 ObjectDB 경고는 원시 로그에 보존했으며,
경고를 지우거나 분류기를 수정하여 통과시키지 않았다.

검증 전후 본 트리 씰 SHA-256은
`b91c8a2888c28d7886ed81c75c40dd23783e07eec754e1ce952c616378e95ffa`로 동일하다.
수정본 SHA-256은
`eaa372d6fba29520d62ba55c4bd40f225491571e5860725a079fa161f856103d`다.
제출 상태는 이 브랜치의 `review_pending`이다.
