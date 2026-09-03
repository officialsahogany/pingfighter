# 지시문 회귀수리 0903 배치 R5-A4 — 메인메뉴 앰비언트 베이크 반쪽-랜딩 (원자 착지 14파일)

- 발행: 관제탑 2026-09-03. 기준 HEAD `42370a2de` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a4_<HEAD7>`
  (브랜치 `codex/r5a4-main-menu-ambient-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.

## R5-A 통합 배치는 해체했다. 이 배치가 그 A4다

R5-A(4군 50테스트)는 착지 불가로 판정됐고, 그 격리 트리는 삭제됐다.
브랜치 `codex/r5a-half-landed-group1-20260903` 은 기준 커밋 `b5ef6917e` 를 그대로 가리키며
커밋이 없다. **A2 의 3-way 병합 결과는 소실됐다.** A1·A2·A3 는 별도 재설계한다.

4군 중 A4 만 완결에 가까웠다(대상 4/4, 형제 유지, 잔여는 실창 캡처 하나).
그래서 단독 배치로 재발주한다.

**A4 후보는 손실되지 않았다.** 관제탑이 확인한 결과 14파일 전부가 본 트리 WIP 로 살아 있다.
격리 트리에서 다시 만들 수 있다.

## 확정 진단 — 관제탑이 직접 검증했다. 다시 조사하지 마라

HEAD 의 `godot/scripts/ui/main_menu_ambient.gd` 에는 리팩터가 요구하는 심볼이 **하나도 없다.**
반면 커밋된 씰 2종은 그 심볼을 이미 단언하고 있다. 전형적인 GRT-031 이다.

| 심볼 | HEAD 출현 | 본 트리 WIP 출현 |
|---|---|---|
| `BAKED_VIGNETTE_TEXTURE` | **0** | 2 |
| `BAKED_MASK_DATA` | **0** | 4 |
| `MainMenuAmbientState` | **0** | 5 |
| `MainMenuAmbientProjection` | **0** | 26 |

죽어 있는 커밋된 씰 2종(둘 다 워크트리 **clean**, 즉 테스트 수정 없이 소유자만 착지하면 GREEN):

- `tests/main_menu_ambient_state_smoke.gd:85`
  `_expect(ambient_source.find("var _ambient_state: MainMenuAmbientState") >= 0, ...)`
- `tests/main_menu_ambient_vignette_smoke.gd:43`
  `_expect(build_body.find("return BAKED_VIGNETTE_TEXTURE") >= 0, ...)`

나머지 대상 2종은 워크트리본이 필요하다(리터럴이 새 `.res` 에 묶여 있다).

- `tests/main_menu_ambient_mask_data_smoke.gd` — HEAD 는 옛 세대 값을 기대한다.
- `tests/main_menu_ambient_projection_smoke.gd` — `_clipped_line_to_rect` 위임을 본다.

### 런타임 이득이 테스트 숫자보다 중요하다

HEAD 의 `main_menu_ambient.gd` 는 **런타임에 비네트를 래스터화하고 이미지를 스캔한다.**
리팩터는 그것을 오프라인 베이크(`.res` + fog PNG 3장) 소비로 바꾼다.
즉 이 배치는 테스트 4건 복구가 아니라 **GRT-003·GRT-042 위반 제거**다. 그 관점으로 검증하라.

## 착지할 14파일 (원자 단위)

본 트리에서 복사한다. 8개는 tracked-dirty, 6개는 untracked 다.

```
M   godot/scripts/ui/main_menu_ambient.gd
M   godot/scripts/ui/main_menu_ambient_projection.gd
M   godot/scripts/ui/main_menu_ambient_state.gd
M   godot/scripts/ui/main_menu_ambient_mask_data.gd
M   godot/assets/ui/main_menu/main_menu_ambient_masks.res      (216,754 -> 325,810 바이트)
M   godot/tools/bake_main_menu_ambient_masks.gd
M   godot/tests/main_menu_ambient_mask_data_smoke.gd
M   godot/tests/main_menu_ambient_projection_smoke.gd
??  godot/assets/ui/main_menu/main_menu_fog_left.png    (+ .import)
??  godot/assets/ui/main_menu/main_menu_fog_lower.png   (+ .import)
??  godot/assets/ui/main_menu/main_menu_fog_right.png   (+ .import)
```

### ★쪼갤 수 없는 이유

