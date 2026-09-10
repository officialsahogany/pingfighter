# S6 후보 검수 판정 — 수용. 착지는 HEAD 의존 폐포 결손 수리 뒤 (관제탑)

작성: 관제탑 2026-09-11. 대상 브랜치 `codex/autosave-s6-run-end-discard-20260911`, tip **`ec3d5323d`**. 기준 `9c44dfecf`.

선행: [S6 지시문](tower_run_autosave_s6_run_end_discard_codex_directive.md), [후보 보고서](tower_run_autosave_s6_implementation_report.md).

## 판정 요약

**수용. 반송 없음.** 지시문의 요구를 전부 지켰고, 설계 판단도 옳다.

**착지는 보류한다.** 후보와 무관한 **HEAD 의존 폐포 결손**이 헤드리스 로드를 RED 로 만든다. 후보가 그것을 우회하지 않고 멈춘 판단이 옳다. §3 참조.

---

## 1. 계약 준수 — 관제탑이 코드로 확인

| 요구 | 확인 |
|---|---|
| **폐기 시점 = 확인** | `_confirm_run_settlement` 안에서 `_settlement_state.confirm()`·`_finish_vertical_slice()` **앞**에 폐기가 들어간다 |
| **`_finish_vertical_slice` 미사용** | 넣지 않았고 그 이유를 코드 주석에 남겼다. "인자가 있으면 전투 진입이고 퇴화된 지도 도착도 처리한다" |
| 확인 전 보존 | 정산 **진입** 시점에는 지우지 않는다. 확인 전 강제종료는 여전히 종료 화면으로 재개된다 |
| **승리도 덮는다** | 패배·표준 클리어 teaser 확인·재클리어 descend·진엔딩이 전부 공통 확인을 지난다 |
| **되살아남 방지** | S1 의 tombstone·세대 barrier 재사용. **store·codec 무변경.** 삭제 요청이 coalescing 대기 슬롯을 대체하고 그 receipt 를 superseded 로 만든다 |
| 기록 보존 | 기록은 정산 **진입**에서 확정되고 폐기는 확인 시점이라 순서가 맞다. 해금·도감·설정 파일 해시를 삭제 전후와 새 reader 프로세스에서 대조 |
| 실패 처리 | 정산을 활성 유지하고 재시도 문구 표시. 같은 receipt 재사용. **시간 초과를 성공으로 간주하지 않는다** |
| 메인 스레드 비차단 | `await tree.process_frame` 루프. 예산은 생산 `DRAIN_TIMEOUT_MSEC` 4000ms 에서 유도 |
| 문구 | 7언어. 한국어 기본, 엠대시 없음 |
| 씰 비공허 | 양성 writer 200 / reader 52 / supervisor 9, 전부 `failures=[]`. **역레그 8종 × off/on = 16회 전부 wrapper exit 1** |
| 가시 검증 | 실창 Vulkan 3장. 폐기 후 메뉴에 **이어하기가 없다** |

### 1.1 지시문이 요구하지 않았는데 후보가 한 것

**늦은 코루틴이 다음 런을 끝내지 못하게 막았다.**

```gdscript
var discard_owner := _settlement_discard
var run_id: String = _run_state.get_run_id()
var discarded := await _discard_settlement_save()
if discard_owner != _settlement_discard or run_id != _run_state.get_run_id():
    return
```

`_reset_runtime_state` 가 대기 객체를 교체하고, await 복귀 시 **객체 동일성과 run ID 를 함께** 재검사한다. 지시문에 없던 방어이며 정확하다.

### 1.2 "삭제"의 실제 의미

파일을 물리적으로 지우는 것이 아니라 **S1 의 영속적 논리 폐기**다. tombstone 세대가 주 파일과 `.last_good` 을 함께 무효화하고, 뒤늦은 같은 런 저장은 `run_deleted` 로 거절된다.

**사용자가 보고한 증상에는 이것으로 충분하다.** 새 프로세스의 생산 reader 가 그 런을 반환하지 않으므로 이어하기가 뜨지 않는다. 다만 착지 보고에는 "파일이 사라진다"가 아니라 이 표현을 쓰라.

---

## 2. 관제탑 지적 2건 — 반려 사유 아님

### 2.1 소유자 아님의 두 갈래가 비대칭이다

```gdscript
if not is_instance_valid(source) or not source.is_inside_tree(): return true
...
if tree.current_scene != source: return _fail("not_current_scene")
```

**트리 밖이면 성공(`true`), 다른 장면이면 실패(`false`).** 둘 다 "실사용 슬롯의 소유자가 아니다"인데 결과가 갈린다. `true` 쪽은 **지우지 않고 런을 끝낸다.**

생산에서는 정산 확인이 살아 있는 장면 입력에서 오므로 위험이 낮다. 다만 지시문 §6 이 "실패를 성공으로 표시하지 마라"고 했으니 **그 `true` 가 왜 실패가 아닌지 한 줄로 적어라.** 코드를 바꾸라는 것이 아니다.

