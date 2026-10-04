# 장착 기술 컷인 예열 후보 검증

- 기준: `0d2449a6f5b51c187cd20a5da5cc6123b5ddda63`
- 브랜치: `codex/cutin-equipped-prewarm-20261004`
- 격리 트리: `F:/codex_tmp/bosspong_cutin_equipped_20261004`
- 착지: 관제탑. 본 트리 편집·통합·푸시 없음.
- 검증 상태: 구현·집중 검증 완료. `review_pending` 후보이며 아래 선재 RED와 환경 제한을 포함해 관제탑이 착지를 판단한다.

## 구현 계약

`battle_skill_cutin_paths.gd`가 기술 ID와 페이지·대체 시트 대응의 정본이다.
호스트와 메뉴는 이 정본으로 장착 기술의 페이지 목록을 만든다. 드라이브와 기존
정지 그림은 유지한다. 페이지가 있는 기술의 단일 대체 시트는 진입 목록에서 제외한다.
기본 플레이어 리소스 목록의 대체 시트 중복도 제거하며 PSO 예열은 이미 적재된 페이지만 그린다.

`battle_skill_cutin_prewarm.gd`는 기본/저장/실제 장착 목록 선택과 해금 시 비동기 요청을
소유한다. 이어하기 17단계에서는 설치된 실제 저장 항목의 장착 스냅샷을 읽고,
19~20단계 복원 후에는 실제 구성으로 다시 확인한다. 전투 체크포인트의 장착 상태가
있으면 오래된 지도 경계 스냅샷보다 우선한다. 로딩 완료 표시는 장착 집합별이다.

세 해금 경로는 성공한 기술의 페이지를 즉시 요청한다. 공유 로더의 입장 제한과
교차 경로 소유권은 그대로 사용하며 동기 대체 로드는 허용하지 않는다.
로더의 교차 경로 대기 만료 결과에 `foreign_slot_wait` 단계를 추가해, 다른 요청을
기다리는 상태와 실제 자산 부재/실패를 구분한다. 없는 페이지가 다른 요청 때문에
영원히 대기하지 않고, 다른 요청의 소유권도 소비하지 않는 역방향 검사를 둔다.
미준비 발동은 컷인을 통째로 생략하고 기술별 경고를 한 번 낸다. 도중에 그림이
갑자기 나타나는 것을 막기 위해 해당 발동 끝까지 생략을 유지한다. 논리 시간·발동·
피해·종료 상태는 바꾸지 않으며 새 발동과 리셋에서 연출 생략 표시를 지운다.

## 4절 완료 조건 근거

| 항목 | 결과 | 근거 |
|---|---|---|
| 1. 스매셔 ReadSet 및 같은 트리 전후 읽기량 | GREEN | 2273.804 → 1943.675MiB, −330.129MiB(−14.519%). 미장착 3종 페이지·대체 시트 0건 |
| 2. 세린 기본 진입 팬텀킥 제외 | GREEN | 새 프로세스 1824.617MiB, 팬텀킥 페이지·대체 시트 0건 |
| 3. 실제 저장 → Entry → 복원 후 컷인 준비 | GREEN | 쓰기 31·읽기 28·감독 10단언. 실제 Store → Entry.install → 17단계 → GameAudio 준비 → Entry.prepare/장착 복원 → resume 활성화. 스매셔·세린 모두 첫 발동 전에 준비 |
| 4. 해금 세 경로 즉시 요청 및 다음 로딩 | GREEN | 직접 선택·레벨 부수 효과·교체 확정의 실제 소유자를 호출하고 즉시 요청과 다음 로딩 완료를 확인. 대기 중 교체·실패 선택의 무요청도 검사 |
| 5. 차가운 그리기 동기 로드 반증 | GREEN | getter 복원 RED에 더해 카운터를 분리한 실제 draw 경로의 동기 호출 삽입도 독립 RED, 래퍼 exit 1. 원본 SHA256 복원 후 135단언 GREEN, 래퍼 exit 0 |
| 6. 메뉴와 부팅 정본 목록 | GREEN | 새 장착 예열 스모크 135단언 통과, 기본/빈/타 캐릭터/중복 장착 및 최종 로딩 장벽 |
| 7. 집중/경고/로드/차이/목록/Vulkan | 집중 GREEN, B/C 기록 | 새 스모크 2개·경고 20개·로드·Vulkan 통과. 관련 회귀 20/22, 두 실패는 정확한 기준에서 동일 재현. 차이/CI 목록 최종 기록은 아래 참조 |
| 8. 예산 문서 및 소유 계약 | GREEN | `entry_loading_budget.md` 전후 실측과 `character_skill_perk_checklist.md` 소유 계약 |

