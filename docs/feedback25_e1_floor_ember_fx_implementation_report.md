# FB25 E1 층 전환 불씨 비행 구현 보고

E1만 구현한 격리 후보다. E2, 본 트리 편집, 통합, 푸시, 헤드리스 import는 수행하지
않았다. 착지는 관제탑 소유이며 상태는 `review_pending`이다.

- 기준: `14a8a35420d78edbe77ddc2a38e65184ce153e57` (배치 B 착지, 착수 시점 최신 HEAD).
- 브랜치: `claude/fb25-e1-ember-flight-20260913`
- 워크트리: `C:/codex_gate_trees/fb25_e3_fx_20260913` (E3 착지 완료 트리 재사용.
  E3 고유 blob이 HEAD와 동일함을 확인한 뒤 `read-tree -m -u 82e094627 14a8a3542`
  + `symbolic-ref`로 이 브랜치를 열었다. 체크아웃 완전, `.godot/imported`는 E3 잔여
  217 MB에 이번 게이트가 요구한 51개 자산의 도너(본 트리) 캐시 95.7 MB를
  source·`.import` 해시 일치 검증 후 물리 복사했다. 도너 쓰기·정션 없음.)
- ★저장 예비 편차: C:는 77 GiB 여유라 도구의 80 GiB 예비 검사가 어떤 크기도 거부한다.
  복사 총량을 400 MB 상한으로 묶고 영수증(`.godot/fb25_e1_cache_seed.json`)을 남겼다.
  관제탑이 트리를 정리하면 회수된다.

## 구현과 소유자

### B 계약 소비 (그리기만)

`scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd`는 B의
`get_floor_ember_charge_visual_model()`(같은 딕셔너리, 할당 0)만 읽는다.

- `elapsed < LEAD`: 배지 자리(origin)에서 불꽃이 1.0 -> 1.3으로 커지며 8 px 떠오른다.
  마지막 비행이 출발할 때까지 그 자리에 남고 비행체가 거기서 출발한다.
- 각 i는 `arrival_times[i] - FLIGHT`에 출발해 `targets[i]`(기존 점등 옆부터 바깥쪽,
  B rev1 순서 그대로)로 3차 베지어를 탄다. 제어점은 위로 볼록 + 시드 고정 표시 RNG
  좌우 편차. 상단 띠가 창 상단에 있으므로 제어점 y를 뷰포트 안(`clip.y + 1.6 × 불꽃 높이`)
  으로 클램프해 쿼드가 화면 밖으로 나가지 않는다(1차 캡처에서 상단 잘림 확인 후 수정).
- 꼬리: `GPUParticles2D` 1겹(spark 조각, `ember_victory_light` ADD, straight RGB,
  GRT-065), 비행체당 30 Hz, 시드 고정, `visibility_rect` = 뷰포트.
- 도착: B의 `arrived[i]` 상승 에지에서 슬롯 중심에 베이크 헤일로(청백) 0.25 s 팝.
  슬롯 점등 자체는 B의 재점등 포락. `skipped` 프레임엔 모든 비행체 즉시 소거 +
  마지막 슬롯 헤일로 1회. `hud_available=false`면 B 폴백 targets로 같은 연출.
- 겹: 배지 불꽃 1 + 비행 불꽃 ≤4(`EMBER_FLOOR_GRANT_MAX`) + 헤일로 ≤4 + 꼬리 1.
  선 긋기 없음. 불꽃 텍스처 = `PIECE_HUD_FLAME_BLUE` 아틀라스(hframes 3, 폴백 `PIECE_FLAME`),
  크기 = 띠 `Row.last_player_layout.height`에서 역산(띠와 동일 쿼드 비율).
- LOD(`is_fps_cap_lod_active`/`is_high_refresh_lod_active`): 꼬리 방출 절반, 타임라인 동일.

### 호스트 종류 결정 — 배틀 FX 베이스가 아닌 탑 지도 예외

지시문은 `battle_field_fx_host.gd` 기반을 요청했으나, `BattleFieldFxScope`는
`begin_vertical_slice`(탑 진입)·이벤트 전투에서 `suspend_from_canvas`되고 다음 라운드
`reset_ball`까지 숨겨진다(`battle_fx_scope_contract_smoke` "map: hide and pause the scope").
층 전환 지도는 그 구간 안이므로 스코프 자식이면 비행이 보이지 않는다. 그래서 기존 탑
지도 호스트(`tower_scripted_event_currency_fx_host.gd` 등)와 같은 캔버스 직속 Node2D
(`top_level`, z 85)로 두고, 인벤토리 JSON에 `lifecycle_reviews`와 함께 등재했다.
씰 `verify_scope_exception`이 근거를 고정한다: 같은 캔버스에서 스코프 자식 컨트롤은
suspend 뒤 `is_visible_in_tree()==false`, E1 호스트는 true.

### 소유·프리웜·수명

- 소유자 = `battle_scene_drawer.gd`(RefCounted, 부트에 생성). PREDELETE에서 tear_down +
  detach + free.
- 부트 프리웜 = `battle_boot_resource_prewarm_controller._finish_runtime_perk_overlay_node_step`
  6단계(`< 7`). 첫 호출이 풀(불꽃 5·헤일로 4·꼬리 1) + 16² 오프스크린 SubViewport에
  실제 재질로 파티클 1개·헤일로 1개를 그리고(인스턴스 ADD 파이프라인 컴파일, GRT-042),
  다음 호출이 노드를 호스트로 되돌리고 숨긴 뒤 true. 비트 중 노드/리소스 생성 0.
