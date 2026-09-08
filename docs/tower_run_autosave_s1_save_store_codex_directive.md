# 지시문 S1 — 런 저장 소유자 신설 (디스크 I/O 전용, Codex)

발행: 관제탑 2026-09-09. 기준 HEAD `a4b89184b`, 브랜치 `feature/refactor-ui`. S0a 착지(`1e6c6435f`) 이후다.

선행 문서: [설계 rev2](tower_run_autosave_resume_design_rev2.md), [S0a 판정](tower_run_autosave_s0a_review_verdict.md), [선행 조사 보고서](tower_run_autosave_resume_prereq_audit_report.md), [Codex 설계 리뷰](tower_run_autosave_resume_codex_review_report.md).

## ★S0b 를 건너뛰고 S1 을 먼저 하는 이유

rev2 §3 은 S0b(퍽 캡처 대칭)를 S1 앞에 뒀다. **관제탑이 순서를 바꾼다.**

착지 후 관제탑이 확인한 사실이다. `_restore_reentry_progress`(`tower_ascent_flow_map_progress.gd:287`)는 `_build_state` 를 Flow 필드로 왕복시킬 뿐 **소유자에게 설치하지 않는다.** `_restore_runtime_perk_build_state` 를 부르지 않는다. 설치는 `restore_snapshot` 에서만 일어나고, 그 함수는 **아직 생산 호출자가 0** 이다.

따라서 퍽 캡처 결함은 **지금 플레이어를 물지 않는 잠복 결함**이다. 그리고 그 결함의 올바른 수리 지점은 보상 세션 소유자냐 명시적 registry 전달이냐로 갈리는데, 그 갈림은 **사용자 결정 1(전투 중 종료 정책)과 W1 해법이 정해져야** 닫힌다.

**S1 은 그 결정과 완전히 무관하다.** 순수 신규 모듈이고 기존 파일 수정이 거의 없다. 먼저 한다.

## 규율

- 격리 브랜치 `codex/autosave-s1-save-store-20260909`. **본 트리 편집·통합·푸시 금지.** 반송이어도 브랜치에는 커밋하라.
- 레인 가드 준수. 표준 래퍼, 고유 로그. 사용자 게임·에디터를 종료시키지 마라.

## ★범위 — 디스크 I/O 소유자까지다

**만드는 것:** 저장소 모듈, 봉투 포맷, codec, 백업·tombstone, 그 씰.

**만들지 않는 것.** 하나라도 손대면 반송이다.

- 저장 트리거(어디서 언제 저장할지). S2 다.
- 재개 진입, 메뉴 분기, bootstrap 표식. S3 다.
- 승리·보상 세션 저널, ROUTE_AIM 경계 승격. S4 다.
- 전투 중 종료 정책, 새 여정 UI, 전시 플래그. 사용자 결정 대기.
- `export_snapshot()` 의 `stable_boundary` 목록. **그대로 둬라.**
- 퍽 캡처 대칭(S0b). 이 배치에서 고치지 마라.

이 배치가 끝나도 게임 동작은 **아무것도 바뀌지 않는다.** 생산 호출자가 없는 모듈 하나가 늘 뿐이다. 그것이 의도다.

---

## 1. 저장소 모듈

`godot/scripts/tower_ascent/tower_ascent_run_save_store.gd` (RefCounted). 경로 `user://tower_run_save.cfg`.

`gameplay_core_module_catalog.gd` 에 등록하고, 아키텍처 문서와 모듈 원장에 소유권을 기록하라.

### 1.1 봉투

| 섹션 | 내용 | 형식 |
|---|---|---|
| `[meta]` | `disk_format_version`, `snapshot_schema_version`, `codec_version`, `engine_version`, `run_id`, `generation`(단조 증가), `payload_sha256`, 저장 시각(진단용) | **평문** |
| `[session]` | `GameSelectionState` 화이트리스트: 캐릭터 id·런타임 캐릭터 id·캐릭터 이름·리그·스테이지·보스 변형·`stage1_boss_variant_explicit`·`tower_map_seed`·seed available | **평문** |
| `[run]` | `export_persistable_snapshot()` 결과 전체 | `var_to_bytes` → **base64 문자열 1개** |

