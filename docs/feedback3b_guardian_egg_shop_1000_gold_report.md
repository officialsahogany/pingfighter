# FB3-B 수호령 알 상점 가격 변경 보고

2026-09-05. 격리 후보 구현 및 focused 검증 완료. 전체 경고 스캔은 아래의
기준선 폭화탄/폭렬화통 테스트 문제로 RED이며, 전체 nightly 또는 전투부터 상점까지의 수동 플레이 완료를 뜻하지 않는다.

## 작업 경계

- 브랜치: `codex/fb3b-egg-shop-1000-20260905`
- 기준선: `00168d495797fb9d4bf8d296c15c46cc0aea0b2d`
- 워크트리: `D:\codex_tmp\bosspong_fb3b_egg_shop_1000_00168d495`
- 기준선 추적 파일 17,666개 완전 체크아웃, `core.sparseCheckout=false` 확인.
- 본 트리 편집·통합·푸시 없음. 사용자 게임·에디터 종료 없음.
- 본 트리의 호환되는 임포트 캐시만 작업 트리에 씨딩했다. 초기 씨딩 2,231개/11.207 GiB,
  후속 source 및 `.import` SHA-256 일치 확인으로 368개/0.099 GiB와 필요한 폰트 캐시를 보충했다.
  마지막으로 등록된 다른 워크트리에서 같은 두 해시를 확인해 한미량 idle 캐시 1개와
  추가 43개(115,635,056 bytes)를 씨딩했고, 복사 후 artifact 해시 일치도 확인했다.
  서로 다른 소스의 캐시는 복사하지 않았고 headless import를 실행하지 않았다. `.godot`은 커밋 대상이 아니다.

## 정본 및 파생값 감사

프로덕션 정본은 `godot/scripts/tower_ascent/tower_ascent_tuning.gd:212`의
`SHOP_ACTIVE_ITEM_GOLD_PRICE_BY_ID["lingpet_egg"] = 1000` 한 곳이다.
소비자는 기존 `get_shop_active_item_gold_price("lingpet_egg")`를 계속 사용한다.

- 원가 → `TowerAscentShopInventory._item_stock()` → stock의 `base_price`/`price`.
- 카드·가격 툴팁·부족 안내 → `TowerAscentFlowEconomyProgress._build_shop_actions()`의
  `cost_gold`, `KEY_COST_GOLD {amount}`, `KEY_INSUFFICIENT_GOLD {required, shortfall}`.
- 구매 → 같은 owner의 `_execute_shop_purchase()` → run-state affordability,
  `TowerAscentNodeActionTransaction.apply_once()` 차감/지급, purchase history/feedback.
- 기존 재고 복원 → `_get_or_create_shop_inventory()`가 표시/구매 전에
  `normalize_existing_inventory_prices()`를 호출한다. 같은 inventory version의 구 가격도 재계산한다.
  재고/RNG 버전, 후보 구성 및 재추첨 정책은 변경하지 않았다.
- 판매 가격도 기존 원가 getter와 `SHOP_ACTIVE_ITEM_SELL_PRICE_RATIO`를 사용한다.

제거·치환 목록:

1. 프로덕션 원가표의 구 가격을 승인값으로 변경.
2. 기존 27종 가격 씰의 알 기대값을 `GUARDIAN_EGG_APPROVED_GOLD_PRICE`로 통합.
   이 **테스트 전용 독립 승인값**은 정본을 잘못 바꿨을 때 RED를 내기 위해 필요하다.
3. `docs/feedback12_batch2_codex_handoff.md:37`의 파생 가격 숫자를 위 getter 참조로 교체.
4. 상점/툴팁/부족 안내에는 별도 구 가격 리터럴이 없었다. 포맷 인자 경로 유지.

`700` 전체 검색 및 알 이름/ID와 가격의 결합 검색을 Godot `.gd`/`.tscn`/`.json`,
문서 `.md`, 관련 텍스트 대상으로 수행했다. 남은 알 관련 구 가격은 발행 지시문의 과거 판정/역방향
설명과 smoke의 **의도적인 구 저장 데이터 fixture**뿐이다. 좌표·시간·다른 품목 숫자는 변경하지 않았다.

## 상점 노출 경로 실측

**정상 경로가 존재한다. 새 노출 경로나 확정 진열 규칙을 만들지 않았다.**

`ActiveItemCatalog.CATALOG_ORDER` → `TowerAscentShopShelfBuilder.build_candidate_shelves()`
→ 해금 필터 → `LingpetItemOfferPolicy` → acquisition policy의 regular 후보
→ `TowerAscentShopInventory.build_inventory()`의 일반 상품 5개 추첨으로 연결된다.
알은 일반 후보이며 premium 전용이 아니다. 후보 포함은 매 상점 확정 진열을 의미하지 않는다.

