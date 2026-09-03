# 지시문 R5-A4 수정1 — 원자 범위 재정의: 14 → 30파일 (환격전 메인메뉴 리브랜딩 전체)

- 발행: 관제탑 2026-09-04. 기준 HEAD `a213c10dd` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a4_rev1_<HEAD7>`
  (브랜치 `codex/r5a4-rev1-main-menu-hwangyeokjeon-20260904`).
- 선행 후보 `codex/r5a4-main-menu-ambient-20260903` tip `93a03ef1f` 위에서 이어가도 된다.
- 금지: 본 트리 편집·통합·**푸시**. 사용자 실창·에디터 종료 금지.
- **격리 브랜치에는 커밋하라**(9/3 규약 변경). 반송돼도 커밋본이 남아야 다음 배치가 잇는다.

## 반려를 수용한다. 범위를 잘못 잡은 것은 관제탑이다

REJECTED 판정이 옳았다. 집중 5/5 와 진입 `-23.31%` 를 얻고도 실화면이 깨진 것을 그대로 보고한 것,
그리고 `main_menu_flow_smoke` 5단언 실패를 근거로 착지를 막은 것이 정확했다.

**놓친 단서는 관제탑에게 있었다.** 마스크 치수가 letter `1015x126 -> 580x265`,
orb `285x310 -> 220x780` 로 바뀐 것을 내가 지시문에 직접 적어 놓고도, 그것이
**소스 아트가 교체됐다는 뜻**임을 따라가지 않았다. 마스크는 배경에서 굽는다.
치수가 바뀌면 배경이 바뀐 것이다. 14파일은 그 원자의 일부였다.

## 확정된 의존 사슬

```
bake_main_menu_hwangyeokjeon_artwork.py
  -> lingpia_main_menu_bg_no_logo.png        (기반 배경)
  -> main_menu_hwangyeokjeon_title_lockup_a.png   (환격전 금박 락업 + 幻擊戰 편액)
  -> main_menu_hwangyeokjeon_gold_frame_layer.png (18px 인셋 금니 테두리)
  -> main_menu_hwangyeokjeon_banner_text_layer.png (R8 이전 호환용 투명 스텁)
  -> main_menu_hwangyeokjeon_artwork_manifest.json (해시·박스·시드 봉인)
  -> lingpia_main_menu_bg_logo.png           (합성 최종 배경)

bake_main_menu_ambient_masks.gd
  reads main_menu_hwangyeokjeon_title_lockup_a.png   <-- TITLE_LAYER_PATH:8
  -> main_menu_ambient_masks.res

