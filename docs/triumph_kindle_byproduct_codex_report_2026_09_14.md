# TK-1 개선점화 구현 보고 — 2026-09-14

상태: **격리 후보 / review_pending**. 승인된 A(월계 호) 아이콘과 코드 배선을
같은 커밋으로 제출한다. 기능 씰은 GREEN이며, 전체 headless/Vulkan 래퍼에는
4GiB 선택 캐시 한도 안에서 준비하지 못한 기존 공통 자산의 환경 RED가 남는다.
본 트리 편집·통합·푸시는 수행하지 않았다. 착지와 착지 후 트리 제거는 관제탑 소관이다.

## 기준선과 후보 식별

- 분기 시점 최신 HEAD: `7a67d1f941d0b10e107b48beef120a21dad5ffa6`.
  `a2bf1fc07`의 후손임을 `git merge-base --is-ancestor` exit 0으로 확인했다.
- 브랜치: `codex/tk1-triumph-kindle-20260914`.
- 유일한 작업 트리: `E:/codex_tmp/bosspong_tk1_20260914`.
- 후보 SHA는 최종 회신에 40자리로 보고한다. 이 보고서를 포함하는 커밋을
  `git log -1 --format=%H -- docs/triumph_kindle_byproduct_codex_report_2026_09_14.md`
  로 다시 확인할 수 있다. 작업 도중 이동한 본 트리 HEAD는 이 후보에 통합하지 않았다.
- 생성 시 존재한 비정상 LFS 포인터 상태는 별도 WIP로 보존하며, 이번 변경의
  정확한 경로만 스테이징한다. `.godot`, 임시 QA 프로젝트, 캐시, 원본 WIP는 커밋하지 않는다.

## 구현과 소유권

일반 상승무공 풀에 `triumph_kindle`을 추가했다. 카탈로그, 융합 획득/보유 조회,
이미 보유한 항목의 풀 제외, KO/EN/ZH/JA/ES/PT-BR/RU 이름·짧은 설명,
정적 오브 맵을 연결했다. 일반 등급이므로 희귀 결과 풀과 8프레임 시트는 사용하지 않는다.
기존 융합 결과/정보 툴팁 소비자는 공통 카탈로그 경로로 이름과 설명을 읽는다.

`perk_fusion_triumph_kindle_policy.gd`는 `triumph_kindle_v1`, 지도 시드,
기회 ID를 해시해 전용 RNG에서 백만 버킷 중 하나를 결정한다. 확률은 50%이며
공유 gameplay/global RNG를 전진시키지 않는다. 매 프레임 판정이나 UI 판정은 없다.

훅은 `tower_ascent_flow_economy_progress.gd::apply_victory_margin_reward()`의
기존 승리 판정 직후다. 불씨 모드에서는 기존 `boss_current == 0` 권위를 그대로
소비하고, 점수 비교로 승리를 다시 정의하지 않는다. 미보유, 불씨 규칙 OFF,
7점제, 패배, 기능 OFF, 미준비 전투에서는 롤·소비·회복이 없다.

기회마다 `${_prepared_resolution_id}:triumph_kindle`을 무혼 정산과 별개로 소비한다.
성공은 `apply_ember_delta(1, "triumph_kindle")` 후 전투 projection을 동기화한다.
실패와 불씨 최대치 성공도 한 번 소비한다. 최대치에서는 `ember_full=true`, delta 0이며
별도 최대치 문구를 띄우지 않는다. 정산 반환값·승리 이력·독립 이력은 동일한
`rolled/succeeded/ember_full/from/to/roll_bucket/resolution_id` 영수증을 보존한다.

승리 준비가 모달 context를 reset하는 실제 호출 순서도 처리했다.
`prepare_vertical_slice_combat()`가 `_prepared_battle_registry` 약한 참조를 묶어
보상 모달이 열리기 전에도 소유 여부를 읽을 수 있게 했다. 강한 참조 순환은 만들지 않는다.
reset 시 참조를 버리고, 복원 시 전투 준비에서 다시 연결한다.

