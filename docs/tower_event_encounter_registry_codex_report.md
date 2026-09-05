# 배치 B — 이벤트 조우 등록·생산 설치·표시명 도달 보고

2026-09-05. 시작 기준 `642bc5e5f9f2303c40a15f872ae42ae5159d38cc`.
격리 트리 `D:\codex_tmp\bosspong_encounter_642bc5e`,
브랜치 `codex/b-event-encounter-registry-20260905`. 본 트리 편집·통합·푸시 없음.

## 구현과 소유자

- B1 `6059d765e`: `tower_event_encounter_catalog.gd`의 순수 등록부와 정적
  `resolve`, 부팅 스키마 검증, 별도 조우 표시명 번역표, 카탈로그 스모크.
- B2 `d25b4481d`: `tower_ascent_flow_state.gd::_create_scripted_event_node()`에서
  생성 직후 `node.set_encounter_resolver(TowerEventEncounterCatalog.resolve)` 설치.
  실제 리셋 함수 이름은 인계문의 `_reset_run_state`가 아닌 `_reset_runtime_state`다.
  리셋과 `restore_snapshot()` 모두 기존 노드를 유지한다.
- B3: `battle_draw_playfield_scene_context.gd::build()`가 **캐시된** flow의
  `get_event_combat_encounter()`에서만 표시명을 얻어 `boss_display_name`을 채운다.
  draw 중 flow 생성이나 조우 id 재조회 경로는 추가하지 않았다. 저작 문서와 기존
  `run_tower_scripted_event_visual_qa.ps1`의 `-EncounterCombat` 모드를 함께 갱신했다.

등록 스키마는 정확히 네 키다.

```gdscript
"sanjeok": {
    "encounter_id": "sanjeok",
    "display_name_key": "tower_ascent.encounter.sanjeok.name",
    "stage": 1,
    "variant": "podo",
}
```

`resolve`는 이 네 키에 번역된 `display_name`을 더한 독립 복사본을 반환한다.
미등록·공백 변형·대문자 id는 `{}`이며 기본값/첫 항목 폴백이 없다.
`_static_init()`이 `validate_registry()`를 실행하고 실패를 `push_error`로 노출한다.
반환 관례는 기존 descriptor 카탈로그와 같은 `{accepted, errors}`다.
결손/미지 키, 빈 id, 필드 타입, 등록 키와 id 불일치, 미지 표시명 키,
PORTED가 아닌 stage/variant 조합, 조우 번역 누락을 거부한다.

## 번역 단계

기존 Tower 표시명처럼 **view context 조립 전에** 현재 언어의 문자열을 만든다.
`tower_event_encounter_localization.gd::text()` → 조우의 `display_name` →
`battle_draw_playfield_scene_context` → `scoreboard_overlay_header_renderer.resolve_boss_name()`
순서다. 마지막 `LanguageSettings.translate_text()`는 이미 번역된 문구를 그대로
반환한다. 7개 언어 모두 이 헤더 호출을 실제 실행해 동일 문자열임을 검증했다.

| 언어 | 표시명 |
|---|---|
| ko | 산적 |
| en | Bandit |
| zh | 山贼 |
| ja | 山賊 |
| es | Bandido |
| pt-BR | Bandido |
| ru | Разбойник |

조우 번역표의 `get_missing_translation_locales()`는 한국어 키를 기준으로 검사하며
빈 배열이다. 기존 전체 모달 번역표에는 이미 미번역 항목이 있어 이번 조우 이름의
소유자를 분리했다. 기존 번역표 수정은 남기지 않았다.

## 생산 경로와 반증

테스트는 `Flow.new()`로 생성된 **노드와 리졸버를 교체하거나 주입하지 않는다**.
기존 사제 descriptor의 텍스트를 재사용하는 임시 전투 선언만 테스트 메모리에 만든다.
`EVENT_REGISTRY`, 생산 descriptor 및 question pool에는 산적 이벤트를 남기지 않았다.
사용자 저작 대사·선택지·산적 이벤트 본체는 생성하지 않았다.

정상 실행:

```text
tower_event_encounter_install: path=boot accepted=1 reason=committed resolver_injected=0 node_replaced=0
tower_event_encounter_transition: encounter_id=sanjeok stage=1 variant=podo
tower_event_encounter_unknown: accepted=0 reason=unknown_event_encounter
tower_event_encounter_save: reentry_fields=31 snapshot_keys=55 pending_roundtrip=1 midcombat_identity=1
```

설치 **한 줄만 제거한** 역패치 원문:

```text
tower_event_encounter_install: path=boot accepted=0 reason=unknown_event_encounter resolver_injected=0 node_replaced=0
ERROR: boot: production resolver must accept sanjeok (reason=unknown_event_encounter)
Smoke summary: PASS=0 FAIL=1 TOTAL=1
WRAPPER_EXIT=1
```

