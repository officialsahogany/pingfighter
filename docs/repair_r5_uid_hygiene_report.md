# 수리 R5 — 스크립트 `.uid` 위생 감사 및 격리 검증

## 범위와 스냅샷

- 감사 입력: `D:/main/bosspong`
- 감사 HEAD: `0455ad7bffcda4e708f75db7c7ba228b43407882`
- 후보 브랜치: `codex/repair-r5-uid-hygiene-20260905`
- 본 트리는 감사 입력으로만 읽었다. 스크립트, 결과, UID 적용 및 검증은 격리
  워크트리에서만 수행했다.
- 인계 시점의 미추적 UID 694개는 감사 중 WIP가 전진해 703개가 되었다. 아래
  스냅샷은 `audit_summary.json`의 HEAD와 시각으로 고정한다.

## 감사 결과

| 구분 | 건수 | 처리 |
|---|---:|---|
| A: HEAD 추적 스크립트 + 미추적 UID | 401 | 유효 400개 적용, 0바이트 1개 격리 editor 재생성 후 적용 |
| B: 미추적 스크립트 + 미추적 UID | 297 | 타 WIP이므로 적용하지 않음 |
| C: 중복 UID 그룹 | 33 | 메타데이터 82개, 파일 쌍 89개; 재생성은 관제탑 담당 |
| D: 스크립트 없는 고아 UID | 4 | 적용하지 않음 |
| HEAD에는 추적됐지만 인덱스 삭제 후 재출현한 UID | 1 | 사용자 WIP 보호를 위해 A에서 제외 |

A + B + D + 인덱스 삭제 재출현 = 703이며, C는 이 집합과 겹칠 수 있으므로
합계에 다시 더하지 않는다.

0바이트였던
`godot/tests/feedback19_ca_result_display_smoke.gd.uid`는 그대로 커밋하지 않았다.
UID 적용 전 격리 editor seed가 생성한 유효 값 `uid://cffmx0yq8r8c3`를 별도
1경로 manifest로 적용했다. 최종 적용 UID는 401개다.

## 결과 파일

- 정확 적용 경로 400개:
  `docs/repair_r5_uid_hygiene/a_tracked_script_untracked_uid_paths.txt`
- 재생성 적용 경로 1개:
  `docs/repair_r5_uid_hygiene/regenerated_invalid_uid_paths.txt`
- 0바이트 재생성 필요:
  `docs/repair_r5_uid_hygiene/a_invalid_uid_requires_regeneration.tsv`
- B 보호 목록:
  `docs/repair_r5_uid_hygiene/b_untracked_script_and_uid.tsv`
- C 전체 판정 표:
  `docs/repair_r5_uid_hygiene/c_duplicate_uid_decisions.tsv`
- D 고아 목록:
  `docs/repair_r5_uid_hygiene/d_orphan_uid_sidecars.tsv`
- 인덱스 삭제 재출현 보호 목록:
  `docs/repair_r5_uid_hygiene/excluded_head_tracked_uid_index_deleted.tsv`
- 기계 판독 요약: `docs/repair_r5_uid_hygiene/audit_summary.json`

중복 판정 표는 UID, KEEP/REGENERATE, 메타데이터 경로, 리소스 경로,
`.uid`/`.import` 종류, HEAD 추적 여부, 정확한 `res://` 경로 참조 수,
Git 최초 추가 또는 파일 생성 시각, 수정 시각, keeper와 판정 근거를 모두 담는다.
판정 우선순위는 다음과 같다.

1. HEAD 추적 메타데이터
2. 더 많은 정확한 `res://` 리소스 경로 참조
3. 더 오래된 최초 추가/생성 근거
4. 경로 사전순 결정론적 동률 해소

## 스크립트 안전 계약

`godot/tools/audit_script_uids.ps1`은 기본 실행에서 콘솔만 출력한다.
`-OutputDirectory`는 `-Apply`와 함께 사용해야 하며, `.godot` 아래 출력은
거부한다. 검색도 `.godot`을 제외한다.

```powershell
# 읽기 전용
./godot/tools/audit_script_uids.ps1 -RepoRoot D:/main/bosspong

# 결과 파일 쓰기
./godot/tools/audit_script_uids.ps1 `
  -RepoRoot D:/main/bosspong `
  -Apply `
  -OutputDirectory D:/some/isolated/output
