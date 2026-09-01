# 지시문 피드백18 BA 수정판 — 모닥불 마감 후보 결함 수리 (후보 e6d0aa43e 반송)

발행: 2026-09-01 관제탑. 대상 후보: `codex/feedback18-ba-campfire-finish-20260901`
tip `e6d0aa43e` (기준선 be4480204). **본 트리 착지는 보류**했다 — 아래를 후보
브랜치에서 수리해 새 tip 으로 재제출하라. 본 트리 편집·통합·푸시 금지.

## 작업 위치 (새 세션도 여기서 이어서)

- 워크트리: `D:\codex_tmp\bosspong_feedback18_ba_be4480204` (존재·clean 확인됨)
- 브랜치: `codex/feedback18-ba-campfire-finish-20260901`, 현재 tip `e6d0aa43e`
- ⚠️이 경로는 git `safe.directory` 미등록이라 `dubious ownership` 으로 막힐 수
  있다. 막히면 먼저:
  `git config --global --add safe.directory D:/codex_tmp/bosspong_feedback18_ba_be4480204`
- **새 워크트리를 만들거나 기준선에서 다시 시작하지 말 것.** 기존 커밋 위에
  수정 커밋을 얹어라(히스토리 재작성 불필요 — 단 BA-R1 의 LFS 전환은 같은
  브랜치 안에서 재커밋해야 한다).
- 참고: 본 트리는 그 사이 `8f11e290b` 까지 전진했다(피드백18 BD·BC 착지 포함).
  BA 경로와의 생산 충돌은 `tower_ascent_flow_renderer.gd` 한 파일뿐이고 함수
  구간이 갈라져 있어(BA=화로 비트맵 아트/상수, BC=수련장·명판) 착지 시 관제탑이
  3-way 로 흡수한다. 리베이스하지 말 것.

## 착지 보류 사유

관제탑 적대 리뷰 결과 BA-1/BA-2/BA-3 구현은 지시문 요구를 전부 충족했다
(화로 내부 창 실측 상수 + 림 밴드 앵커, 시트 원인 판정과 승인 게이트 준수,
존재하지 않던 텍스처 경로 수리 + GRT-004 음성 캐시 + 리셋 5키 등재,
CI 락스텝 순수 추가 320/320). 남은 것은 저장소 위생 결함 1건과 결합 1건이다.

## BA-R1 — 대용량 바이너리를 LFS 없이 raw blob 으로 커밋했다 (P1)

후보가 `docs/` 하위에 약 4.7MB 의 바이너리를 **LFS 포인터가 아닌 raw blob**
으로 히스토리에 넣었다. 실측(후보 tip 기준):

| 경로 | 크기 | 헤더 |
| --- | --- | --- |
| `docs/art_candidates/feedback18_campfire_finish/candidate/campfire_five_color_flame_loop_autosprite_ba_c01_4x4_16f_256.png` | 983,147 | `\211PNG` |
| `docs/art_candidates/feedback18_campfire_finish/source/campfire_five_color_flame_loop_autosprite_ba_c01_video.mp4.bin` | 1,093,813 | `ftyp isom` |
| `docs/art_candidates/feedback18_campfire_finish/qa/five_color_flame_loop_ba_c01.gif` | 289,154 | `GIF89a` |
| `docs/qa_evidence/feedback18_campfire_finish/vulkan_760x750/ba1_tower_campfire_anchor.png` | 655,940 | `\211PNG` |

(그 외 contact sheet·캡처 다수 포함, 합계 약 4.7MB)

형제 디렉토리는 이미 LFS 규칙을 갖고 있다 — `.gitattributes:36`
`docs/qa_evidence/feedback17_campfire_rework/**/*.png filter=lfs ...`.
후보는 `.gitattributes` 를 건드리지 않아 그 선례를 깼다.

- 수리: `.gitattributes` 에 `docs/art_candidates/feedback18_campfire_finish/**`
  와 `docs/qa_evidence/feedback18_campfire_finish/**` 의 바이너리 확장자
  (`*.png`, `*.gif`, `*.bin`, 필요시 `*.mp4`) LFS 규칙을 형제 선례와 같은
  형식으로 추가하고, 기존 커밋의 raw blob 들을 **LFS 포인터로 전환**하라
  (`git add --renormalize` 등으로 후보 브랜치 안에서 재커밋; 본 트리 히스토리
  재작성은 하지 말 것).
- 검증: 새 tip 에서 위 경로들이 `git cat-file -p` 시 `version https://git-lfs`
  포인터로 나오는지 전수 확인해 보고에 포함하라.
- 주의: CI 는 `lfs: true` 로 체크아웃하므로 전환 후에도 아래 BA-R2 경로는
  계속 동작한다 — 다만 전환 직후 스모크를 반드시 재실행해 확인할 것.

## BA-R2 — CI 등재 스모크가 `res://` 밖 docs 트리를 상대경로로 읽는다 (P2)

`godot/tests/feedback17_w_campfire_rework_smoke.gd` 가
`ProjectSettings.globalize_path("res://").path_join("../docs/art_candidates/feedback18_campfire_finish/candidate/...")`
로 후보 PNG 를 직접 읽는다. 이 스모크는 CI 두 목록에 등재돼 있어, **BA-2 후보가
승인·승격되어 파일이 이동/정리되는 순간 CI 가 끊긴다.**

- 수리 방향(택1, 회신에 선택 근거 포함):
  1. 후보 시트 검사를 승격 후 경로(`res://assets/...`)로 옮기고, 후보 경로
     의존은 제거한다. 또는
  2. 후보 파일 부재 시 **명시적으로 SKIP** 하고(공허 GREEN 아님을 로그로
     드러냄), 승격 후 자산 검사를 별도 레그로 둔다.
- 어느 쪽이든 BA-2 승격 절차 문서에 "이 스모크 경로 갱신" 을 체크 항목으로
  남겨라.

## 관제탑 승인 통지 (BA-2)

오색 불꽃 루프 시트 후보
`campfire_five_color_flame_loop_autosprite_ba_c01_4x4_16f_256.png` 는
**승인한다** — 셀간 변화량 실측(RGBA 14,277 / 외곽 3,211 / alpha XOR 604)이
구 시트(961 / 286) 대비 충분하고, 4x4 16프레임 루프가 실제로 "활활" 읽힌다.
승격·`.import`(VRAM)·배선을 이번 수정판에 포함하고, 위 BA-R2 의 경로 결합을
승격과 같은 커밋에서 정리하라.

## 완료 기준

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load,
CI/pre-push 락스텝 무손실, `git diff --check`) + 실창 Vulkan 캡처(화로 앵커,
액티브 모닥불 사용→가시→정리, 승격된 불꽃 시트 루프). 격리 후보에 새 커밋을
얹어 tip 을 회신하라.