독립 이력과 소비 ID는 reentry, live snapshot, stable snapshot에 보존된다.
`tower_combat_owner_checkpoint.gd`의 `FLOW_SNAPSHOT_HISTORY_FIELDS`에 기존
`combat_checkpoint.live_snapshot` 운송 경로를 명시했다. 일시적인 레지스트리는
`FLOW_RUNTIME_EXCLUSIONS`에 명시하고 저장하지 않는다. 과거 version-1 owner 이미지와
신규 이력이 없는 저장은 계속 읽을 수 있다. 아키텍처 문서와 소유권 원장도 갱신했다.

## 아이콘 승인과 실제 화면

사용자 `[TK-1 회신]`에서 승인한 **A(월계 호)**를 재가공 없이 배선했다.
후보 준비는 투명 바깥 영역 trim과 nearest-neighbor 64px 출력뿐이며 재도색하지 않았다.

- [후보 접촉 시트](qa_evidence/triumph_kindle_20260914/triumph_kindle_contact_sheet.png)
- [승인/생성 이력](qa_evidence/triumph_kindle_20260914/manifest.json),
  [원본 프롬프트](qa_evidence/triumph_kindle_20260914/prompts.md)
- 출력: `64×64 RGBA`, `triumph_kindle_orb.png`.
- 승인 A와 런타임 파일 SHA256 공통:
  `4f8223cd3bc6fe6c67af3758ba8028a97972af059439dc0d13a03894312d4832`.
- `.import`는 기존 일반 정적 오브의 무손실 설정을 따른다. 신규 아이콘만 별도 작은
  그래픽 editor 프로젝트에서 import했다. headless `--import`와 본 editor 종료는 없었다.

`main.tscn`, 실제 registry, 융합 commit/모달 renderer, 전투 규칙 설정,
최종 scoreboard handoff, Tower 지도 owner를 사용한 실창 캡처다.
2020×1246, Vulkan, `content_scale=DISABLED`를 확인했다. QA 시작 전에 고유
Plaza/Lingpet/Tower 저장 경로를 연결했고 종료 후 정식 저장 SHA256 불변을 확인했다.

1. [융합 결과의 A 오브와 설명](qa_evidence/triumph_kindle_20260914/01_fusion_result.png)
2. [승리 전 불씨 5](qa_evidence/triumph_kindle_20260914/02_before_victory.png)
3. [정산 직후 점등 시작](qa_evidence/triumph_kindle_20260914/03_victory_relight_start.png)
4. [230ms 후 점등](qa_evidence/triumph_kindle_20260914/04_victory_relight.png)
5. [지도 복귀 후 불씨 6](qa_evidence/triumph_kindle_20260914/05_map_ember_plus_one.png)

정책 버킷 `245552`인 실제 승리 영수증은 `from=5, to=6`, projection도 6이었다.
기존 relight 종류에 `triumph_kindle`을 추가해 정산 진입 직후 재생한다.
상단 여섯 번째 불꽃 ROI `(694,15)-(727,59)`에서 청색 픽셀은 승리 전 0,
점등 시작 221, 230ms 후와 지도에서 214였다. 시작→230ms 사이 343픽셀이 변했다.
최종 소멸 연출이 상단 +1 점등을 가리지 않아 별도 지연 재생이나 정산 문구를 추가하지 않았다.
캡처 파일 해시와 수치는 [검증 manifest](qa_evidence/triumph_kindle_20260914/validation_manifest.json)에 있다.

## 검증 분류

래퍼 종료 코드는 [gate_results.json](qa_evidence/triumph_kindle_20260914/gate_results.json)에 별도로 기록했다.