main_menu_ambient.gd  consumes  main_menu_ambient_masks.res + fog PNG 3종
main_menu_flow_smoke  asserts   새 타이틀 좌표(한글 1000,140 / 편액 제외 1340,100 / 귀문 틈 광원)
```

옛 배경 위에 새 마스크 좌표를 얹으면 정확히 이번에 관측된 화면이 나온다.

## 원자 30파일

`M` 8 / `??` 22. 하나라도 빠지면 어느 쪽이든 RED 다.

```
M   docs/main_menu_hwangyeokjeon_gate_artwork_handoff.md
M   godot/assets/ui/main_menu/lingpia_main_menu_bg_logo.png          [LFS]
M   godot/assets/ui/main_menu/lingpia_main_menu_bg_no_logo.png       [LFS]
M   godot/assets/ui/main_menu/main_menu_ambient_masks.res            (일반 blob)
??  godot/assets/ui/main_menu/main_menu_fog_left.png    (+ .import)  [LFS]
??  godot/assets/ui/main_menu/main_menu_fog_lower.png   (+ .import)  [LFS]
??  godot/assets/ui/main_menu/main_menu_fog_right.png   (+ .import)  [LFS]
??  godot/assets/ui/main_menu/main_menu_hwangyeokjeon_artwork_manifest.json
??  godot/assets/ui/main_menu/main_menu_hwangyeokjeon_banner_text_layer.png  (+ .import)  [LFS]
??  godot/assets/ui/main_menu/main_menu_hwangyeokjeon_gold_frame_layer.png   (+ .import)  [LFS]
??  godot/assets/ui/main_menu/main_menu_hwangyeokjeon_title_lockup_a.png     (+ .import)  [LFS]
M   godot/scripts/ui/main_menu_ambient.gd
M   godot/scripts/ui/main_menu_ambient_mask_data.gd
M   godot/scripts/ui/main_menu_ambient_projection.gd
M   godot/scripts/ui/main_menu_ambient_state.gd
M   godot/tests/main_menu_ambient_mask_data_smoke.gd
M   godot/tests/main_menu_ambient_projection_smoke.gd
M   godot/tests/main_menu_flow_smoke.gd
??  godot/tests/main_menu_hwangyeokjeon_artwork_smoke.gd  (+ .uid)
M   godot/tools/bake_main_menu_ambient_masks.gd
??  godot/tools/bake_main_menu_hwangyeokjeon_artwork.py
??  godot/tools/main_menu_hwangyeokjeon_live_pixel_qa.gd  (+ .uid)
```

### 참고 캡처는 확정본만 (관제탑 판정)

`docs/references/` 에 미추적 캡처 28장 42.2MB 가 있다. 그 경로는 **LFS 대상이 아니라**
원본 blob 으로 영구 편입된다. 중간 리비전(R7·R7.1·R7.2·R8)은 넣지 않는다.
**R8.1 확정 세트만** 담는다.

```
docs/references/main_menu_hwangyeokjeon_r81_blank_banners_idle_1920.png
docs/references/main_menu_hwangyeokjeon_r81_blank_banners_opening_1920.png
docs/references/main_menu_hwangyeokjeon_r81_blank_banners_fog_t10_1920.png
docs/references/main_menu_hwangyeokjeon_r81_blank_banners_capsule_460.png
docs/references/main_menu_hwangyeokjeon_r81_blank_banners_crop.png
```

나머지 23장은 삭제하지 말고 그대로 둔다. 처분은 관제탑이 따로 판정한다.

## 요구

1. **후보 재구성.** 현재 HEAD 에서 격리 트리를 만들고 위 30파일 + 확정 캡처 5장을 본 트리에서
   복사하라. 전수 SHA-256 대조표를 내라(본 트리본 기준).
2. **형제 12/12.** `main_menu_*` 전수를 돌려 12/12 를 증명하라. 특히 `main_menu_flow_smoke` 의
   5단언이 새 좌표에서 통과해야 한다. 통과하지 못하면 **그 단언이 요구하는 짝 파일을 찾아 보고하라.**
   범위를 임의로 넓히지 말고 무엇이 더 필요한지만 보고한다.
3. **신규 씰 실행.** `main_menu_hwangyeokjeon_artwork_smoke` 를 돌려 매니페스트·레이어 4종의
   해시/박스 봉인이 실제 자산과 일치하는지 확인하라.
4. **베이커 재현성.** `bake_main_menu_hwangyeokjeon_artwork.py` 를 고정 시드로 재실행해
   커밋 대상 산출물과 바이트 동일한지 확인하라. 다르면 그 사실과 차이를 보고하고
   **자산은 본 트리본을 정본으로 삼아라**(베이커를 맞추는 것은 별도 배치다).
5. **Vulkan UI-009 재판정.** 확정 참고 `main_menu_hwangyeokjeon_r81_blank_banners_idle_1920.png`
   와 실제 캡처를 나란히 놓고 판정하라. 금박 락업·편액·금니 테두리·귀문 틈 광원·안개 3종·
   "문을 두드려 귀문을 연다" 카피 위치가 모두 확정본과 일치해야 한다. 불일치는 좌표까지 지명하라.
6. **진입 성능 재측정.** 30파일 기준으로 `attach + _ready()` 를 다시 재라.
   14파일 때의 `-23.31%` 가 배경 교체 후에도 유지되는지가 판단 근거다.
   새 배경은 2.5MB 급이므로 첫 GPU 업로드 비용을 따로 보고하라.
7. **LFS 형태 보고.** `godot/assets/**/*.png` 는 LFS 대상이다. 커밋된 인덱스에서
   각 PNG 가 포인터인지 확인하고 첫 64바이트를 보고하라. `.res` 와 `.json` 은 일반 blob 이다.
8. **표준 게이트.** 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 352 불변.
   `main_menu_hwangyeokjeon_artwork_smoke` 의 CI 등재 여부는 **판단만 하고 등재하지 마라**
   (락스텝 변경은 관제탑 소관).
9. **격리 브랜치에 커밋하라.** 파일 목록과 tip 을 보고한다.

## 수용 기준

- `main_menu_*` 12/12 GREEN, 신규 아트 씰 GREEN.
- 확정 참고본과의 픽셀 판정 일치. 불일치 시 좌표 지명.
- 30파일 + 캡처 5장 SHA-256 대조표, PNG 전부 LFS 포인터 확인.
- 진입 성능 수치와 첫 GPU 업로드 비용.
- 베이커 재현성 결과(일치 / 불일치 + 차이).

## 보고 형식

원자 대조표 / 형제 12/12 표 / 아트 씰 결과 / 베이커 재현성 / Vulkan 비교 판정 / 성능 / LFS 보고 / 후보 tip.
