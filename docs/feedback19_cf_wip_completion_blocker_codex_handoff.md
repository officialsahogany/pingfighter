# 지시문 — 수호령 로스터/리브랜딩 WIP 완결 (CF 착지의 유일한 잔여 차단물)

발행: 2026-09-01 관제탑. 기준 HEAD `ab7e03a18`.
대상: 본 트리 `d:\main\bosspong` 의 **미커밋 WIP 작성자**.
CF 후보 `codex/feedback19-cf-guardian-3star-20260901` tip `ae2a54240` 는 검수·게이트를
모두 통과했고, 착지를 막는 것은 이 WIP 하나뿐이다.

## ⚠️ 작업 범위 — 이 지시문만 예외다

다른 배치와 **반대**다. 대상 WIP 는 격리 워크트리가 아니라 **본 트리에만 미커밋
상태로 존재**하므로, 이 작업은 **본 트리 `d:\main\bosspong` 에서 직접 수행한다.**
격리 워크트리를 새로 파면 그 WIP 도, 미추적 로스터 자산도 거기엔 없다
(`docs/untracked_reference_gap_audit.md`).

지키라:

- 본 트리의 더티/미추적 WIP 는 **보존**한다. `git reset`·`checkout`·`clean`·`stash`·
  광역 `restore`·광역 `add -A` 금지. 편집은 초점 헝크로.
- 스테이징은 **정확한 경로/헝크만**. 커밋은 로컬까지, **푸시 금지**.
- CF 후보 브랜치 `codex/feedback19-cf-guardian-3star-20260901` 은 **건드리지 마라**.
  리베이스도 금지다. 착지는 관제탑이 한다.
- 착수 전에 아래 "카탈로그 스냅샷 대조" 해시를 먼저 확인하고, 다르면 편집하지 말고
  **즉시 회신**하라.

## 무엇을 확인했나

CF 를 WIP 위에 병합해(82개 파일, **충돌 0건**) 표준 게이트를 실제로 돌렸다.
CF 자체 씰은 GREEN 이고, 같은 배치의 다른 15개 씰도 GREEN 이다.

```
feedback19_guardian_star_compression_smoke: ok RAW_MAX=3 CURVE=ENDPOINT+0.44
  TABLES=73 NAMES=32 ICONS=30 HATCH=16000 SPRING_E2E=RAW+BONUS_ONCE
  SAVE=4,5->3 EFFECTIVE=5 SLOTS=2 LOCALES=7
Smoke summary: PASS=15 FAIL=1 TOTAL=16
```

RED 는 3개이고 **셋 다 CF 범위 밖, 전부 이 WIP 소유**다. 아래가 그 증거다.

## RED 1 — `lingpet_hatch_randomization_smoke` (신규·수치)

**진범: WIP 가 밸런스 상수를 올리고 씰을 갱신하지 않았다.**

`godot/scripts/lingpet/lingpet_current_profile.gd` (WIP 더티, CF 범위 밖):

| 상수 | HEAD | WIP |
| --- | --- | --- |
| `ENHANCEMENT_PATROL_DEFENSE_STACK_CAP` | 0.08 | **0.48** |
| `ENHANCEMENT_FLIGHT_APPEARANCE_CAP` | 0.30 | **0.48** |
| `ENHANCEMENT_MOBILITY_SPEED_CAP_PCT` | 30.0 | 30.0 (동일) |

관측값이 정확히 새 상수로 설명된다. 헤드스타트 0.5 × 0.48 = 0.24,
기저 방어 0.300 + 0.24 = **0.540** — 씰이 뱉은 값과 일치한다.

```
ERROR: hatch defense headstart should raise patrol defense by its share of
       the +0.08 cap (expected 0.340, got 0.540)
ERROR: hatch defense plus enhancement defense should share the +0.08 cap
       (expected 0.380, got 0.700)
ERROR: flight mobility headstart plus enhancement mobility should share the
       +0.30 appearance bonus cap (expected 0.600, got 0.780)
```

**요구**: 방어 캡 6배·비행 등장 캡 1.6배 인상이 의도라면 씰의 기대식과 문구를
새 상수에서 파생시켜라(리터럴 금지, GRT-054). 의도가 아니라면 상수를 되돌려라.
어느 쪽이든 **수치 변경은 관제탑 승인 사항**이니 의도와 근거를 회신하라.

## RED 2 — `lingpet_egg_runtime_smoke` (**CI 등재 씰 · HEAD 에서 이미 RED**)

이 씰은 CF 이전에 이미 깨져 있다. 자산과 무관한 단언으로 증명한다.

```
씰 요구: lingpet_egg_runtime.gd 안에 "LingpetCatalog" 등장 = 0
HEAD=3   워크트리=3   CF가 이 파일을 건드림=0
```

즉 브랜치 `fix/plaza-lingpet-egg-full-roster-test` 는 **구현보다 테스트가 먼저
커밋된 상태**다. HEAD 카탈로그의 `hwangyeokjeon_roster_v1` 참조는 **0건**인데
씰은 그 라우팅을 10회 단언한다. 로스터 자산도 HEAD 에 **미추적**이다
(`tracked_at_HEAD=0`, 워크트리에만 존재).

실패 16건 전부 로스터 라우팅·`.import` 그리드/VRAM·위임 리팩터(프로필,
body-presence resolver)·아이콘 경로 계약이며 **성급 관련은 0건**이다.

**요구**: 이 CI 씰을 GREEN 으로 만드는 것이 이 WIP 의 완결 조건이다. 구체적으로
(a) `lingpet_egg_runtime.gd` 의 `LingpetCatalog` 직접조회 3건 제거,
(b) 로스터 자산 추적 편입 + `.import` 그리드/VRAM 계약 충족,
(c) companion draw 의 skill runtime surface / body-presence resolver 위임.
⚠️ 로스터 자산은 현재 미추적이라 격리 워크트리에서는 조용히 비어 보인다
(`docs/untracked_reference_gap_audit.md`). 반드시 추적 편입까지 한 단위로 처리하라.

## RED 3 — `localization_coverage_smoke` (CI 미등재 · 선재 RED)

HEAD 판본으로 되돌려 돌린 반증 레그에서도 **동일하게 대량 RED** 였다. 기존
다국어 미배선(무공/신화 아이템/런타임 퍽 zh·ja·en 등)이 원인이며 CF 가 이 씰에
가한 변경은 이름 2줄 교체뿐이다.

```
- var labels := ["해골장막"]
+ var labels := ["백골궁수진", "백골호신진"]
```

**요구**: 이 씰은 별도 다국어 캠페인 소관이다. WIP 완결 조건에 넣지 않는다.
다만 `滑步 재충전 12% 감소` 처럼 **용어만 치환되고 문장은 한국어로 남는**
런타임 조합 문자열이 다수 관측됐으니, 리브랜딩 치환기를 건드린다면 이 조합
경로를 함께 보라.

## 완결 기준

RED 1 과 RED 2 를 해소하고, 리브랜딩을 **완결된 커밋**으로 정리해 회신하라.
그 커밋이 들어오는 즉시 관제탑이 CF `ae2a54240` 을 그 위에 얹어 착지시킨다.

⚠️ 카탈로그 스냅샷 대조: 관제탑이 잡고 있는 WIP 판본은
`lingpet_catalog.gd` sha256 앞 16 = `dba4c1fff5e86244` (129,384 바이트) 이다.
그 사이 WIP 가 바뀌면 CF 재조정본을 다시 떠야 하니 **먼저 알려라**.

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load,
CI/pre-push 락스텝 무손실, `git diff --check`)를 요구한다.
