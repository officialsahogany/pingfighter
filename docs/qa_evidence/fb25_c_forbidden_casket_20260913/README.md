# FB25 C2 금기개함 배선 후보 — 2026-09-13

상태: **review_pending**, 착지는 관제탑. C1 `f10430e67be64b26211f16cba76342b5ca98a18d`의 사용자 승인 뒤 배선했다.
작업 시작 시 최신 본 트리 HEAD `e9c77990234060cb5e5bf63814911261dfba68ce`를 같은 격리 브랜치에
일반 merge `1817541288ab64b209c334fbfbe27a93599ebfcd`로 반영해 C1 이력을 보존했다.
워크트리 `E:/codex_tmp/bosspong_d2_rev3_1_20260912`, 브랜치 `codex/fb25-c-forbidden-casket-20260913`.
본 트리 파일 편집·착지·푸시·헤드리스 import는 수행하지 않았다.

## 결과와 검증 범위

| 게이트 | 결과 | 증거 |
|---|---|---|
| C2 전용 + Pandora 포트 + 입력/모달/쿨다운 | wrapper exit 0, **PASS=6 FAIL=0 TOTAL=6** | [acceptance_smokes.log](acceptance_smokes.log) |
| 스킵 게이트 제거 사본 | wrapper exit 1, `SKIP_GATE` 의도적 RED, 원본 해시 동일 | [reverse_final.log](reverse_final.log) |
| 수정 GD 10개 경고 검사 | exit 0, GDScript 경고 0 | [warnings_acceptance.log](warnings_acceptance.log) |
| 전체 헤드리스 로드 | 최종 exit 0, graceful shutdown, load check passed | [headless_load_acceptance.log](headless_load_acceptance.log), [씨딩 후 최초 통과](headless_load_seeded.log) |
| Vulkan 실창 | engine/wrapper exit 0, RTX 5070 / Mobile Vulkan, **11장** | [vulkan_acceptance.log](vulkan_acceptance.log), [영수증](capture_receipts.json) |
| 넓힌 신화 계열 검사 | **PASS=21 FAIL=8 TOTAL=29**, 전체 GREEN 아님 | [focused_suite.log](focused_suite.log), [재검사](focused_rerun.log) |
| CI/pre-push 목록 | 517건, 기존 allowlist 5건, new/stale/errors 0 | [inventory.log](inventory.log) |

전체 로드의 최초 실패는 기존 확인창/통합 버튼 캐시 7개 누락이었다. 원본과 `.import`가 동일한 캐시만
씨딩한 뒤 통과했다([baseline_cache_seed.json](baseline_cache_seed.json)). 최초 로그도 보존한다.
첫 넓은 검사에서 Pandora 포트의 테스트 종료 시 남던 threaded request는 독립 스모크에도
실제 종료 오너와 같은 `ProjectResourceLoader.clear_caches()`를 호출하도록 정리했다. 최종 6개 검사에는 이 경고가 없다.

기존 신화 획득 연출의 light-beam / overlay-renderer / presentation-factory / reveal-presenter /
visual-envelope 소유권 검사 5건과 capacity-gauge의 `apply_gold_digger_gauge_bonus` 누락,
resource-bonus의 timeout은 `e9c779902` 원문 검사 프로젝트에서도 재현했다.
[기준선 4건](baseline_red_suite.log), [추가 3건](baseline_red_followup.log).
resource-bonus는 후보에서 90초 및 45초, 기준선에서 45초 timeout이었다.
나머지 raster-assets 검사는 기존 캐시를 보충해도 획득 연출의 procedural raster/source 계약에서 RED였다.
해당 테스트·획득 연출·로더·baker가 기준선과 동일함은 [baseline_source_parity.json](baseline_source_parity.json)에 기록한다.
이 raster 검사의 전체 기준선 재실행은 하지 않았다. 인접 획득 연출 리팩터링은 C2 범위에서 수정하지 않았다.
nightly 전체 및 전체 경고 스캔은 미실행이다.

## 사용자 추가 조건과 캡처

[**760×750 이름·배지 가독성 캡처**](760x750_selectable_hover.png).
히트/텍스처 사각형은 **118px**, C1 알파 범위 x=24..744의 실제 함 그림은 **110.625px**이다.
이름 12px, 출처 배지 11px. 이름은 측정된 명판 안에서 최대 두 줄로 맞춘다.
최초 110px 사각형은 실제 알파 폭이 103.125px였으므로 최종본에서 보정했다.
`get_card_rect`, 클릭/호버, 최종 드로우는 같은 기하를 사용한다.

| 상태 | 2020×1246 | 3840×2160 |
|---|---|---|
| 0.6초 닫힘·흔들림 | [캡처](2020x1246_rattle.png) | [캡처](3840x2160_rattle.png) |
| 1.0초 열림 | [캡처](2020x1246_opening.png) | [캡처](3840x2160_opening.png) |
| 1.3초 튀어나옴 | [캡처](2020x1246_launch.png) | [캡처](3840x2160_launch.png) |
| 선택 가능·가운데 호버 | [캡처](2020x1246_selectable_hover.png) | [캡처](3840x2160_selectable_hover.png) |
| 확정 꼬리 절반 | [캡처](2020x1246_confirm_tail.png) | [캡처](3840x2160_confirm_tail.png) |