```

`godot/tools/apply_script_uid_manifest.ps1`도 기본은 dry-run이다. 절대 경로,
와일드카드, 디렉터리, `.godot`, UID가 아닌 경로, HEAD 미추적 원본 스크립트,
잘못된 UID 내용을 거부한다. `-Apply`에서는 manifest의 정확한 경로만 최대
64개씩 `git add -- <exact paths>`에 넘긴다.

실제 적용 터미널:

```text
DRY_RUN_OK paths=400 copy=400 stage=400 already_tracked=0 writes=0
APPLY_OK paths=400 copied=400 newly_staged=400 already_tracked=0
DRY_RUN_OK paths=1 copy=1 stage=1 already_tracked=0 writes=0
APPLY_OK paths=1 copied=1 newly_staged=1 already_tracked=0
```

manifest와 staged 집합은 `MANIFEST=400 STAGED=400 MISSING=0 EXTRA=0`,
중복 판정 파일과 교집합은 0, 400개 경로의 Git filter는 모두
`unspecified`였다.

합성 저장소 self-test 터미널:

```text
UID_HYGIENE_SELFTEST_OK read_only=true counts=true duplicate_decision=true exact_stage=true wildcard_red=true
FIXTURE_REMAINS=0
```

## 격리 import/headless 비교

| 검증 트리 | 커밋 | 시점 | UID diff | `.import` diff | 판정 |
|---|---|---|---:|---:|---|
| pre | `2b4f0b455` | seed 전 | 0 | 0 | clean 출발 |
| pre | `2b4f0b455` | windowed editor seed 후 | 401 | 1,899 | UID 적용 전 RED; LFS 미수화 자산은 `valid=false` 기준선 RED |
| post | `9f76b0fbd` | seed 전, `godot/**` LFS pull 후 | 0 | 0 | clean 출발 |
| post | `9f76b0fbd` | windowed editor seed 후 | 0 | 0 | UID/import diff 0 |
| post | `9f76b0fbd` | headless 종료 후 | 0 | 0 | UID/import diff 0 |

pre의 1,899개 `.import` 변화는 UID 변화가 아니라 미수화 LFS 원본 때문에
`path`/`dest_files`가 제거되고 `valid=false`로 바뀐 환경 기준선이다. post에서는
먼저 `git lfs pull --include=godot/**`를 완료해 이 혼선을 제거했다.

post의 첫 windowed editor seed는 Windows access violation
`-1073741819`로 종료됐지만 종료 직후 UID/import diff는 0이었다. 이어진 headless
엔진은 exit 0 및 실제 정상 종료 마커까지 도달했다.

```text
[ApplicationQuitCoordinator] graceful headless shutdown complete
POST_AFTER_HEADLESS_TOTAL=0 UID_DIFF=0 IMPORT_DIFF=0
```

다만 첫 editor crash로 `.godot`의 일부 font/texture import 산출물이 없어서 기존
`run_headless_load_check.ps1` 최종 판정은 다음 환경 RED였다.

```text
Godot headless load check emitted an error despite exit code 0
```

두 번째 windowed seed는 기존 중복 경고
`skill_cutin1.wav` ↔ `power_smash.wav` 뒤 editor가 idle 상태에 머물렀다. 이번
검증에서 시작한 PID만 Ctrl+C로 종료했고 잔존 PID 0, UID/import diff 0을 다시
확인했다. 따라서 UID/import 트리 위생은 GREEN이지만 전체 headless load gate는
font/texture 캐시 환경 RED로 분리한다.

## 적용 후 읽기 전용 재감사

최종 UID 커밋 `9f76b0fbd3a28f943b284c82806be156a86be9a5`에서 같은 감사기를
출력 옵션 없이 다시 실행했다.

```text
AUDIT_SCRIPT_UIDS head=9f76b0fbd3a28f943b284c82806be156a86be9a5
COUNTS A=0 A_APPLY=0 A_INVALID=0 B=0 C_GROUPS=1 C_FILES=2 C_PAIRS=1 D=0 HEAD_UID_INDEX_DELETED=0
READ_ONLY_OK no_files_written=true
```

남은 C 1그룹은 새로 적용한 401개 스크립트 UID가 아니라 감사 전부터 있던
`uid://dgd5tlnebl7av`의
`assets/sounds/power_smash.wav.import` ↔
`assets/sounds/skill_cutin1.wav.import` 중복이다. 적용 경로 401개와 중복 판정 표의
행 교집합은 0이다.

## 관제탑 적용 경계

- 이 브랜치를 본 트리에 직접 통합하거나 push하지 않았다.
- B, D, 인덱스 삭제 재출현 항목은 건드리지 않았다.
- C의 REGENERATE 항목은 커밋하지 않았다. 전체 판정 표를 기준으로 관제탑이
  editor 포커스 재임포트 경로에서 재생성한다.
- `.godot` 산출물은 어떤 커밋에도 포함하지 않았다.