`[meta]`·`[session]` 을 평문으로 두는 이유는 페이로드가 깨져도 사람이 어떤 런인지 진단할 수 있게 하기 위함이다.

**`session` 화이트리스트는 관제탑이 확정하지 않는다.** 위는 1차 목록이다. `game_selection_state.gd` 의 필드를 전수해서 재개에 필요한 것과 소비형 플래그(프롤로그·시작 카드·온라인 pending·`skip_battle_logo_once`)를 구분한 표를 내고, 소비형은 **저장하지 않는다.** 근거를 보고하라.

### 1.2 codec

- 쓰기: `var_to_bytes(snapshot)` → `Marshalls.raw_to_base64`.
- 읽기: base64 → **`bytes_to_var_with_objects` 를 쓰지 마라.** Object·Resource 역직렬화를 절대 허용하지 않는다. 허용하는 API 를 쓰면 반송이다.
- 이 선택의 근거는 선행 리뷰 실측이다. 텍스트 ConfigFile 은 실수 정밀도를 잃고(`enraged_roll` 18개 변화), 기본 JSON 은 typed Array·`PackedStringArray`·`Vector2`·64비트 정수를 잃는다. base64 바이너리만 전체 byte equality 를 만족했다.
- 페이로드 크기·깊이 상한을 두고, 초과는 거절하라. 값은 §4 실측으로 정하라.

### 1.3 쓰기 — 원자성

**`plaza_save_store.gd:98` 의 `save()` 를 그대로 베끼지 마라.** 그것은 주 파일을 먼저 쓰고 나중에 백업을 쓴다. 이 배치는 더 엄격해야 한다.

1. 같은 디렉터리의 **고유 임시 파일**에 다음 세대를 완전히 쓴다.
2. flush·close 한다.
3. **다시 읽어 검증**한다(checksum·파싱·필수 필드).
4. 검증을 통과하면 기존 주 파일을 `.last_good` 로 회전하고, 임시 파일을 주 파일로 rename 한다.
5. **검증된 전체 세대만** `.last_good` 가 된다. 손상된 주 파일을 백업 위에 복사하는 경로가 있으면 안 된다.
6. 주 파일을 먼저 지워 빈 창을 만들지 마라.

`generation` 은 **디스크 commit 성공 시에만** 전진한다. 실패는 로그와 상태로 구분하고(디스크 가득참·권한·잠금·rename 실패), 메모리 dirty 를 유지해 재시도 가능하게 하라. 실패한 기록을 저장 완료로 표시하지 마라.

### 1.4 읽기 — 폴백 사슬

주 파일 읽기 → BOM 제거 → 파싱 파손 감지 → 타입·checksum·호환·의미 검증 → 실패 시 같은 검증을 통과하는 `.last_good` → 둘 다 불가하면 격리하고 사유를 로그한 뒤 "저장 없음" 을 반환한다.

BOM 제거와 파싱 파손 감지는 `plaza_save_store.gd:577` `_load_config_file` 과 `:660` `_has_obvious_config_parse_break` 패턴을 재사용하라(GRT-001).

**부분 session 과 다른 파일의 run 을 조합하지 마라.**

### 1.5 버전

`snapshot_schema_version` 정본은 `tower_ascent_run_state.gd` 의 정책이다. 현재 **v11**, v10 마이그레이션 수용이다. 지도 생성기 allowlist 는 `restore_snapshot` 의 것을 정본으로 쓴다.

미래 버전과 지원하지 않는 구버전은 **격리**한다. `engine_version`·`codec_version` 불일치도 **크래시가 아니라 거절**이다. 명시적 migration 이 없는 상태를 생성기로 억지 재구성하지 마라.

### 1.6 tombstone

`delete(run_id)` API 를 제공하라. 주 파일·`.last_good`·메모리 상태가 **같은 폐기를 관찰**해야 한다. 주 파일만 지우면 백업으로 부활한다.

**이 배치는 API 만 만든다.** 어디서 호출할지(정산 확인·새 여정·F10)는 S2·S5 다.

### 1.7 격리

`set_save_path(path)` 를 제공하라. 씰은 **반드시** 이것으로 자기 경로를 지정하고, 부팅 시 그 경로가 실사용 `user://` 와 다름을 assertion 하라.

