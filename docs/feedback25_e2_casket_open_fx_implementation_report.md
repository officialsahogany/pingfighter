# FB25 E2 금기개함 개함 연출 구현 보고

E2만 구현한 격리 후보다. 본 트리 편집, 통합, 푸시, 헤드리스 import는 수행하지
않았다. 착지는 관제탑 소유이며 상태는 `review_pending`이다.

- 기준: `3a268b227d81e6d7b52d1cd34cb1ff71d34ce7cd` (배치 C 착지, 착수 시점 최신 HEAD).
- 브랜치: `claude/fb25-e2-casket-fx-20260913`
- 워크트리: `C:/codex_gate_trees/fb25_e3_fx_20260913` (E3·E1 트리 재사용. E1 착지
  `e9c779902`로 이동돼 있던 트리를 `read-tree -m -u e9c779902 3a268b227` + `symbolic-ref`
  로 열었다. C1 런타임 4장은 LFS 실물화됐고, 그 bptc 캐시 4개(4.0 MB)를 본 트리에서
  source PNG sha256 일치 검증 후 복사했다. 본 트리 `.import` 는 에디터가 astc 항목을 덧붙여
  커밋본과 텍스트가 다르지만 bptc 산출물 이름(경로 md5)은 같다. 도너 쓰기·정션 없음.)

## 구현과 소유자

### C 계약 소비 (시계 = `selection_state.timer_frames / 60` 뿐)

`scripts/effects/pandora_casket_open_fx_host.gd` (E1 방식 캔버스 직속 `top_level`, z 90).
자체 시계가 없다. 매 드로우 프레임 C 상태의 t 와 `pandora_casket_layout` 의 `phase`,
`LID_OPEN_START`, `animated_body_rect`, `lid_point`, `card_rect` 만 읽는다.

- `0.35~0.75` 뚜껑 틈 안광: 베이크 글로우(128², 가우시안) 밴드 1 + 광선 3. 위치는 **C1 뚜껑
  알파 bbox 윗줄(25,43)~(998,43)** 을 C 의 `lid_point` 로 투영한 뚜껑 앞모서리 = 실제 이음선
  (뚜껑 PNG 캔버스 모서리 `LID_CORNERS` 는 투명 여백이라 함 위 허공에 떴다 — 1차 캡처에서
  확인 후 수정). 덜컹(RATTLE) 흔들림을 그대로 따라간다. 알파 0→맥동(0.78±0.22), 0.75→0.95 페이드.
- `0.75` 폭발: 베이크 방사 플레어(256², 코어 + 16 광선) 1.0→2.2배 0.35 s ADD + 자개 광택 스윕
  (`shaders/pandora_pearl_sweep.gdshader`: 몸체 텍스처 × 대각 무지개 밴드, 텍스처 알파가 클립,
  straight RGB, 밝기 하한 0.35) 0.5 s + 금가루 분수 72(LOD 36, ADD spark, 중력 하강·감쇠) +
  먼지 퍼프 12(LOD 6, smoke MIX 갈색 저알파).
- `0.95~1.55` 아이템 함이 튀어나올 때마다 스파크 팝 9(LOD 5) + 착지 시 먼지 5(LOD 3), 착지점은
  C `card_rect` 하단.
- `≥0.75` 함 속 잔광: 개함 직후 gush(0.9→0) 뒤 `0.5±0.1` 느린 맥동(1.6 s), 확정 꼬리
  `confirm_progress()` 로 페이드. 호버/선택 발광은 C 소유(중복 없음).
- 이벤트(폭발·팝·착지)는 C 시계 에지로만 발화한다. **t 점프(스킵)·역행·늦은 첫 프레임은
  지나간 이벤트를 "발화 없이 표시"** 하고 일시 겹을 즉시 소거한다(파티클 restart). 시간창 스프라이트
  (플레어·스윕)는 t 가 창 안이면 그린다.
- 겹: 안광 4 + 플레어 1 + 스윕 셰이더 1 + 파티클 3겹 + 잔광 1. 선 긋기 없음. GRT-066: 즉시
  드로우 없음(전부 리테인드 스프라이트/파티클).

### "몸체 뒤·함 위 두 패스" 지시에 대한 판단

C 드로어는 즉시 모드라 같은 캔버스 자식은 그 드로우 명령 사이에 끼어들 수 없고, 몸체 PNG 는
불투명이라 "몸체 뒤" 안광은 보이지 않는다. 안광은 뚜껑 앞모서리 위에 ADD 로 얹어 "틈에서 새는
빛" 으로 읽히게 했다(사용자 허용 = E1 방식 호스트). 오버레이 컨트롤러는 손대지 않고
`draw_selection_overlay` 가 C 크롬 드로우 직후 호스트를 sync 한다.

### 소유·프리웜·수명

