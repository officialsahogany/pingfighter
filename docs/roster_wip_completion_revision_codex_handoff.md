# 지시문 반송 — 로스터 WIP 완결 커밋 `4f05acbbe` 회귀 수정

발행: 2026-09-02 관제탑. 대상: `4f05acbbe` "feat(lingpet): complete Hwangyeokjeon
roster WIP" 작성자. 본 트리 `d:\main\bosspong` 에서 작업한다(WIP 완결 지시문과 동일).
현재 HEAD = `4f05acbbe`.

## 먼저 — 요구한 두 결함은 해소됐다

- **CI 등재 씰 `lingpet_egg_runtime_smoke` GREEN.** 이 브랜치에서 계속 RED 였던
  씰이다. `LingpetCatalog` 직접조회 0, 로스터 자산 190개 추적 편입 확인.
- **`lingpet_hatch_randomization_smoke` GREEN.** 기대식을
  `LingpetCurrentProfile.ENHANCEMENT_*_CAP` 에서 파생시켜 리터럴을 없앤 것,
  정확히 요구한 형태다(GRT-054).

그 위에서 회귀 전수를 돌렸다. `lingpet_*`/`guardian_*` 씰 **167개 중 PASS=153,
FAIL=14**. 14건을 1건씩 `4f05acbbe~1` 에서 생산값을 복원해 대조하고 반증 검증까지
걸었다. 결과: **커밋 원인 6 · 선재 6 · 환경 2**. 아래는 커밋 원인 6건만이다.

## ★P0 — `bool(null)` 로 드로우 설정이 매 프레임 통째로 죽는다

`godot/scripts/lingpet/lingpet_egg_runtime.gd:3757`

```gdscript
	var companion_visible: bool = bool(companion_visible_override)
	if companion_visible_override == null:
		companion_visible = _companion_body_presence_resolver.is_visible_for_draw_from_surface(...)
```

`companion_visible_override: Variant = null` 인데 **null 가드보다 위에서**
`bool(null)` 을 부른다. GDScript 4 에는 null 을 받는 `bool` 생성자가 없어
`Invalid call. Nonexistent 'bool' constructor.` 로 **함수가 그 자리에서 중단**되고
타입 기본값 `{}` 가 반환된다.

오버라이드를 넘기지 않는 유일한 생산 호출부가 `draw_topdown_mount_base()` 다.
그리고 같은 커밋이 백린의 `mount_presentation_model=topdown` 을 켰다. 즉
**라이브에서 백린 탑다운 탑승이 빈 드로우 설정으로 그려지고**(가시성·알파·스킬
플래시·애니메이터 전부 소실) 매 드로우 프레임 스크립트 에러를 뿜는다.

씰 `lingpet_topdown_mount_render_smoke` 는 **CI 등재**이며, PASS 라인은 전부
초록인데 러너가 `SCRIPT ERROR` 를 실패로 승격해 잡아냈다(공허 GREEN 방지 장치가
작동한 사례, GRT-040).

**수정**: null 경로에서 `bool(...)` 을 아예 평가하지 마라.

```gdscript
	var companion_visible: bool = false
	if companion_visible_override == null:
		companion_visible = _companion_body_presence_resolver.is_visible_for_draw_from_surface(...)
	else:
		companion_visible = bool(companion_visible_override)
```

같은 커밋이 추가한 나머지 두 선택 인자도 같은 패턴이 없는지 전수 확인하라.
씰은 손대지 마라 — 씰이 옳다.

## ★P1 — 산왕호령 전용 후면 포효 포즈가 사라졌다

`godot/scripts/lingpet/lingpet_catalog.gd:991-992`

로스터 경로 일괄 교체가 monkeyring 의 `companion_*` 키를 **전부** 하나의 범용
시트로 접었다.

```
"companion_strike": ".../hwangyeokjeon_roster_v1/monkeyring/monkeyring_companion_25f.png",
"companion_cast":   ".../hwangyeokjeon_roster_v1/monkeyring/monkeyring_companion_25f.png",
```

전용 시트 `monkeyring_companion_wild_roar_cast.png` 는 `.import`·manifest 와 함께
**HEAD 에 여전히 추적 중**이다(3개 파일). 즉 자산을 은퇴시킨 게 아니라 배선만
끊겼다. 라이브에서 산왕호령 시전 중 컴패니언이 idle/walk/strike 와 같은 범용
시트를 그린다.

