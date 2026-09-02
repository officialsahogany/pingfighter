# 독운공 독안개 발동 시 안 보임 — 원인: 부트 프리웜 미연결(그리기 경로는 할당 금지 계약) → 수정 지시

발행: 2026-09-02 관제탑. 사용자 보고 "독운공의 독안개가 발동되었을 때 화면에 보이지 않음".
격리 워크트리 신규 `codex/venom-mist-boot-prewarm-20260902`(기준 = 현재 HEAD).

## 진단 (확정, 코드 경로)

- 9/1 CB 착지 `7bbc45b19`(독안개 고퀄 리워크)가 `mythic_item_field_effect_renderer.gd` 에 계약을 넣었다:
  `_get_or_attach_venom_mist_fx_host()` 는 **호스트를 만들지 않고 부트 프리웜이 만든 인스턴스만 붙인다**
  (`if not _is_valid_venom_mist_fx_host() or _venom_mist_fx_add_pending: return null`). 호스트는 오직
  `MythicItemFieldEffectRenderer.prewarm_assets()`(← `MythicItemRuntime.prewarm_assets()`)에서만 생성된다.
- 그런데 `MythicItemRuntime.prewarm_assets()` 를 부르는 **생산 경로가 없다.** 부트 컨트롤러
  `battle_boot_resource_prewarm_controller.gd` 의 `prewarm_mythic_item_runtime_resources()`(1164행)가 그 호출자인데,
  이 함수는 5/21 도입 이후 **어디서도 호출되지 않는다**(공통 단계 목록 `STAGE_RUNTIME_PREWARM_COMMON_LABELS` 에
  `mythic_cinematic` 만 있고 mythic runtime 단계가 없음). 컷인 프리웜 단계는 field renderer 를 건드리지 않는다.
- CB 문서(`docs/feedback19_cb*.md` 18~19행)는 "`prewarm_assets()` 에 부트 호출자가 없다 → 누수 반증, 수정 불요" 라고
  적었다. 호출자가 없다는 사실을 "누수 없음" 으로만 읽고, "호스트가 생성될 길이 없음" 은 놓쳤다. CB 의 Vulkan QA 도구
  (`feedback19_cb_dokungong_visual_qa.gd` 111~114행)는 픽스처에서 `_runtime.prewarm_assets()` 를 직접 불러 통과했다
  (GRT-053: 식이 같아도 그 경로에서 호출되는가). 결과: 실플레이에서 독안개 호스트는 영영 null → 슬로우·사운드·게이지
  드레인은 되는데 화면에는 아무것도 없다. 로그 오류 0건(조용한 실패).

## 수정 지시

1. 공통 부트 단계에 **mythic runtime 프리웜 단계** 추가: `prewarm_mythic_item_runtime_resources` 를 `mythic_cinematic`
   직전(또는 직후)에 디스패치. 474행의 컷인 단계처럼 `_require_threaded_module_instance_ready(module_getter,
   MYTHIC_ITEM_RUNTIME_MODULE_KEY)` 게이트를 두고, **플래그는 모듈을 실제로 얻어 프리웜에 성공한 뒤에만** true 로
   (현행은 플래그를 먼저 세워 모듈이 null 이면 영영 건너뜀). 단계 수 상수·라벨 목록·`battle_boot_resource_prewarm_smoke`
   기대값 갱신.
2. 플래그 수명: 프로세스 전역 1회가 아니라 **전투 진입마다** 호스트 유효성을 검사해 없으면 재프리웜(`_is_valid_venom_mist_fx_host`
   false → 재생성). 스테이지 전환·재시작·cancel 뒤에도 `get_venom_mist_fx_pipeline_status().host_prewarmed == true`.
3. "그리기 경로는 할당하지 않는다" 계약은 유지(GRT-003). 대신 계약의 반대편(부트 소유자)이 실제로 존재함을 씰로 못 박는다.
4. GRT 원장에 새 항목 추가(관제탑 승인): `GRT-063 — Godot Draw-Path No-Alloc 계약의 부트 소유자 부재 트랩 (호출자 없음 ≠ 누수
   없음, 호스트가 생성될 길이 없다)`. 규칙 파일 3~8줄 요지 + 원장 전문, 헤딩 일치, `tools/verify_agent_harness.ps1`.

## 씰

- **생산 경로 씰**: 실제 모듈 레지스트리로 부트 프리웜 플랜을 끝까지 돌린 뒤(픽스처 `prewarm_assets()` 직접 호출 금지)
  `mythic_item_runtime.get_venom_mist_fx_pipeline_status()` 의 `host_prewarmed == true`, 첫 독안개 발동 프레임에
  `host_attached == true`·`visible == true`. 역방향 RED = 단계 디스패치를 제거한 사본.
- 전환 씰: 스테이지 전환 1회 후 같은 단언 GREEN. 기존 `venom_mist_gauntlet_port_smoke` 의 "Viper field pool should include
  Venom Mist Gauntlet" RED 는 별건으로 원인만 보고(수정 범위 아님).
- Vulkan 실창 1180×680: 픽스처 프리웜 없이 **정상 부트 → 전투 → 독운공 발동** 경로로 독안개가 보이는 캡처 2장(발동 직후·
  보스 진입 강조). 표준 게이트 후 tip 회신.