실제 shelf 및 cached `LingpetEggRuntime.can_offer_egg_item()`을 호출한 씰:

- 영혼소환술 접근권 없음: 후보 제외.
- 접근권 있음: static fallback과 cached 실제 runtime 양쪽에서 후보 포함.
- 아이템 해금 차단, 주니어 자동 제공 리그, 이미 알이 부화 중인 상태: 후보 제외.
- 소스상 추가 runtime 조건은 별도 부화 lifecycle 차단, 획득 컷인,
  pending/active overflow 선택, 비어 있지 않은 수호령 카탈로그다.
  이 추가 transient 상태들의 개별 전이는 이번 가격 씰에서 재검증하지 않았다.
- 영혼소환술 접근권은 cached Tower flow의 `has_soul_summoning()` 또는 runtime perk level로 판정한다.
  이번 정상 후보 fixture는 후자를 사용했다.

후보/재고 주입 없는 실측: node=`fb3b-normal-shop`, seed=`3`, stock=`regular_4`.

| 층 | 알 원가 | 실제 진열 가격 |
| --- | ---: | ---: |
| 1 | 1000 | 1000 |
| 2 | 1000 | 1100 |
| 5 | 1000 | 1464 |

알 전용 층 제한은 없다. **1,000금은 1층 기준 원가**이며 기존
`round(base * 1.10^(floor-1))` 층별 할증을 유지했다.
복주머니(capsule)는 알 확정 판매와 다른 무작위 상품이다. 그 후보에도 같은 접근 정책이 적용되며,
가격은 별도 `TEMP_PHASE_C_SHOP_CAPSULE_PRICE`를 따른다. 복주머니 가격을 알 원가로 바꾸지 않았다.

## 7로케일 및 씰

`ko`, `en`, `zh`, `ja`, `es`, `pt-BR`, `ru` 모두 실제 economy action의 이름·가격·부족 안내와
실제 구매 결과 문구를 호출했다. 각 locale 자체의 포맷 키 및 인자 치환을 검사한다.
기존에 빠져 있던 `KEY_SHOP_PURCHASED` 6개 번역을 추가하여 한국어 fallback을 없앴다.
한국어 가격·부족 안내·구매 완료 문구의 엠대시 부재도 확인했다. 다른 상점 문구 전체의 번역 완료를 뜻하지 않는다.

`godot/tests/tower_shop_item_price_table_smoke.gd`의 4레그:

- `:292` 정본 == 독립 승인값.
- `:307` 실제 상점 action 표시 가격, 7로케일 포맷.
- `:386` 실제 경제 transaction owner의 차감/구매 기록.
- `:411` 999 거부(차감·지급 없음), 1000 성공(잔액 0, 알 1개 지급).
- 추가 `:454` 정상 후보/추첨 실측, `:502` 구 가격 재고 복원 후 표시·구매 재가격화.

구매 씰은 실제 경제 owner와 run state/transaction을 쓰며, active-item 지급 경계만 fake registry로
격리한다. 일반 후보 씰과 아래 캡처는 강제 진열 shelf를 사용하지 않는다.

정방향 및 최종 복구 후 wrapper exit **0**:

```text
fb3b_egg_seal: constant PASS
fb3b_egg_seal: display_7_locales PASS
fb3b_egg_seal: debit PASS
fb3b_egg_seal: boundary_999_reject_1000_accept PASS
fb3b_egg_seal: normal_offer_route PASS
fb3b_egg_seal: cached_price_refresh PASS
tower_shop_item_price_table_smoke: ok
Smoke summary: PASS=3 FAIL=0 TOTAL=3
All Godot smoke tests passed.
```

역방향은 **프로덕션 원가 항목만** 구 가격으로 임시 변경했다. 같은 테스트 wrapper exit **1**:

```text
fb3b_egg_seal: constant FAIL
fb3b_egg_seal: display_7_locales FAIL
fb3b_egg_seal: debit FAIL
fb3b_egg_seal: boundary_999_reject_1000_accept FAIL
ERROR: floor-1 guardian egg card must display the canonical 1000-gold price
ERROR: guardian egg purchase must debit the canonical 1000 gold exactly once
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

직후 정본을 복구하고 위 3개 smoke를 다시 통과시켰다. 테스트를 정본과 함께 낮추지 않았다.

## 검증 결과와 캡처

- focused smoke: 가격표 + `tower_ascent_shop_node_smoke.gd` + `tower_ascent_node_modal_shell_smoke.gd`, **3/3 PASS**.
- 변경 `.gd` 4개 focused warning: **4/4, exit 0**, `Godot warning scan passed with no GDScript warnings.`
- headless load: **exit 0**, `[ApplicationQuitCoordinator] graceful headless shutdown complete`,
  `Godot headless load check passed.`
- `git diff --check`: **exit 0**.
- 가격표 smoke는 기존 CI `.github/workflows/godot-ci.yml:207`과
  pre-push `godot/tools/run_pre_push_checks.ps1:211` 양쪽에 등록돼 있다.
  전체 등록 smoke ID 집합도 양쪽 **379개, 차집합 0**으로 확인했다. 목록 변경 없음.
- 초기 전체 warning: 당시 3,893개 대상 중 900..1350 chunk에서
  `online_match_renderer.gd:7`의 `hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean.png`
  `.ctex` 누락으로 실패했다. 해당 script/source/import는 기준선과 diff가 없다.
  source SHA-256은 본 트리 `AA8C9B92...BDB6A35`, 후보 `F452BB40...FD5E917`로 달라
  본 트리 캐시를 안전하게 재사용할 수 없었다. 다른 워크트리의 호환 캐시를 찾아 보충한 뒤
  해당 구간을 통과했다. 무관한 자산 소스는 덮어쓰지 않았다.
- **최종 전체 warning: 기준선 RED, exit 1**. 3,894개 대상으로 다시 실행하여 0..1800 구간 통과,
  1800..2250 chunk에서 아래 기존 테스트의 누락 상수 참조로 fail-loud 종료했다.
  - `active_item_pokhwatan_rebrand_smoke.gd:51` 등: `POKHWATAN_PROJECTILE_PATH`,
    `POKHWATAN_IMPACT_STAMP_PATH`, `POKHWATAN_EXPLOSION_STYLE`, `JINROE_TAN_EXPLOSION_STYLE`.
  - `active_item_throw_dynamite_renderer_smoke.gd:27` 등: `POKRYEOL_HWATONG_*` 6개 상수.
  - 두 테스트 및 관련 grenade/dynamite renderer, grenade explosion drawer 등 5개 파일은
    `git diff --quiet HEAD -- <exact paths>` **exit 0**으로 기준선과 동일함을 확인했다.
    이번 가격/문구 변경으로 생긴 회귀가 아니다. 이 별도 수리 범위는 수정하지 않았다.
  - terminal: `gd_warning_scan: checked 2250/3894`,
    `Godot warning scan emitted an error despite exit code 0` (wrapper exit 1).
  - 2250 이후 전체 scan, nightly 전체 실행은 완료하지 않았다. 전체 warning GREEN으로 보고하지 않는다.
- 임포트 metadata가 가리키는 artifact 중 호환 donor를 찾지 못한 2개는 미씨딩 상태로 남겼다:
  `smasher_ghost_smashing_cutin_sheet`의 ASTC variant와 `viper_chaos_impact_burst_imagegen_v3`.
  이번 focused/load/Vulkan 경로는 이를 요구하지 않았다.

[최종 상점 실창 캡처](../godot/.godot/codex_captures/fb3b_guardian_egg_shop/fb3b_guardian_egg_shop_1000_gold_1456x1086.png)

- Godot 4.6.2, Vulkan 1.4.325 / Forward Mobile / NVIDIA GeForce RTX 5070, **1456×1086**.
- 정상 inventory → 실제 economy action → production modal/card renderer → 실제 window framebuffer.
  알은 네 번째 카드에 이름·아이콘·1000금으로 표시된다. 직접 이미지 확인 완료.
- wrapper exit **0**, `fb3b_guardian_egg_shop_visual_qa: normal_shelf seed=3 floor=1 cost=1000 text=1000 금화`,
  `fb3b_guardian_egg_shop_visual_qa: vulkan=ok`, `FB3-B guardian egg shop Vulkan visual QA passed.`
- PNG SHA-256: `368b971467dd42846aa77ab23ccb7f2da51b9dd94749ee57ae5422996114eb5a`.
- 로그: `.godot/codex_logs/fb3b_guardian_egg_shop_visual_qa_44428_20260904202349081.log`.
- 재현: `godot/`에서 `./tools/run_fb3b_guardian_egg_shop_visual_qa.ps1 -GodotExe <Godot console exe>`.
  wrapper는 `-AllowDuringPlay`, BelowNormal 확인, PID/시각별 로그, finally priority 복원을 포함한다.
  캡처/로그는 해당 워크트리에 보존되며, 재현 코드만 추적한다.
- 제한: 정상 후보와 production 화면을 연결한 targeted QA다. 실제 플레이 저장 파일의 전투·이동·상점
  전체 흐름을 수동 조작한 캡처나 7언어 전체 화면의 시각 검수는 아니다.