- 드로우 패스 = `draw()`에서 `_draw_top_bar_over_screen_space_surface` 직후
  `_sync_floor_ember_charge_fx`(캐시 조회 + 딕셔너리 읽기, count 0이면 즉시 반환).
  띠 뒤 = 띠 위. 클립은 뷰포트 rect(GRT-045: `screen_clip_px` 프레임버퍼 픽셀 변환).
- tear_down: B 모델 경계(count 0 / 비활성 꼬리 끝), 배틀 씬 비표시 프레임
  (`suspend_runtime_perk_activation_fx`), 드로어 소멸. 스코프 그룹 밖이므로
  score/serve/reset의 registry teardown은 타지 않는다(지도 국면 전용 호스트).

## 접촉 파일

- 신규: `scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd`,
  `tests/fb25_e1_floor_ember_charge_fx_smoke.gd`, `tools/fb25_e1_floor_ember_visual_qa.gd`,
  `tools/run_fb25_e1_floor_ember_qa.ps1`, `tools/run_fb25_e1_floor_ember_fx_reverse.ps1`,
  `docs/qa_evidence/fb25_e1_floor_ember_fx_20260913/`.
- 수정: `battle_scene_drawer.gd`(+45), `battle_boot_resource_prewarm_controller.gd`(+7/-2),
  `battle_boot_resource_prewarm_smoke.gd`(+23, E1 부트 레그),
  `battle_fx_legacy_host_inventory.json`, CI/pre-push 락스텝(각 +1), 원장·아키텍처.
- 탑 flow 파일(`tower_ascent_flow_*`)·B 파일은 손대지 않았다.

## 씰과 게이트 (모두 격리 트리, 래퍼 exit 기준)

- `run_smoke_tests.ps1 -Tests res://tests/fb25_e1_floor_ember_charge_fx_smoke.gd`:
  `FB25_E1_CHECKS checks=78 failures=[]`, `Smoke summary: PASS=1 FAIL=0 TOTAL=1`, exit 0.
  레그: (a) 모델 픽스처 count 3 — t별 비행체/헤일로/배지 9지점, 궤적(현 위 볼록·착지 직전
  근접·도착 헤일로), 자연 완료 뒤 활성 0 (b) 스킵 뒤 비행 0·헤일로 1·0.25 s 뒤 0
  (c) `clear()` 경계 뒤 자식 활성 0·emitting false (d) HUD 없는 폴백 (e) LOD 타임라인 동일
  (f) 스코프 suspend 예외 근거 (g) 부트 6단계 + 드로어 소멸 시 호스트 free
  (h) 프로덕션 드로어 패스(B 픽스처 + 실제 `battle_scene_drawer`) — 비행·도착·종료·스킵·
  suspend 전부 드로우 패스를 통해 닫힘.
- 역방향 `run_fb25_e1_floor_ember_fx_reverse.ps1`: 도착 게이트 제거 사본 →
  `flights at t=0.77 expected 2 got 3` 외 10건 RED; 경계 tear_down 제거 사본 →
  `map boundary clear leaves 0 active children` 외 3건 RED. 두 레그 래퍼 exit 1 =
  의도 RED, 프로덕션 해시 불변, 래퍼 exit 0.
- `run_warning_scan.ps1 -Paths`(호스트·드로어·부트 컨트롤러·씰) 경고 0, exit 0.
- `run_headless_load_check.ps1`: passed, exit 0.
- `battle_boot_resource_prewarm_smoke`: `[E1BootPrewarm] host=1 flights=4 halos=4 tails=1 active=0`
  통과. 파일 전체는 기준선과 같은 8건 RED(runtime perk overlay prewarm 단계 계열,
  E3 보고와 동일 목록) + 이 트리에 없는 fb24_d 자산 캐시 환경 오류 — E1 귀속 실패 0.
  전체 부트 GREEN으로 부르지 않는다.
- `tools/verify_agent_harness.ps1`: ok (락스텝 CI=pre-push).
- `git diff --check`: 깨끗.
- Vulkan 실창 `run_fb25_e1_floor_ember_qa.ps1` 2020×1246(`content_scale` DISABLED):
  `charge_lift`(배지 불꽃 lit 576) / `charge_middle`(비행 2 + 도착 헤일로 1, 슬롯 1 점등,
  스프라이트 bbox lit 1538, 호스트 숨김 대비 변경 픽셀 3334) / `charge_end`(호스트 닫힘,
  타깃 3슬롯 lit) — `fb25_e1_floor_ember_visual_qa: ok captures=3 failures=[]`, exit 0.
  저장소엔 50 % PNG 3장(각 ≤ 1.33 MB)과 `capture_receipts.json`만 둔다.

## 임시 사항과 보고

- 오디오: E1은 소리를 내지 않는다(도착 큐 `play_starpoint_collect`는 B 소유). 전용 충전
  SFX는 사용자 제공 대기.
- 배지 origin은 B 영수증(`last_floor_ember_badge_anchor.center`) 그대로. QA 픽스처에서는
  charge 시점 지도에 명패가 그려지지 않아(B 캡처와 동일) 배지 자리에서 불꽃만 떠오른다.
  실플레이 확인 대기.
- 워크트리 캐시 씨딩 편차(80 GiB 예비)는 위 기록 참조. 후속 게이트에는 E3 잔여 + 이번
  95.7 MB가 남는다.