**수정(의도가 유지라면)**: `companion_cast` 를 전용 시트로 되돌려라. 아트 작업
불필요. `companion_strike` 도 같은 붕괴를 겪었으니 함께 판단하라.

**의도가 통합이라면** 한 줄 교체로 끝나지 않는다. 씰의 `CAST_PATH` 와 "5x5 256px
시트" 치수 단언(1280x1280 → 960x960)을 함께 고치고, 고아가 된 전용 시트 3종을
은퇴시켜야 한다. **이건 계약 변경이니 먼저 회신하라.**

## P2 — 스테일 씰 4건 (생산은 옳다, 씰 문구만 갱신)

리브랜딩이 의도대로 됐는데 씰이 옛 문자열을 찾는 경우다. **생산 코드를 되돌리지
마라.**

| 씰 | 고칠 곳 |
| --- | --- |
| `lingpet_gatling_burst_skill_smoke.gd:155` | `ends_with("volty_gatling_burst_skill_icon.png")` → `..._icon_hwangyeok_v2.png` |
| `lingpet_one_guardian_roster_smoke.gd:196` | `find("감옥")` → `find("진옥")` |
| `lingpet_soul_clone_skill_smoke.gd` | Lv.N 기준 문구 → N성 표기 기준으로 |
| `lingpet_unlock_loadout_v3_2c_smoke.gd` | 백린 2액티브 슬롯이 의도된 계약이므로 기대값 1 → 2 |

부수 확인: 개틀링 씰의 자산 존재 루프가 아직 은퇴 예정 `..._icon.png` 와 그
manifest 를 고정한다. `_hwangyeok_v2` 용 manifest 는 배송되지 않았다. 둘 중 하나로
정리하라.

## P2 — 신규 씰이 CI 락스텝 밖이다

`guardian_spirit_skill_rebrand_smoke.gd` 가 신설됐고 통과하는데
`.github/workflows/godot-ci.yml` 과 `godot/tools/run_pre_push_checks.ps1`
**어디에도 없다**(현재 327/327). 리브랜딩 회귀를 막을 유일한 씰이 게이트 밖이면
의미가 없다. 두 목록에 같은 위치로 등재해 락스텝을 328/328 로 맞춰라.

## ★수치 승인 누락 — 회신 요구

WIP 완결 지시문은 이렇게 못박았다. "수치 변경은 관제탑 승인 사항이니 의도와 근거를
회신하라." 회신 없이 다음이 착지했다.

| 상수 | 이전 | 현재 | 배율 |
| --- | --- | --- | --- |
| `ENHANCEMENT_PATROL_DEFENSE_STACK_CAP` | 0.08 | 0.48 | **6배** |
| `ENHANCEMENT_FLIGHT_APPEARANCE_CAP` | 0.30 | 0.48 | 1.6배 |

씰을 상수 파생으로 고친 것은 옳지만, 그 때문에 **씰이 어떤 값이든 통과한다.**
수치 자체의 타당성은 씰이 못 잡는다. 방어율 캡 6배는 체감이 크게 달라지는
변경이다. **의도·근거·밸런스 검토 결과를 회신하라.** 관제탑이 판단해 확정하거나
되돌린다. 그때까지 이 값은 잠정이다.

## 이건 네 책임이 아니다 — 반송 대상에서 제외

같은 스윕에서 RED 였지만 `4f05acbbe~1` 에서도 동일하게 RED 였음을 확인했다.
**건드리지 마라.** 별도 정리 캠페인 대상이다.

- 선재 6: `lingpet_permanent_collection_surface`(1수호령 상한 vs 2수호령 픽스처),
  `lingpet_runtime_vector_resolver`(소스텍스트 단언 스테일),
  `lingpet_main_egg_overflow`(빌더 스테일),
  `guardian_enhance_modal_time_freeze`·`guardian_enhance_recurrence_open_flow`·
  `guardian_enhance_buff_apply`(전부 탑 등정 플래그/픽스처 드리프트)
- 환경 2: `lingpet_rail_card_permit_visual_qa`,
  `lingpet_static_front_dismiss_visual_qa` — 창이 필요한 픽셀 캡처 도구를
  헤드리스 러너가 돌려서 나는 `Parameter "t" is null` 이다. 코드 결함 아님.

## 완료 기준