| 구분 | 실제 종료와 근거 |
| --- | --- |
| 기능 GREEN | 신규 씰 **88/88**, 1,000기회 중 성공 **510**. 카탈로그·기존 승리 정산·181개 relight 검사 포함 **4/4**, smoke wrapper exit **0**, `All Godot smoke tests passed.` [로그](qa_evidence/triumph_kindle_20260914/focused.log) |
| 저장 GREEN | 신규 씰의 실제 save store 디스크 쓰기/읽기와 stable 복원, reentry 재호출 무중복. 기존 combat checkpoint write/read/wait 자식 검사까지 wrapper exit **0**, **1/1**. [로그](qa_evidence/triumph_kindle_20260914/checkpoint.log) |
| 의도적 RED | 상수 0%: 성공 0/1000, **8 실패**, wrapper exit **1**. 100%: 성공 1000/1000, **4 실패**, wrapper exit **1**. 고정 버킷 oracle이 상수 변조를 탐지한다. 이후 50% 원복, 최종 기능 GREEN. [0%](qa_evidence/triumph_kindle_20260914/reverse_0.log), [100%](qa_evidence/triumph_kindle_20260914/reverse_100.log) |
| 경고/하네스 GREEN | 수정 `.gd` **16개 경고 0**, warning wrapper exit **0**. 격리 트리의 ignored skill mirror 생성 후 harness verifier exit **0**. [경고](qa_evidence/triumph_kindle_20260914/warnings.log), [하네스](qa_evidence/triumph_kindle_20260914/harness.log) |
| 실창 기능 확인 / 환경 RED | 실제 A 오브·5→6 점등·지도 6·정식 저장 불변, `perk_fusion_triumph_kindle_visual_qa: ok`, Godot exit **0**. 단, 기존 수호령/스매셔/융합 배경 등 공통 prewarm 자산 캐시 누락을 래퍼가 탐지하여 wrapper exit **1**. 전체 Vulkan GREEN으로 판정하지 않는다. [로그](qa_evidence/triumph_kindle_20260914/vulkan.log) |
| Headless 환경 RED | Godot exit **0**, `graceful headless shutdown complete`; 기존 캐릭터 선택 Live2D import 캐시 누락으로 wrapper exit **1**. 새 코드 parse 실패가 아니다. [로그](qa_evidence/triumph_kindle_20260914/headless_load.log) |
| Diff / 목록 | `git diff --check` exit **0**. CI/pre-push 모두 카탈로그 씰 바로 다음에 신규 씰 1줄 추가. 전체 nightly/전체 warning scan은 실행하지 않았다. |

실창·경고·smoke·load wrapper는 `-AllowDuringPlay`, 검증된 BelowNormal priority,
PID/시각 고유 로그와 `finally`의 호출자 priority 복원을 사용했다. 사용자 게임이나
editor를 종료하지 않았다. QA 메서드 오류가 난 초기 실행의 확인된 자식 PID만 종료했으며,
최종 실행은 정상 종료했다. 성능 수치는 공존 중인 세션의 영향을 받으므로 성능 합격으로 사용하지 않는다.

## 저장공간과 착지 인계

사용자의 TK-1 한정 예외에 따라 트리 1개·reserve 40GiB·선택 캐시 ≤4GiB를 지켰다.
최종 선택 캐시는 **4,240,767,901 bytes (3.949523GiB)**다. 소스/LFS oid,
import 파라미터, source MD5, 복사 전후 SHA256을 확인했다. 전체 `.godot` 복사는 없다.
리소스 UID만 다른 경우에는 실제 texture import 파라미터와 소스가 같음을 별도로 확인했다.
WAV 직접 로더용 LFS 소스 6개(110,001,198 bytes)도 같은 oid의 파일만 실체화했다.
이는 import 캐시 복사가 아니며 reserve gate를 다시 확인했다.

이 후보의 headless/Vulkan 전체 환경 GREEN은 미완료다. 관제탑은 정상 공통 import
자산이 준비된 착지 환경에서 두 래퍼를 재확인해야 한다. 캐시 예산을 넘기거나
본 트리의 캐시를 바꾸어 이 RED를 숨기지 않았다. 승인된 A 아이콘·코드·테스트·보고서만
후보 커밋에 넣고, 착지·푸시·트리 제거는 관제탑에 남긴다.