### 2.2 말줄임 표기

신규 문구 중 en·es·pt-BR·ru 4건이 `…`(U+2026)를 쓴다. 한국어·중국어·일본어는 깨끗하다.

기존 코드베이스에도 `…` 가 24건 있어 관행이 섞여 있고, 규칙의 주어는 한국어 카피이며 **한국어는 위반이 없다.** 형제 카탈로그(`mystic_dice_localization.gd`, `perk_fusion_localization.gd`)는 전 로케일에서 ASCII 점을 쓴다. **일관성 참고이며 반려 사유가 아니다.**

---

## 3. ★착지 차단 — HEAD 의 의존 폐포 결손 (후보 무관)

후보가 "기준 커밋에 `main_menu_ink_cloud_mask.tres` 가 없다"고 보고했다. **관제탑이 재검사했고 사실이다.**

```
git cat-file -e HEAD:godot/assets/ui/main_menu/main_menu_ink_cloud_mask.tres
  → fatal: exists on disk, but not in 'HEAD'

git status --porcelain godot/assets/ui/main_menu/
  ?? main_menu_ink_cloud_mask.png
  ?? main_menu_ink_cloud_mask.png.import
  ?? main_menu_ink_cloud_mask.tres
```

그런데 **커밋된 스크립트가 그것을 preload 한다.**

```
godot/scripts/ui/main_menu_reveal_effect.gd:9
  const InkCloudData := preload("res://assets/ui/main_menu/main_menu_ink_cloud_mask.tres")
```

도입 커밋은 **`9ee50162e`(배치 MT-B)** 다. 관제탑이 `git log -S` 로 확인했다.

### 3.1 판정

**GDScript 는 `preload` 를 컴파일 시점에 해석한다.** 클린 체크아웃에서 메인 메뉴가 파싱되지 않는다. 본 트리에서는 미추적 파일이 디스크에 있어 전 게이트가 GREEN 으로 보인다.

**`c43806ff7` → `db7080ba7` 사고와 같은 계열이다.** 그 사고 뒤 관제탑이 축 8(의존 폐포 HEAD 검사)을 세웠는데, 메뉴 배치들이 그 축을 통과하지 않고 착지했다.

관제탑이 MT-B 이후 메뉴 배치 접촉 스크립트의 폐포를 전수 검사했다. **결손은 이 한 건뿐이다.**

### 3.2 조치

- **S6 의 결함이 아니다.** 후보는 메뉴 자산을 건드리지 않았고, 기준 HEAD 에서 동일하게 실패한다.
- **후보가 임시 보충으로 캡처를 얻고 그 사실을 명시한 처신이 옳다.** 보충 파일은 커밋 전에 제거했고 본 트리 WIP·마스크 PNG 를 가져오지 않았다.
- **소유자가 수리한다.** 자산 세 파일(`.tres`·`.png`·`.png.import`)의 착지이며 PNG 는 LFS 대상이다. `reference_landing_lfs_pointer_import_failure` 의 함정을 피해야 한다.
- 수리 뒤 S6 의 헤드리스 로드를 재실행하고 착지한다.

---

## 4. 착지 절차 (해소 후)

검수 시점 드리프트 4커밋(`9c44dfecf` → `dbd6ccee1`). **S6 코드 경로와 충돌 0.**

| 경로 | 본 트리 더티 | 방법 |
|---|---|---|
| 생산 `.gd` 3종, 신규 씰·fixture, 도구 2종 | 없음 | 신규/그대로 |
| **`docs/godot_module_ownership_ledger.md`** | **★더티** | 임시 인덱스. 착지 후 작업본에 재병합 |
| **`docs/godot_port_architecture.md`** | **★더티** | 동일 |
| CI/pre-push 2종, `.gitattributes` | clean | 착지 직전 재확인 |
| `docs/qa_evidence/autosave_s6_20260911/**` 74건 | 없음 | **PNG 3장이 LFS 필터 대상**이다. `.gitattributes` 행과 함께 착지하고 포인터 선행 기록을 피하라 |

`.tmp/s6_validation/**` 와 `godot/.godot/codex_logs/**` 는 **후보 커밋에 없다.** 관제탑이 `git show --name-only` 로 확인했다. 착지 대상이 아니다.

**검수는 8축으로 한다.** 경로 집합 · 제외 대상 부재 · 형제 항목 계수 · **blob SHA 대조** · §8 전제 재검사 · 생산 진입점 관통 · 형제 씰 전제 파손 여부 · **의존 폐포 HEAD 검사**.

## 5. 남은 상태

- **§3 은 S6 보다 우선한다.** 클린 체크아웃에서 메인 메뉴가 뜨지 않는 상태다.
- `tower_ascent_run_settlement_smoke` 의 통화 행 4건은 선재 번역 불일치다. 후보가 기준 비교로 전후 동일함을 보였다. S6 범위 밖.
- 하네스 선재 RED 2건, 본 트리 Ponk 선재 RED 유지. 모두 S6 범위 밖.