P0·P1 해소, P2 씰 4건 갱신, 신규 씰 락스텝 등재, 수치 회신.
표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load,
CI/pre-push 락스텝 무손실, `git diff --check`) + P0 는 실창 확인(백린 탑다운 탑승에
스크립트 에러 0, 컴패니언이 실제로 그려짐).

착지 후 관제탑이 피드백19 CF(수호령 3성 압축)를 그 위에 얹는다. **CF 재조정본
`ae2a54240` 은 구 WIP 스냅샷 `dba4c1fff5e86244` 기준이라 그대로는 못 쓴다** —
관제탑이 새 HEAD 기준으로 3-way 재조정하니 카탈로그를 추가로 흔들지 마라.

## 추기 (9/2) — 회신된 수치 근거 "+0.08 × 6스택 = +0.48 의도 유지" 는 코드와 맞지 않는다

완결 보고에 실린 근거를 `4f05acbbe~1` 과 HEAD 의 상수·수식으로 대조했다.

| 상수 | 이전 | 현재 |
| --- | --- | --- |
| `ENHANCEMENT_PATROL_DEFENSE_BONUS` (스택당) | 0.04 | **0.08** |
| `ENHANCEMENT_PATROL_DEFENSE_STACK_CAP` | 0.08 | **0.48** |
| `LingpetEnhancementBuffStore.MAX_DEFENSE_STACKS` | **2** | 2 |
| `ENHANCEMENT_FLIGHT_APPEARANCE_BONUS` (스택당) | 0.05 | **0.08** |
| `ENHANCEMENT_FLIGHT_APPEARANCE_CAP` | 0.30 | **0.48** |
| `LingpetEnhancementBuffStore.MAX_MOBILITY_STACKS` | 6 | 6 |

1. **방어 최대 스택은 6이 아니라 2다.** "0.08 × 6" 은 기동 스택 수를 방어에 잘못
   적용한 것이다. 이전 설계는 스택당 0.04 × 2 = 0.08 = 캡으로 **자기일관**했다.
   현재는 스택당 0.08 × 2 = 0.16 인데 캡이 0.48 이라, 캡의 나머지 0.32 는 강화로는
   영원히 못 채우고 **부화 헤드스타트(`headstart × CAP`)로만** 채워진다. 캡의 의미가
   "강화 천장" 에서 "헤드스타트 천장" 으로 바뀌었다.
2. 스택당 방어 단가도 0.04 → 0.08 로 **조용히 2배** 올랐다. 보고에 없다.
3. 비행 등장은 0.08 × 6 = 0.48 로 내부 일관하지만, 스택당 0.05 → 0.08 은 **+60%** 다.
4. **문서화된 의도가 0.08 이다.** `docs/lingpet_hatch_randomization_slice_plan.md:227-230`
   이 `DEFENSE_STACK_CAP=0.08`, `hatch_defense = headstart*0.08` 을 기록하고,
   튜닝 노트가 "방어 천장 +0.08 은 base 0.27 기준 상대 +30% 라 **의도와 맞다**" 고
   적어 뒀다. 이걸 넘는 것은 버그 수정이 아니라 **밸런스 변경**이다.

실효 수치(기저 방어 0.30, 헤드스타트 0.5 기준):

| | 이전 | 현재 |
| --- | --- | --- |
| 부화 헤드스타트 기여 | +0.04 | **+0.24** (6배) |
| 강화 2스택 기여 | +0.08 | +0.16 |
| 합계(캡 적용) | **+0.08** | **+0.40** (5배, 헤드스타트 1.0 이면 +0.48 = 6배) |
| 비행 등장 합계(캡 적용) | +0.30 | +0.48 (1.6배) |

**요구**: 방어 4개 상수·비행 2개 상수를 문서화된 값(0.04/0.08, 0.05/0.30)으로
**되돌려라.** 관제탑이 다른 값을 승인하기 전까지 그것이 기준이다. 되돌리면 완결
커밋의 신규 씰 `_verify_defense_and_appearance_tuning`(`+0.48` 리터럴 2개)도 같이
고쳐야 한다 — 리터럴이 아니라 상수 파생으로.

밸런스 상향이 정말 필요하다고 보면 **별건 제안**으로 올려라: 어떤 체감 문제를 풀려는
것인지, 왜 헤드스타트가 강화보다 커야 하는지, 방어율 0.70 근처(0.30+0.40)가 회피
인터셉트 밸런스에서 허용되는지. 그 판단은 관제탑과 사용자의 것이다.