실제 `BattleSceneOverlayFrameController -> MythicItemRuntime -> Pandora runtime -> renderer -> chrome`
드로우 경로에 카탈로그의 토벽패/위험감지벨트/라그나로크 해머를 넣은 결정적 QA fixture다.
캐릭터를 조작하며 라운드 승리 확률을 기다린 실플레이 전체 수용 증거는 아니다.
모든 캡처의 이미지 크기와 요청 뷰포트 크기가 동일하다. E2의 폭발광/먼지/광택은 포함하지 않는다.

## 배선과 타임라인 정본

`pandora_casket_layout.gd`가 `phase(timer_frames / 60.0)`, C1 경첩/창 좌표, 최종 rect와 비행 rect를 소유한다.
`pandora_casket_chrome_drawer.gd`가 텍스처/폰트/내용 준비와 드로우를 소유하며 기존 renderer/runtime의
선택 draw 시그니처는 유지한다. 뚜껑은 재사용 정점·UV·색 버퍼의 `draw_primitive` 한 번으로 제출한다.
선택 가능 시 영수증은 body 1 / lid 1 / boxes 3 / glow 1 / 사각 테두리 0이다.

| 상수 | 초 | 동작 |
|---|---:|---|
| `INTRO_END` | 0.25 | 어둠, 몸체 scale 0.85→1 ease out |
| `SKIP_START` | 0.35 | 확인 입력으로 연출 스킵 허용; 3회 흔들림 시작 |
| `LID_OPEN_START` | 0.75 | 뚜껑 열림 시작, **E2 광 폭발 트리거 정본** |
| `LID_OPEN_END` | 1.10 | 세로 scale 0.18 및 상승 도달 |
| `LAUNCH_START` / `LAUNCH_STAGGER` | 0.95 / 0.12 | 아이템 함 순차 비행 |
| `FLIGHT_DURATION` | 0.45 | 포물선, 정점 scale 1.06, 2px 착지 바운스 |
| `SELECTABLE_START` | 1.55 | 모든 함 착지, 선택/호버 활성 |
| `CONFIRM_DURATION` | 0.18 | 선택 함 상승·밝아짐, 나머지 페이드; 끝에 지급/오디오 |

지시문의 마지막 비행은 산술상 0.95+0.24+0.45=1.64초이므로, 마지막 함의 비행만 0.36초로 줄여
세 함 모두 1.55초에 착지하도록 했다. `phase()`는 INTRO/CLOSED/RATTLE/OPENING/LAUNCH/SELECTABLE enum이다.
E2는 같은 함수와 `LID_OPEN_START`를 소비하면 된다.
확정 전 0.35초 미만 확인은 무시, 0.35~1.55초 확인은 시간만 이동하며 지급하지 않는다.
Esc/게임패드 취소의 **0번 확정** 규칙과 키보드·마우스·게임패드 패리티를 유지한다.
꼬리 중 입력은 무시하고 active 모달을 유지한다. 정리 경계는 꼬리와 약한 owner/registry 참조도 해제한다.

## 프리웜과 폴백

승인된 C1 네 PNG의 픽셀은 그대로 승격했다. 각각 1×1/1 프레임, BPTC VRAM 압축과 mipmap이며
측정 원본은 [C1 manifest](../../art_candidates/feedback25_forbidden_casket/manifest.json)이다.
[import_materialization.json](import_materialization.json)은 원본·sidecar·ctex 해시를 기록한다.
작은 별도 에디터 프로젝트에서 `--editor --quit --rendering-driver vulkan`으로 생성한 캐시를 사용했다.
본 트리 에디터/게임을 닫거나 중단하지 않았다.

부트의 `mythic_item_runtime.prewarm_acquisition_cinematic_step`에서 `is_equipped("pandora_legacy")`를 검사한다.
부트 뒤 장착한 경우 선택 진입에서도 같은 스레드 프리웜을 시작하고, 완료 전까지만 선택 오버레이 update가
기존 로더의 비동기 수확을 진행한다. synchronous texture fallback은 꺼져 있다.
미소유 및 소유하지만 미장착일 때 요청 단계/적재 수는 0, 장착 시 네 장 적재를 스모크로 확인했다.

**미프리웜 폴백은 함 크롬 없이 아이콘·출처·이름 세 묶음만 표시**한다. 구형 사각 테두리로 대체하지 않는다.
폰트/아이콘/번역/문자 배치는 진입 및 뷰 변경 때 준비한다. 준비된 드로우에서 리소스 적재와 문자 배치 재생성은 0이다.
이 수치는 Godot 내부 렌더 명령 버퍼까지 포함한 malloc 계측을 뜻하지 않는다.
기존 7개 로케일의 힌트 문자열과 번역 경로를 유지했다.

## 보존 상태와 정리 제한

기준선 검사 원문 7,989파일은 논리 크기 48,609,958바이트지만 E: exFAT의 131,072바이트 할당 단위로
예상보다 많은 공간을 사용했다. 확인 시 잔여 85,770,764,288바이트로 80GiB reserve에 미달했다.
이후 추가 대용량 캐시 복사는 중단했다. 정책 변경이나 다른 트리 정리는 하지 않았다.

작업자가 생성한 `.godot/fb25_c_baseline_e9c779902`의 재귀 정리와 명시 파일 목록에 한정한 비재귀 정리 모두
자동 승인 검토에서 **`blocked by policy`**로 거절됐다. 더 구체적인 사유는 제공되지 않았다.
임시 기준선과 캐시는 미추적·미커밋 상태로 보존되며, 관제탑의 최종 워크트리 처분 대상에 포함한다.
명시 파일 목록은 `.godot/fb25_c_baseline_cleanup_files.json`에 있다. 작업 브랜치/C1 후보는 삭제하지 않았다.
