# 지시문 끊김조사 0902 배치 A 수정 1차 — A-1 잔여 히치(실트리 p95 16.8ms·max 91ms) + raw-decode 감사 RED

발행: 2026-09-02 관제탑. 후보 `c80956b32`(브랜치 `codex/stutter-a-charselect-idle-20260902-7537c6e97`)
검토 결과. **A-2(콜드 원샷 스트리밍·imported-first 로드·프리웜/리테인 보강)는 통과.**
A-1 은 후보 트리에서는 평탄했으나 본 트리(캐릭터 선택 WIP 포함, 잡 89개)에서 수용 기준을
넘긴다. 착지 상태: 후보 내용은 관제탑이 WIP 와 3-way 병합한 형태로 이미 HEAD 에 있다
(`b25e09c13` 에 동반 착지, 아래 참고). 따라서 **이번 수정은 최신 HEAD 위에서 시작**하라.
기준 HEAD `b25e09c13` 이후 최신. 격리 워크트리는 기존
`C:\Users\woduq\.codex\tmp\bosspong_stutter_a_7537c6e97` 를 최신 HEAD 로 갱신해 재사용하거나
새로 만들어라. **본 트리 편집·통합·푸시 금지.**

## 관제탑 실측 (본 트리 = HEAD, WIP 포함, 후보 QA 래퍼 그대로 실행)

| 레그 | avg | p50 | p95 | p99 | max | >20ms | >50ms |
|---|---|---|---|---|---|---|---|
| A1_ON (job_count=89, handed_to_loading=true) | 14.30ms | 13.886 | **16.815** | 23.645 | **91.442** | 5 | 2 |
| A1_OFF | 13.886ms | 13.886 | 13.897 | 14.124 | 14.212 | 0 | 0 |

수용 기준(p95 ≤ 16ms, max ≤ 33ms) 미달. 후보 트리(잡 79개)에서 평탄했던 이유는 첫 미캐시
잡이 달랐기 때문으로 보인다(INFERRED). 로그:
`D:\main\bosspong\godot\.godot\codex_logs\character_select_stutter_a_a1_12888_20260902003208749.log`,
지표 `.godot\codex_artifacts\stutter_a\character_select_stutter_a_a1_12888_20260902003208749.txt`.

## A-1 수정 요구

메커니즘 가설(INFERRED, 검증 요망): `CompressedTexture2D` 는 워커 스레드 로드 중에 렌더 서버
텍스처를 생성하므로 `load_threaded_get()` 을 미뤄도 GPU 업로드는 다음 렌더 프레임에 실린다.
즉 "요청만 시작"으로는 첫 미캐시 잡의 업로드 스파이크(약 90ms)가 그대로 보이는 프레임에 남는다.
요청-전용 설계만으로는 부족하다.

수용 기준은 불변(A1 ON p95 ≤ 16ms, max ≤ 33ms, **잡 목록이 무엇이든**). 방향 후보:
1. 라이브 유휴 구간에는 VRAM 대형 자산 요청을 아예 시작하지 않는다. 바이트/해상도 임계
   (예: `.import` 의 dest 파일 크기 또는 텍스처 픽셀 수 기준, 상수로 명시) 이하만 유휴에
   요청하고, 나머지는 확정 인트로(플래시가 가리는 구간) 또는 전투 로딩 화면에서 처리.
2. 또는 유휴 프리웜을 전면 확정 인트로 이후로 이동(가장 단순). 이 경우 6월 L3a 의 로딩
   단축 효과가 사라지므로, 전투 로딩 벽시계 전/후 실측을 함께 회신(배치 B 와 조정).
3. 가설 검증: 첫 미캐시 잡이 어떤 자산인지(경로·크기)와 그 프레임의 스파이크를 QA 로그에
   찍어라. 요청 시점 프레임과 LOADED 시점 프레임 중 어디서 튀는지 구분.

씰: 기존 `character_select_stutter_a_vulkan_qa` A1 레그를 유지하되, 잡 목록에 대형 자산이
반드시 포함되도록(현 HEAD 데이터 기준 89개) 고정하고, 반증 레그는 임계/게이트를 끄면 RED.

## 동반 결함 2건

- **raw-decode 감사 RED**: 확장된 `large_texture_raw_decode_audit_smoke` 가
  `res://scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd:190` 의
  `Image.load_from_file()` 을 잡는다(HEAD 에서 RED). 후보 보고에서 "기준선 기존 결함"으로
  분류했지만 감사를 확장한 쪽이 책임진다. 둘 중 하나: (a) 그 파일을 중앙 로더
  (`ProjectResourceLoader.load_texture` + `get_image()`)로 전환하고 수호의 샘터 표시 픽셀
  동일성을 캡처로 증명, (b) 감사에 명시 allowlist + 사유 주석을 넣고 별건 후속으로 회신.
  관제탑 권장 = (a). CI 목록 밖 스모크이므로 락스텝 변경은 없다.
- **`character_selection_viper_start_smoke` RED** (한미량 정지 컷·클릭 리액션, 호란 초상, 발토르/세린
  확인 인트로 단언 계열): 사용자 지시(2026-09-02)로 **이 수정 라운드에서 A 의 결과로 GREEN 까지 처리**한다.
  b25e09c13 에 캐릭터 선택 WIP 가 함께 커밋돼 HEAD 에서 RED 이므로 "WIP 소유자 몫" 구분은 소멸했다.
  판정 원칙: 단언은 승인된 자산 계약(`docs/character_select_live2d_interaction_contract.md`,
  `character_select_data.gd` 의 현재 정본 경로)을 따르고, 데이터가 계약을 어기면 데이터를, 단언이
  낡았으면 단언을 고친다. 어느 쪽을 고쳤는지 항목별로 회신. 인계 메모
  `docs/handoff_note_b25e09c13_swept_stutter_a_paths.md` 를 먼저 읽어라.

## 착지 경위 (정보)

관제탑이 후보를 인덱스에 올리고 워크트리에 WIP 3-way 병합본(충돌 6곳 수동 해소: paged
원샷은 WIP 동기 경로 유지 + 단일 시트 스트리밍, WIP 페이지 루프도 imported-first 헬퍼)을
얹어 게이트를 돌리는 사이, 다른 세션의 착지 커밋 `b25e09c13` 이 스테이징·워크트리 내용을
함께 커밋했다. 결과적으로 HEAD 에는 후보 + WIP + 병합 해소가 들어 있다. 이 수정 지시문은
그 HEAD 를 기준으로 한다.

## 보고 형식·완료 기준

표준 게이트 전체 + A1 ON/OFF 표(본 트리 데이터 기준 89잡) + 첫 미캐시 잡 식별 로그 + 감사
스모크 GREEN. 격리 후보 커밋 tip 을 회신하라. 착지는 관제탑이 한다.

## 정정 (2026-09-02 사용자 지시)

`docs/handoff_note_b25e09c13_swept_stutter_a_paths.md` 에 따라 두 RED 스모크
(`character_selection_viper_start_smoke`, `large_texture_raw_decode_audit_smoke`)는 모두 이 A 수정
라운드의 결과물로 GREEN 이어야 한다. 두 스모크는 현재 CI/pre-push 목록에 없다. GREEN 이 되면
둘 다 락스텝으로 등재하라(CI 목록·`run_pre_push_checks.ps1` 동일 추가). 기준선은 이 정정 커밋
이후 최신 HEAD.