측정은 각 1회, 같은 격리 트리·캐시, 새 사용자 데이터, 헤드리스 Stage 1,
챔피언, 대기 1초, `-ReadSet`이다. 세 회차 모두 래퍼 exit 0, 유효 회차,
엔진 오류 0, `UNBUDGETED`다. 모든 회차가 경합 상태여서 `quiet_cpu_seconds`
는 없다. 원시 CPU는 스매셔 32.672 → 79.125초이며 CPU 개선을 주장하지 않는다.
경합 없는 CPU 인과 측정은 C 환경 미확인으로 남긴다.

증거 루트는 `F:/codex_tmp/cutin_equipped_evidence_20261004`다.
`cutin_readset_comparison.json`과 예산 문서에 지정한 세 회차 폴더를 보존한다.
Vulkan 캡처는 `vulkan__72572_20261004074155297/`의 PNG/로그/JSON이며,
NVIDIA RTX 5070, Vulkan 1.4.325 Forward+, 1334×750, 12단언, exit 0,
심각 오류 0이다. 해금 성공 직후 첫 빙혼비격 발동의 실화면 이미지를 확인했다.

재현 가능한 실행 근거는 다음과 같다. 경로는 위 증거 루트 기준이다.

| 검사 | 폴더/파일 | 터미널 및 종료 |
|---|---|---|
| 실제 저장·해금·이어하기 | `smoke_resume_audio_48856_20261004074357235/wrapper.log` | PASS=1 FAIL=0 TOTAL=1, exit 0; 쓰기/읽기 자식 모두 exit 0 |
| getter 동기 로드 반증 | `smoke_sync_mutant_54260_20261004075118228/wrapper.log` | cold getter 실패, PASS=0 FAIL=1 TOTAL=1, exit 1; 이 최초 실행의 draw 실패는 누적 카운터이므로 독립 근거로 쓰지 않음 |
| 실제 draw 독립 반증 | `smoke_draw_sync_mutant_77452_20261004075442240/wrapper.log` | getter 뒤 카운터 초기화. 실제 draw에 동기 호출 삽입 시 cold draw 단언만 실패, PASS=0 FAIL=1 TOTAL=1, exit 1 |
| 최종 반증 복원 | `smoke_draw_sync_restored_35920_20261004075514677/wrapper.log` | 135단언, PASS=1 FAIL=0 TOTAL=1, exit 0 |
| 헤드리스 로드 | `load__61660_20261004074511424/wrapper.log` | Godot headless load check passed, exit 0 |
| 최종 경고 스캔 | `warning_final_independent_draw_65300_20261004075514681/wrapper.log` | touched/new 20개 스크립트, GDScript 경고 없음, exit 0 |
| 기존 관련 회귀 | `smoke_regression_52672_20261004074511422/wrapper.log` | PASS=20 FAIL=2 TOTAL=22, exit 1; 별도 기준 재현으로 분류 |
| 정확한 기준 RED 재현 | `smoke_baseline_gates_77616_20261004075644899/wrapper.log` | 수정 전 기준 코드, PASS=0 FAIL=4 TOTAL=4, exit 1 |