- 소유자 = `mythic_item_pandora_selection_renderer.gd`(`open_fx`). `prewarm_open_fx_step(equipped, owner)`
  는 C 크롬과 같은 **장착 런만** 게이트: 미장착/미보유는 노드 0. 부트는
  `mythic_item_runtime.prewarm_acquisition_cinematic_step(owner)` → `pandora.prewarm_chrome_step(runtime, owner)`
  가 owner 를 넘겨 17단계에서 같이 워밍(첫 호출 = 베이크 2장 + 풀 + 16² 오프스크린 실재질 워밍
  드로우, 다음 호출 true). 늦은 장착은 선택 진입/업데이트 레인에서 재진입.
- sync = `draw_selection_overlay` (오버레이 pandora 분기 → runtime → renderer). LOD 는
  `BattleRenderQuality` 로 begin 시 결정.
- tear_down: `clear_selection`(확정 완료·취소), `normalize_selection_for_boundary`, `clear_runtime`,
  선택 재시작(`_prepare_selection`), 비활성 상태를 본 드로우 패스, 렌더러 PREDELETE.
- PSO: `battle_pso_prewarmer` `SHADER_PSO_COVERAGE` + step30 라이트 셰이더 루프에 등재.

## 접촉 파일

- 신규: `scripts/effects/pandora_casket_open_fx_host.gd`, `shaders/pandora_pearl_sweep.gdshader`,
  `tests/fb25_e2_casket_open_fx_smoke.gd`, `tools/fb25_e2_casket_visual_qa.gd`,
  `tools/run_fb25_e2_casket_fx_qa.ps1`, `tools/run_fb25_e2_casket_fx_reverse.ps1`,
  `docs/qa_evidence/fb25_e2_casket_open_fx_20260913/`.
- 수정: `mythic_item_pandora_selection_renderer.gd`(+36), `mythic_item_pandora_legacy_runtime.gd`
  (+15/-4: owner 인자·retire 4곳), `mythic_item_runtime.gd`(1줄), `battle_pso_prewarmer.gd`(+3),
  CI/pre-push 락스텝(각 +1), 원장·아키텍처. C 의 layout/chrome/state 파일은 무편집.

## 씰과 게이트 (격리 트리, 래퍼 exit 기준)

- `fb25_e2_casket_open_fx_smoke` **68단언 GREEN** `PASS=1 FAIL=0`: (a) 미장착·미보유 프리웜 0,
  늦은 장착이 렌더러 소유 호스트를 만들고 워밍, 렌더러 소멸 시 free (b) 프로덕션 드로우 경로로
  t 경계 10지점 일시 겹/잔광/이벤트 카운트, 시계 역행 처리, 이음선 = C 앞모서리·플레어 = C 발사
  원점·스윕 = C 몸체 텍스처/rect (c) 스킵(t 점프) 뒤 일시 겹 0·소급 발화 0·잔광 유지
  (d) 확정 꼬리 페이드 → 완료 시 tear_down (e) 경계 normalize·비활성 관측 tear_down (f) LOD
  타임라인 동일, 몸체 아트 없으면 스윕만 숨김, 늦은 첫 프레임 발화 없음.
- 역방향 `run_fb25_e2_casket_fx_reverse.ps1`: 자체 시계 사본 → `skip jump: no residual transient`
  외 다수 RED, 래퍼 exit 1 = 의도 RED, 해시 불변, exit 0.
- 형제 `fb25_c_forbidden_casket_smoke` ok, `pandora_legacy_port_smoke` ok.
- `battle_shader_pso_coverage_seal_smoke`: 신규 셰이더는 등재됨. 파일 자체는 기준선 RED
  (`main_menu_title_reveal.gdshader` 미등재 — 3a268b227 에도 없음, 별건).
- 경고 스캔 `-Paths` 7파일 0건 · headless load passed · `verify_agent_harness` ok · `git diff --check` 깨끗.
- Vulkan 실창 2020×1246(`run_fb25_e2_casket_fx_qa.ps1`, 프로덕션 오버레이 경로): `seam_light`(t 0.6,
  밴드 lit 2928) / `open_burst`(t 0.8, 플레어 강한 임계 lit 11382, 스윕만 켠 프레임 vs 호스트 숨김
  대비 몸체 rect 안 1073·**밖 0**) / `box_sparks`(t 1.2, 팝 3, 함 속 lit 4889) —
  `fb25_e2_casket_visual_qa: ok captures=3 failures=[]`. 50 % PNG 3장 + 영수증 커밋.

## 임시 사항과 보고

- 오디오 없음(E2 지시에 큐 없음). 개함 SFX 는 사용자 제공 대기.
- 호스트 종류는 E1 과 같은 캔버스 직속 예외(사용자 허용). `battle_fx_legacy_host_inventory.json`
  분류기는 `scripts/effects/*_fx_host.gd` 도 훑으므로 등재가 필요하나, 그 씰 파일
  `battle_fx_scope_contract_smoke.gd` 는 HEAD 에 없다(본 트리 미추적 WIP, 허용목록 K1 보류) —
  인벤토리에 E1 과 같은 형식으로 등재해 두었다.
- 실플레이(장착 런 부트 프리웜 → 개함) 확인 대기. 미장착 런에는 노드·리소스 0.