등록 variant를 미등록 값으로 바꾼 반증:

```text
ERROR: TowerEventEncounterCatalog: invalid registry: ["sanjeok:unported_variant"]
[0] _static_init (res://scripts/tower_ascent/tower_event_encounter_catalog.gd:26)
Smoke summary: PASS=0 FAIL=1 TOTAL=1
WRAPPER_EXIT=1
```

표시명 연결을 제거하면 7개 언어의 생산 컨텍스트/헤더 검사와 복원 이름 검사
총 8개가 실패한다. 모든 역패치를 복구한 신규 3종 재실행은 아래와 같다.

```text
Smoke summary: PASS=3 FAIL=0 TOTAL=3
All Godot smoke tests passed.
WRAPPER_EXIT=0
```

일반 보스 역방향: 이벤트 전투 전·리셋 후·캐시된 flow 부재에서는 override가 비며,
달지/포도대장/각시탈 3종 모두 기존 변형 카탈로그 이름을 유지한다.

## 수용 기준 14종

작업 전 열은 별도 표기가 없으면 시작 HEAD의 소스/선행 A·C 계약 대조다.
이전 상태를 실제 전체 게임 실행으로 검증했다는 뜻은 아니다.

| # | 기준 | 작업 전 | 후보 결과 |
|---|---|---|---|
| 1 | 산적 id 해석 | 미등록 | 정확한 id, stage=1, podo, 번역명 |
| 2 | 미등록 id 거부 | A의 fail-closed 접점 | `{}`, 카드 거부 유지 |
| 3 | 스키마 검증 | 조우 등록부 없음 | 결손 4종·미지 3종·비PORTED 3종·빈 id 2종 등 거부 |
| 4 | 생산 설치/제거 RED | setter 호출자 없음 | 무주입 GREEN, 설치 제거 시 unknown RED |
| 5 | 부팅·리셋·복원 | 설치 없음 | 세 경로 모두 동일 생산 리졸버 |
| 6 | 기존 전투 전이 | A 주입 테스트 | 생산 match route가 stage=1/podo 전달 |
| 7 | 실창 포도대장 렌더 | 미검증 | 실제 렌더/제거 차분 2,223픽셀 |
| 8 | 실창 점수판 산적 이름 | 포도대장 이름 폴백 | 실제 헤더에서 산적 확인 |
| 9 | 일반 보스 이름 | 기존 카탈로그 | 3종 역방향 GREEN |
| 10 | 전투 저장 복원 이름 | 별도 이름 없음 | 스모크 및 실창 복원에서 산적 유지 |
| 11 | 저장 키 불변 | 31 / 55 | 31 / 55 유지 |
| 12 | SE1 확장점 불변 | 1 / 1 / 1 | modal / renderer / reentry 각각 1 |
| 13 | 1~8층 로스터 불변 | 선행 PORTED/standin 검증 | 로스터 파일 diff 0, 슬롯에 산적 없음 |
| 14 | 7개 로케일 | 산적 표시명 없음 | 7/7, 헤더 재번역 동일성 7/7 |

## 실창 증거 및 게이트

Vulkan Forward Mobile, NVIDIA RTX 5070, 실제 `main.tscn` 부팅 → 기존 이벤트
모달 도달 → 전투 선택 → production stage-transition loader → 포도대장 actor
→ production scoreboard header → 스냅샷 복원 후 같은 전이/헤더 순서를 통과했다.
그림/배경/스프라이트 교체는 하지 않았다. 새 QA 래퍼는 만들지 않았다.

- [포도대장 전투 캡처](../godot/.godot/codex_captures/tower_scripted_event/sanjeok_battle.png)
- [산적 점수판 캡처](../godot/.godot/codex_captures/tower_scripted_event/sanjeok_scoreboard.png)
- [복원 후 산적 점수판](../godot/.godot/codex_captures/tower_scripted_event/sanjeok_restored_scoreboard.png)
- [렌더 제거 반증 캡처](../godot/.godot/codex_captures/tower_scripted_event/sanjeok_without_actor.png)

실창 래퍼 최종 결과는 **exit=0**, serious error 0이다. 종료 시 아래의 잔여
ObjectDB 경고는 별도 한계로 남긴다. 최종 원문:

```text
Tower visual QA Godot priority verified: BelowNormal samples=380
tower_event_encounter_visual: podo_draw_calls=8 actor_removed_changed_pixels=2223 texture=res://assets/sprites/stage1/pododaejang/pododaejang_boss_defeat_8f_autosprite_v1_pro.png header_draw_calls=4 header_name=산적 name_rect=[P: (415.0, 245.9118), S: (189.0, 43.02941)]
tower_event_encounter_visual: windowed=1 vulkan=1 size=760x750 production_transition=1 podo_draw=1 scoreboard_name=1 restored_name=1
tower_event_encounter_visual: ok
Tower event-encounter Vulkan visual QA passed.
WRAPPER_EXIT=0
```