반증 전후 호스트 파일 SHA256은
`6FAE326B46F6D502EE55EFF10A62124517DBF9204DEE6AFE94C4D2D6C79A586E`로 같다.
실제 저장 읽기의 지도 아이콘 네 경로 부재는 기준 자산의 비치명 경고이며,
이어하기 활성화·컷인 준비 단언과 엔진 종료는 모두 통과했다.

격리 환경은 기준 LFS 원본과 원본·임포트 설정이 일치하는 기존 캐시로 준비했다.
본 트리에서 달라진 원본의 캐시는 기존 HEAD 검사 트리에서 일치 여부와 복사
전후 해시를 확인해 보충했다. 자산 2,959개의 선언된 임포트 산출물 3,518개는
누락 0개이며, 에디터/헤드리스 임포트와 본 트리 자산 편집은 수행하지 않았다.

## 검증 범위

새 스모크는 실제 기술 구성과 해금 소유자를 호출한다. 저장 테스트는 별도 사용자
디렉터리에서 쓰기와 읽기를 서로 다른 Godot 프로세스로 수행하며 실제 Store,
Entry.install, Entry.prepare_step 및 부트 복원 후 예열 진입점을 통과한다.
Vulkan 도구는 실제 등록 모듈의 해금 → 로딩 장벽 → 첫 발동 상태 → 컷인 호스트를
1334×750 창에서 그리는 집중 렌더 프로브다. 전체 전투 UI 통합 검증과 구분한다.

선재 RED는 `git archive`로 추출한 정확한 기준 커밋의 scripts/tests/tools/project
코드로 재현했다. 변경하지 않은 자산·씬·셰이더와 확인된 격리 캐시만 연결했다.
비교 결과는 `baseline_red_comparison.json`에 보존한다.

- B: `battle_pso_prewarmer_smoke`의 null `get_pipeline_status`, runtime-perk FX 호스트
  부재, `SHADER_PSO_COVERAGE` 목록 불일치가 기준/후보에 동일하다.
- B (기준 자산 측 누락): `project_resource_loader_import_preference_smoke`의 PNG
  `.import` 사이드카 27개 누락 경로가 기준/후보에 동일하다. 이 테스트의 종료 시
  리소스 잔류 경고도 기준에 존재한다. 선언된 임포트 산출물 누락 0개와는 별도다.
- B: 인계에 명시된 `smasher_drive_cutin_smoke` 제목 4단언 및
  `smasher_void_phantom_smoke`의 `VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE` 파싱 실패를
  기준에서 재현했다. 이 두 검사를 후보 GREEN으로 보고하지 않는다.
- C: 모든 ReadSet 회차가 경합 상태다. 읽기량 감소는 실측했고, 경합 없는 CPU
  인과 측정은 미확인이다. CPU·벽시계 개선이나 전체 nightly 통과는 주장하지 않는다.

이 실패들을 가리기 위한 소유자·자산·테스트 완화는 하지 않았다. 인계 4절의
분류 규칙에 따라 기록된 제한으로 남기며, 본 트리 통합은 수행하지 않는다.

## 커밋 전 검사

정확한 26개 경로만 스테이징했고, HEAD/브랜치/빈 인덱스 및 경로 허용 목록을
확인했다. 작업 범위 `git diff --check`와 스테이징된 `git diff --cached --check`는
exit 0이다. 기준은 `0fa0af392`의 후손임도 확인했다.

CI/pre-push 목록 검사는 스테이징 트리
`68f17c52dd26f503c453021b376a92dc5b093ee5`에서 `tests=683 missing=3 allowed=3
new=0 stale=0 errors=0`, `Focused smoke inventory: ok`, exit 0이다.
기존 허용 목록의 세 누락만 존재하며 새 컷인 스모크 둘은 양쪽 목록과 트리에 있다.
그 뒤 이 결과 문서만 검사 결과를 기록하도록 변경했으며 검증한 실행 코드·목록은 같다.
하네스 검사는 10개 테스트와 생성 미러 64개 파일을 확인했고
`agent harness verification: ok`, exit 0이다.
