# S11 후보 검수 판정 — 조건부 수용. 폐기를 유한 동기로 바꾼 뒤 착지 (관제탑)

작성: 관제탑 2026-09-14. 대상 브랜치 `codex/autosave-s11-settlement-no-resume-20260914`(S6 트리 재사용), tip **`8296e87bd`**. 기준 `4315a16bb`.

선행: [S11 지시문](tower_run_autosave_s11_settlement_no_resume_codex_directive.md), [S6 판정](tower_run_autosave_s6_review_verdict.md), [후보 보고서](tower_run_autosave_s11_implementation_report.md).

## 판정 요약

**구현은 수용한다.** 진입 폐기·경계 축소·옛 정산 저장 차단·기존 씰 4종의 명시적 반전을 전부 이행했고, 실창 8/8 GREEN 이다.

**착지는 한 가지를 바꾼 뒤다.** 후보가 정직하게 보고한 **"진입 다음 프레임 kill → 직전 경계 잔존"** 창은 **관제탑 지시문 §1.1 의 "비차단" 요구가 만든 것**이다. 그 요구를 철회하고 유한 동기로 바꾼다. §3 참조.

---

## 1. 이행 확인

| 요구 | 확인 |
|---|---|
| 폐기 시점 진입 | `begin_run_settlement` 에서 S6 의 `tower_ascent_run_end_discard` 로 요청. 확인은 S6 처럼 durable 대기 |
| 정산 진입 자동저장 제거 | 제거됨. `RUN_SETTLEMENT` 을 `stable_boundary`·복원 허용목록에서 제외(`snapshot_progress` -2/+1) |
| 옛 정산 저장 차단 | `resume_entry`·`main_menu_scene` 이 phase==RUN_SETTLEMENT 저장을 "끝난 런"으로 판정, 이어하기 미노출·폐기 |
| **기존 씰 반전 명시** | S6 "확인 전 보존"→"진입 시 폐기", S4 4경계→3경계, S0a 허용목록 -1, S3 정산 지점 3건 "저장 발행"→"폐기 발행". 보고서 §"명시적으로 뒤집은 기존 씰"에 각각 기록 |
| 승리 공통 | 패배·표준 클리어·진엔딩·descend 네 종류 모두 같은 경로 |
| 실창 | **8/8 GREEN.** 정산 표시 후 실제 kill → 재시작 메뉴에 새 여정만. 역레그 6회 래퍼 1 |
| 게이트 | warning·load 통과 |

## 2. RED 의 정확한 의미 — 후보 분석이 맞다

헤드리스 씰은 정산 **진입 직후 다음 process 프레임**에 kill 한다. 코디네이터가 요청을 메인에서 queue 하고 **다음 process pass 의 직렬 워커**가 영속화하므로, 그 사이 kill 은 직전 살아 있는 경계를 남긴다.

- 실창은 0.65초 진입 애니메이션 **뒤** kill 이라 GREEN. 두 결과는 모순이 아니라 **창의 폭**을 보여준다.
- 잔존하는 "직전 경계"는 보통 **S5 전투 체크포인트(마지막 득점)** 다. 즉 이 창을 뚫어도 얻는 것은 **마지막 랠리 재시도**이며, S5 가 명시한 한계와 같은 종류다. 완전한 패배 무르기는 아니다.
- 후보가 "무조건 '패배 무르기 불가'라고 주장하지 않는다"고 적은 것이 옳다.

## 3. ★반려 1건 — 관제탑 지시문 §1.1 철회

지시문에 관제탑이 이렇게 썼다.

> 진입 시 폐기는 화면을 막지 않는다. 코루틴으로 요청하고 화면은 즉시 연다.

**철회한다.** S6 가 폐기를 확인 버튼에 걸고 durable 을 기다린 이유가 "런이 끝났다는 사실이 디스크에 먼저 있어야 한다"였는데, 진입으로 당기면서 그 보장을 관제탑이 놓쳤다. S2 의 "비동기" 근거는 **매 득점·경계 저장의 프레임 비용**이었지, **런당 한 번**인 종료 폐기가 아니다.

### 3.1 요구

`begin_run_settlement` 에서 **폐기가 durable 해질 때까지 유한하게 기다린 뒤** 정산을 연다.

- 예산은 네가 정하되 근거를 적어라. 관제탑 기준선: **300ms**. tombstone 쓰기는 전체 스냅샷이 아니라 작다(S6 실측 참조). 정산 진입 애니메이션 0.65초 안에 흡수된다.
- 예산 초과 시 정산을 **열되** 확인은 S6 처럼 durable 을 기다린다(현행). 초과는 `TOWER_SETTLEMENT_DISCARD_SLOW budget_msec=… elapsed_msec=…` 로 로그.
- 대기는 `await` 로 프레임을 양보한다. 메인 스레드 `OS.delay_msec` 금지.
- **재개 경로(`RUN_SETTLEMENT` 옛 파일 차단)는 그대로.**

### 3.2 씰 갱신

| 씰 | 새 단언 |
|---|---|
| **진입 즉시 kill** | 정산 진입 함수가 **반환한 뒤** 다음 프레임 kill → 새 프로세스에 저장 없음, 이어하기 없음. **현재 RED 인 그 씰이 GREEN 이어야 한다** |
| 예산 초과 폴백 | 워커를 예산 이상 지연시키면 정산이 열리고 확인이 durable 을 기다린다. 이때 kill 은 직전 경계가 남을 수 있음을 **명시 단언**(창의 존재를 숨기지 않는다) |
| ~~화면 비차단~~ | **삭제.** "표시 지연 ≤ 예산" 으로 대체 |
| 실창 | 유지 |