`main_menu_ambient_mask_data_smoke.gd` 가 **새 `.res` 소속 픽셀 수를 리터럴로 못 박는다.**

| | HEAD (옛 세대) | 워크트리 (새 세대) |
|---|---|---|
| letter_mask 크기 | 127890 (1015x126) | **153700 (580x265)** |
| orb_mask 크기 | 88350 (285x310) | **171600 (220x780)** |
| letter 유효픽셀 | 29480 | **49623** |
| orb 유효픽셀 | 15372 | **30428** |

스크립트와 자산을 다른 커밋으로 나누면 어느 쪽이든 RED 다. **한 커밋이어야 한다.**

fog PNG 3장은 커밋된 어떤 코드도 참조하지 않는다(관제탑 grep 확인). 이 배치 없이는 영영 죽은 자산이다.

## 요구

1. **후보 구성.** 현재 HEAD 에서 격리 트리를 만들고 위 14파일을 본 트리에서 복사하라.
   14개 전부 SHA-256 대조표를 내라(본 트리본 기준).
2. **전/후 표.** 대상 4종 + 대조군 `main_menu_ambient_visual_smoke`(현재 GREEN, 유지되어야 함).
   **HEAD 에서의 실패 원문을 4건 모두 인용하라.** 위 진단과 다르면 거기서 멈추고 보고하라.
3. **런타임 이득 계측.** 리팩터 후 메인메뉴 진입 경로에 런타임 이미지 스캔·비네트 래스터화가
   남아 있지 않음을 증명하라. 소스 단언이 아니라 **콜드 진입 실측**으로 HEAD 대비 수치를 내라.
   프리웜/베이크 소비가 드로우 핫패스에 들어가지 않았는지도 함께 본다.
4. **형제 회귀.** `main_menu_*` 접두 스모크 전수 + 부팅/로딩 소유자 스모크. 신규 RED 0 을 표로.
   (`main_menu_ambient` 계열은 CI 집중 목록 밖 = 나이틀리 전용이므로 CI 락스텝은 불변이어야 한다.
   불변임을 comm 대조로 증명하라.)
5. **실창 캡처 — 이것이 R5-A 가 남긴 유일한 공백이다.** 전용 래퍼가 없다. **만들어라.**
   `-AllowDuringPlay` 명시 선언, 검증된 BelowNormal 우선순위, PID/타임스탬프 고유 `--log-file`,
   `finally` 에서 호출자 우선순위 복원. 메인메뉴 1장을 수용 해상도로 캡처해 첨부하라.
   UI-009 기준으로 안개 3장과 비네트가 크롬을 침범하지 않는지 눈으로 본다.
6. **LFS 상태 보고.** `godot/assets/**/*.png` 는 `.gitattributes` 에서 LFS 대상이다.
   fog PNG 3장이 후보 트리에서 실바이트인지 포인터인지 보고하라(각 파일 첫 64바이트).
   **너는 스테이징하지 않는다.** 관제탑이 착지 시 LFS 필터를 경유해 처리한다.
   `.res` 는 LFS 대상이 아니다(일반 blob 확인).
7. **`.import` 수화.** 격리 트리에서 `.ctex` 부재로 RED 가 나면, 소스 해시가 동일한 기존 격리
   트리의 import 캐시를 **작업 트리에만** 공급하고 그 사실을 보고하라. 후보 manifest 에 넣지 마라.
   에디터가 열려 있는 동안 헤드리스 `--import` 를 돌리지 마라.
8. **표준 게이트.** 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 352 불변.
9. **커밋하지 말 것.** 격리 브랜치에 두고 파일 목록을 보고한다.

## 수용 기준

- 대상 4/4 GREEN, 대조군 유지, 형제 신규 RED 0.
- HEAD 실패 원문 4건 인용, 위 진단과의 일치 여부 명시.
- 런타임 이미지 스캔·래스터화 제거의 **실측** 증거.
- 실창 캡처 1장 + 그 캡처를 만든 새 래퍼의 경로와 `-AllowDuringPlay` 선언 라인.
- 14파일 SHA-256 대조표, fog PNG 3장의 LFS 형태 보고.

## 보고 형식

14파일 대조표 / 전후 표와 HEAD 실패 원문 / 런타임 계측 / 형제 회귀 표 / 캡처와 래퍼 / LFS 보고 / 격리 후보 tip.