2026-09-08 에 씰이 실사용 기록 파일에 써서 일시 손상과 파싱 RED 를 낸 사고가 있었다. 래퍼에는 `user-data-dir` 전달 인자가 **없다.** 미검증 옵션을 가정하지 마라.

---

## 2. 씰

**공허 GREEN 금지.** 단언 수와 실패 배열, 실제 종료 코드를 내라. 각 항목에 역레그를 붙여라.

| 씰 | 양성 | 역레그 |
|---|---|---|
| 4경계 왕복 | 실제 `export_persistable_snapshot()` 으로 NODE_MODAL·MAP_TRANSITION·미해결 이벤트 COMBAT·RUN_SETTLEMENT 를 쓰고 **다시 읽어** 원본과 대조 | 메모리 Dictionary 재사용 금지. 디스크에서 읽은 값이어야 한다 |
| 타입 충실도 | `Array[Dictionary]`·`PackedStringArray`·`Vector2`(`selector_position`)·64비트 정수·실수가 왕복에서 **비트 동일** | 텍스트 ConfigFile 로 바꾸면 실수가 변해 RED. JSON 으로 바꾸면 타입이 죽어 RED |
| Object 거부 | Object 를 품은 페이로드를 만들어 읽기가 **거절**하는지 | `allow_objects` 를 켜면 통과해버리는 것을 보여라 |
| 원자적 쓰기 | 임시 쓰기 도중·검증 전·rename 전 각 지점에서 중단시켜도 **항상 완전한 세대 하나**가 남는다 | 최신 주 파일이 옛 백업으로 덮이면 RED |
| 손상 폴백 | BOM, 절단, 문법 오류, checksum 불일치 뒤 유효한 `.last_good` 복구 | 주 파일만/백업만/둘 다 손상, 문법은 맞지만 필수 필드 없음. **손상본이 백업이 되면 RED** |
| 버전 | v11 왕복, v10 수용, 미래 버전·codec/engine 불일치 **거절** | 거절이 크래시면 RED. 조용히 통과하면 RED |
| tombstone | 폐기 후 주 파일·백업 어느 쪽으로도 재개 불가 | 주 파일만 지우고 백업으로 부활하면 RED |
| generation | 저장 실패 시 전진하지 않고, 성공 시에만 +1 | 실패를 성공으로 표시하면 RED |
| 격리 | 부팅 시 경로 assertion, 테스트 밖 sentinel 불변 | 한 store 의 경로 주입을 일부러 빼서 실패하는지 |

## 3. 표준 게이트

1. focused 스모크. 래퍼 exit 과 terminal 줄을 인용하라.
2. `godot/` 에서 `./tools/run_headless_load_check.ps1`.
3. `.gd` 편집 후 `./tools/run_warning_scan.ps1 -Paths <접촉 파일>`.
4. `git diff --check`.
5. 신규 씰을 CI/pre-push 양쪽에 등록하고 `tools/verify_focused_smoke_inventory.ps1` 로 락스텝 확인.

비가시 로직이므로 Vulkan 캡처는 요구하지 않는다.

## 4. 실측 요구

**런 종반 스냅샷 크기를 재라.** 선행 리뷰의 약 57KB 는 **초반 런 표본**이며 상한이 아니다. 이력 배열이 런 진행에 따라 단조 증가하고 ConfigFile 은 부분 쓰기가 없어 매 commit 마다 전체를 다시 쓴다.

- 이력이 충분히 쌓인 스냅샷의 인코딩 크기와 저장 1회 ms 를 내라.
- 초반 대비 증가율을 표로 내라.
- 이 수치가 §1.2 의 상한과 S2 의 동기·비동기 판단 근거가 된다.
- 공유 CPU 진단이면 `performance_accepted=false` 를 명시하라. 성능 수용으로 승격하지 마라.

## 5. 보고

1. 봉투·codec 결정과 실제 파일 예시(페이로드는 잘라서).
2. `[session]` 화이트리스트 표와 소비형 플래그 제외 근거.
3. 씰 표(양성·역레그 각각의 실제 줄).
4. §4 실측 표.
5. 선재 RED 는 기준 HEAD 재현으로 분리. 신규 회귀 0 을 표로.
6. 브랜치 tip 과 접촉 경로 전체.
7. **범위 밖으로 판단해 하지 않은 것.** 특히 트리거·재개·저널을 건드리지 않았음을 명시하라.