기존 래퍼의 부모 프로세스뿐 아니라 이 래퍼가 생성한 Godot 프로세스와 자식만
추적해 실행 중 `BelowNormal`을 재검증한다. 로그는 PID/타임스탬프별로 분리하며
호출자 우선순위는 `finally`에서 복원한다. 사용자 게임·에디터는 종료하지 않았다.

기존 12장 이벤트 시각 QA는 `exit=0`, 마지막 터미널 라인은 다음과 같다.

```text
Tower scripted-event Vulkan visual QA passed.
```

headless load와 최종 touched-path warning scan(9개 스크립트)은 각각 `exit=0`이다.

```text
[ApplicationQuitCoordinator] graceful headless shutdown complete
Godot headless load check passed.
Godot warning scan passed with no GDScript warnings.
```

`git diff --check` 통과. CI/pre-push 락스텝은 시작 **398/398**, 종료 **401/401**,
양쪽 차이 **0**. 신규 스모크 3종을 모두 등재했다. nightly 전체 실행은 하지 않았다.

## 형제 검사와 범위 밖 발견

신규 3종, `tower_event_combat_lifecycle`, `tower_ascent_scripted_event`,
`tower_scripted_event_shadow_portrait`, `tower_scripted_event_dialogue_line`,
`match_event_driver`, `match_flow_driver`, `scoreboard_overlay_renderer_budget`
스모크까지 **10개 통과**했다.

추가 형제 `scoreboard_hwangyeokjeon_scroll_smoke.gd`는 실패했다. 이름 연결 제거
전후에 **동일한 10개 오류, 차이 0**을 재현했다. 기존 파일/테스트는 변경하지 않았다.
오류 범주는 붓글씨 OFL 파일, 이전 캐릭터 이름 기대값, core/캐릭터 portrait prewarm의
소스 문자열 단언이다. 이번 조우의 표시명·일반 보스 역방향 검사는 별도로 통과한다.

```text
Smoke summary: PASS=10 FAIL=1 TOTAL=11
WRAPPER_EXIT=1
SIBLING_ERRORS_BEFORE=10 WITHOUT_CHANGE=10 DIFF=0
```

초기 격리 환경에서는 원본 LFS 2,036개를 로컬 객체에서 해시 확인 후 복구했고,
동일 source MD5와 동일 `.import`를 가진 캐시 2,602개만 재사용했다. 남은 45개는
소스를 별도 임시 import 프로젝트에 복사해 생성했다. 본 프로젝트/사용자 캐시는
수정하지 않았고 캐시·임시 선언·이미지를 커밋하지 않았다.

고정: 조우 등록/생산 설치/표시명 전달/저장 및 일반 보스 역방향.
범위 밖: 산적 이벤트 저작, 산속 배경과 훅, 전용 스프라이트·패턴, 모달 초상.
별도 후속 후보: 기존 점수판 형제 10개 실패, 실창 종료 중 기존 의식 FX 호스트의
부모 제거 순서 문제, prewarm만 하고 부착되지 않은 독무 FX 호스트의 해제 누락.
이번 QA는 기존 해제 함수를 호출하고 안정된 부모 상태에서 정리한다. 관련 제품
소유자는 수정하지 않았다.

실창 QA에 남은 **미해결 경고**는 `ObjectDB instances leaked at exit`다.
verbose 로그에서 `RefCounted` 6개(각 reference count 0)를 확인했다. 최종 실행에는
Shader/RID 오류나 `resources still in use` 오류가 없다. 래퍼 통과를
누수 0 보증으로 확대하지 않는다. 신설 headless 스모크 3종은 별도의
`expect-zero-object-leaks` 게이트를 통과한다. 부팅에서 관찰된 기존
`WritheEmberMaterial` preset/`baekrin_mount_skill_pillar_renderer` 미등록 경고도
이번 범위 밖이며 수정하지 않았다.

차단: 격리 후보 구현·요구된 래퍼 검증·항목별 커밋에는 없음.
미검증: 전체 nightly, 모든 게임 경로, 장시간 자연 플레이, 본 트리 통합 후 수용.

검증 원문은 `D:\codex_tmp\encounter_b_*.log` 및
`godot/.godot/codex_captures/tower_scripted_event/evidence/`에 보존한다.
본 트리는 작업 중 `9d5817bfe`까지 진행됐음을 별도로 관찰했다. 후보의 검증
기준은 시작 HEAD와 이 격리 브랜치의 세 커밋이며 본 트리 착지 증거가 아니다.