## 4. 착지 절차

접촉 22경로(증거 PNG 포함, `.gitattributes` +4 LFS 필터). 재제출 tip 을 받으면 8축 검수 뒤 **같은 턴에** 착지한다. 공유 경로(CI·pre-push·문서 2·S1 store 씰·S3 fanout 씰)는 최근 착지들과 겹치므로 시험 3-way 를 먼저 잰다.

## 5. 재제출 요구

**§3 하나다.** 나머지는 관제탑이 확인했으니 재작업 불필요. §3 수정 뒤 진입-kill 씰·실창·접촉 게이트만 재실행하고 무관 레그는 인용해도 된다.

---

## 6. r1 `32a315da4` 검수·착지 `281f71d3b` (2026-09-14)

§3 이행 확인: `begin_run_settlement` 이 `discard_owner.wait_for_entry(source, entry_started_msec)` 를 300ms 예산으로 await 한 뒤 공개, 초과 시 공개하되 확인이 대기. 역레그 `no_budget`(부활 검출)·`blocking`(842ms·프레임 비양보 검출)·`no_wait`(확인 조기 종료 검출) 전부 의도한 RED. runtime 537/550.

착지: 58경로, 기준 == HEAD 라 blob 58/58 동일. LFS PNG 24장 실물. 본 트리 WIP 5건 보존(`main_menu_scene.gd` 에 다른 세션의 `character_select_change_pending` 과 S11 의 `run_ended` 2차 방어 공존).

### 6.1 착지 후 게이트

warning 8/8 · 헤드리스 로드 통과 · S6 폐기·S4 재개·S0a 검증기·S1 저장소·S8 구조 씰 **전부 ok**(S11 이 반전한 계약이 새 단언으로 통과). S3 팬아웃은 fb25 B 선재 41건.

### 6.2 ★S11 자체 씰 RED — 제품 아닌 하네스, 검증 환경 결합

`tower_ascent_settlement_no_resume_smoke` 가 래퍼 300초 타임아웃. 900초로 단독 재실행하니 **제품 단언은 전부 통과**했다.

```
S11_KILL_READY kind=defeat/standard_clear/true_ending/standard_descend  durable_at_marker=true  entry_usec=146k~165k
S11_FRESH_READ  save_found=false  failures=[]   (네 종류)
S11_LEGACY_MENU continue=false deleted=true
S11_CHECKS mode=contracts assertions=30 failures=[]
```

실패 7건은 전부 supervisor 의 **`writer force-killed at open handshake`** 와 그 파생(`fallback_defeat` 의 timeout 창 미재현)이다. 원인:

| 쪽 | 마커 경로 |
|---|---|
| 자식(사설 프로젝트, `custom_user_dir_name=token`) | `%APPDATA%/<token>/kill_ready.cfg` — **실재 확인** |
| supervisor(본 트리, `OS.get_user_data_dir().get_base_dir().path_join(token)`) | `%APPDATA%/Godot/app_userdata/<token>/kill_ready.cfg` — **부재** |

supervisor 가 마커를 영영 못 보고 각 kill 자식이 120초 예산을 다 쓴다(→ 300초 초과). 후보 환경에선 supervisor 자체가 사설 프로젝트(`codex_s11_validation_…/project`)에서 돌아 부모 경로가 우연히 일치했다. **검증 환경에서만 GREEN 인 씰**이며 [[reference-retained-hud-optin-top-mini-regression]] 계열이다.

**판정:** 제품 착지 유지. 씰은 소유자가 수리한다 — 마커 경로를 supervisor 의 user dir 이 아니라 **자식의 custom user dir**(`OS.get_data_dir().path_join(token)` 또는 `PrivateProject.create` 가 돌려주는 경로)에서 찾는다. **이 씰이 CI·pre-push 에 등재돼 있어 수리 전까지 CI 가 300초 타임아웃**이므로 우선 처리.

### 6.3 씰 수리 `41bcec7d8` → 착지 `234c75055` (2026-09-14)

한 줄 수정: `OS.get_user_data_dir().get_base_dir().path_join(token)` → **`OS.get_data_dir().path_join(token)`**. 제품 코드 무변경. 옛 경로 반증은 handshake kill 만 정확히 실패한다.

**관제탑 직접 검증(본 트리·표준 래퍼·기본 300초):** `S11_SUPERVISOR assertions=51 failures=[]`, kill 자식 `killed=true`, `All Godot smoke tests passed.`

**★남는 위험 — 예산에 딱 붙어 있다.** 후보 실측 OFF 170s / ON 287s, 관제탑 실측 래퍼 전체 320s(테스트 본체는 300s 미만). 자식 프로세스 11개(5경우 × kill/read + 계약)를 직렬로 띄우는 구조라 부하가 조금만 더 걸리면 CI 에서 흔들린다. 548/550·214/214 와 같은 모양이다. **씰 소유자 후속:** 경우를 나눠 별도 씰로 등재하거나 자식 수를 줄여 상한의 절반 안으로. 반려 사유는 아니다.

**S11 종결.** 자동저장 계열 S0a~S11 열두 배치 전부 착지.
