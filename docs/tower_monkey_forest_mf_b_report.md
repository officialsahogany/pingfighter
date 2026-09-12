# MF-B 원숭이 이벤트 전투 후보

현재 rev2 기준 HEAD: `63845dfd351c0e177822e45727ef0e2b331bf412`.
브랜치: `codex/tower-monkey-forest-b-20260912`.
격리 트리: `D:\codex_worktrees\tower-monkey-forest-b-20260912`.
본 트리 편집·통합·푸시 없음. 착지는 관제탑 담당이다.

## MF-B rev2 (2026-09-13)

기존 격리 트리에서 요청한 브랜치로 복귀하고, 원래 기준 `11ff0a545` 이후의
3+1 커밋을 산적 전투 착지 `63845dfd3` 위로 리베이스했다.

| 경계 | 이전 SHA | 리베이스 SHA |
|---|---|---|
| B-1 | `51b28fc499694385a3e29765b95414be3e2a0b89` | `7a11b72254651da44142c46c8e57d10740f2fab2` |
| B-2 | `e41d282d904bcfb2e20e40a8f35c5416db6b2697` | `91fb7260cb51122f2dca580323dc7740e175d766` |
| B-3 | `d045f35d3a2b12992bb9fb69245cbb9657169e73` | `c3426c855a4bd26a79a87d55c690cd14cc72c4a5` |
| rev1 | `0f30450b2dcf45c2f2903dabde23e1091356a128` | `e25f6357dfcd3435391c95139fe0489d4f2b878e` |

B-2 충돌은 산적의 기존 훅에서 `tower_event_combat_identity.gd`로 위임하도록
해결했다. 공용 모듈은 각 identity의 `skill_variant`와 `route_legacy_deps`를
호출하고, ball 속도 상한·플레이어 반사·방어 반환은 선택된 이벤트 state를 사용한다.
산적의 boss-hit 방망이강타와 원숭이의 effects 기반 포효는 각 state가 계속 소유한다.
아트 적용·리소스 프리웜·라운드 정리는 두 전투의 기존 owner를 함께 유지한다.

공용 라우팅 씰은 같은 builder를 재사용하여 포도대장→산적→포도대장,
일반 Stage 2→원숭이→일반 Stage 2를 검사한다. selective builder 6종,
context-less legacy builder 3종, AI 복귀, incremental prewarm과 all-stage
cache-only 정리를 포함한다. stage/variant 저장 ID와 생산 scripted catalog는
유지했다. 원숭이 서술자는 여전히 테스트 override로만 주입하며 MF-A를 등록하지 않는다.

산적의 HUD 생산자도 전수 자동 발견에 들어오므로 쿨다운 스모크에 실제 boss-hit
시전 adapter와 산적 effects deps를 추가했다. 16보스/42스킬 가운데 시간 레일은
37개이며 원숭이 2장·산적 1장은 무접촉 6프레임에 각각 정확히 0.1초 진행한다.

rev2 원본 증거: `D:\codex_tmp\mf_b_rev2_evidence_20260913`.
파일 해시와 명령·판정은 `qa/tower_monkey_forest_mf_b_rev2_evidence.json`에 기록한다.

| rev2 게이트 | 실제 결과 | 출력/근거 |
|---|---|---|
| 포커스 검사 | exit 0, PASS=18 FAIL=0 | `focused.log`: 저장 경로 probe 1개 + 저장소 smoke 17개 |
| 원복 후 최종 포커스 | exit 0, PASS=3 FAIL=0 | `focused_final3.log`: 카드 전수·공용 전투 파이프라인·산적 방망이강타 |
| 자동 발견/무접촉 | GREEN | BOSSES=16 SKILLS=42 TIMED_SKILLS=37, 원숭이 CARDS=2 GREEN=true |
| 라운드/시전 취소 | GREEN | ROUND_PRESERVE=37, ROUND_RESET_EXCEPTIONS=1, ROUND_CAST_CANCEL=9 |
| 공용 라우팅/전투 | GREEN | pipeline assertions=190, shared_routes=6; 산적 assertions=70 |
| 산적 아트/맵 | GREEN | states=7 aliases=10, map layers=3, 일반 포도대장 reverse 유지 |
| 변경 41개 GDScript 경고 | exit 0, 경고 0 | `warning.log`: checked 41/41, serious 오류 0 |
| 헤드리스 로드 | exit 0 | `headless.log`: graceful headless shutdown complete |
| Vulkan 2020×1246 | exit 0 | `vulkan.log`: frames=10,11,12 projectiles=0,1,1, cards=2 |
| 일반 테마 복귀 | GREEN | 전체 테마와 leaf 6셀 changed_pixels=0; 핀한 renderer 2개는 새 기준에서도 동일 |
| 첫 노출 텍스처 | GREEN, MF-B 7개 텍스처 범위 | I/O/commit=0, cache ref 변경=0, unattributed=0 |
| 발견 경로 제거·산적 훅 제거 | 의도한 exit 1, FAIL=2 | `red_discovery_and_sanjeok.log`: 생산자 누락과 strike/복원 실패 검출 |
| 공용 원숭이 legacy 훅 제거 | 의도한 exit 1 | `red_shared_monkey_hook.log`: context-less 경로 3종의 선택·제외 단언 6개 실패 |
| 옛 release 셀 6 | 의도한 exit 1 | `red_release_frame6.log`: 프레임 10/11 단언 실패 |
| 스코프 diff | exit 0 | `git diff --check`; RED 상수/훅 원복 확인 |

모든 실행은 `-AllowDuringPlay` 저장소 래퍼를 사용하고 BelowNormal을 확인했으며,
고유 로그를 쓰고 호출자 우선순위를 복구했다. 임시 `override.cfg`로 검증용
`user://`를 `C:/Users/woduq/AppData/Roaming/CodexQA/mf_b_rev2_20260913`에 격리했다.
설정 파일은 검사 후 제거했으며 커밋하지 않는다. 본 트리의 편집기/게임은 조작하지 않았다.

리베이스 전 materialization 표시 2,176개(11,810,923,481 bytes)는 모든 실제
SHA-256이 HEAD LFS 포인터와 같았다. 내용 변경 없이 정확한 경로의 인덱스 stat을
갱신해 리베이스를 진행했다. 새 산적 원본 16개도 HEAD 해시가 일치하는 파일만
보충했다(총 복사 12,795,110 bytes, 새 ctex 복사 0). 기존 캐시와 원본은 보존했고
headless import는 실행하지 않았다. 초기 산적 PNG 오류와 저장 경로 probe의
ok-marker 누락은 `initial_focused.log`에 보존했으며 최종 검사는 둘 다 통과했다.

Vulkan의 프레임 10/11/12 캡처를 직접 확인했다. 기본 Stage 2 스킨 폴백이며
MF-ART 원숭이 시트의 최종 시각 수락이 아니다. 기존 `smasher_void_phantom_writhe`
preset/첫 프리웜 시간/ObjectDB 종료 경고는 남지만 심각 오류는 0이다.
nightly 전체와 독점 실플레이 성능 게이트는 미실행이다. 최종 후보는
`review_pending`이며 착지·통합·푸시 권한은 관제탑에 남는다.

## MF-B rev1 (2026-09-13)

부모는 `d045f35d3a2b12992bb9fb69245cbb9657169e73`이다. 같은 격리 브랜치에서
카드 전수 발견과 투척 프레임만 보완한다. 아래 기존 MF-B 기록은 rev0의 증거다.

- 전수 스모크의 탐색이 `scripts/stages/stage*`에 한정되어 Tower 원숭이가 빠졌다.
  `scripts/tower_ascent`의 실제 HUD 생산자도 탐색하고, 발견된 두 카드에 초기 대기,
  진행률, 라운드 잔량 보존, 시전 재충전, 시전 취소, 무접촉 생산 업데이트를 적용한다.
  시전과 무접촉 검사는 `BattleEffectsUpdateController`의 원숭이 deps를 사용한다.
- 파초미끄럼 준비 0.45초·회복 0.30초는 유지한다. attack의 **0-based 셀 0..10**을
  준비 중 재생하고, **셀 11 진입에 투사체 1개 생성**, 셀 11..15를 회복 중 재생한다.
  기존 스폰 시점의 셀 6을 셀 11로 옮겼다. 16셀 전체 재생과 프레임별 투사체 수를 검사한다.
- MF-ART attack 후보를 읽기 전용으로 확인했다. 4×4 시트의 셀 10까지 바나나가
  그려져 있고 셀 11부터 사라진다. MF-ART 자산을 이 브랜치로 승격하지 않는다.

rev1 원본 로그·캡처: `D:\codex_tmp\mf_b_rev1_evidence_20260913`.
최종 게이트 결과와 파일 해시는 `qa/tower_monkey_forest_mf_b_rev1_evidence.json`에 기록한다.

| rev1 게이트 | 실제 결과 | 출력/근거 |
|---|---|---|
| 수정 전 카드 전수 | exit 0, 원숭이 미포함 | `cooldown_baseline.log`: BOSSES=14 SKILLS=39 |
| 수정 후 포커스 3종 | exit 0, PASS=3 FAIL=0 | `focused_final2.log`: BOSSES=15 SKILLS=41, CARDS=2 GREEN=true |
| 무접촉 생산 업데이트 | GREEN | BOSSES=15 TIMED_SKILLS=36, 원숭이 2장 각각 6프레임에 0.1초 감소 |
| 라운드/시전 취소 | GREEN | ROUND_PRESERVE=36, ROUND_RESET_EXCEPTIONS=1, ROUND_CAST_CANCEL=8 |
| 투척 생산 파이프라인 | exit 0 | before_frame=10 before_projectiles=0 release_frame=11 release_projectiles=1 |
| 변경 5파일 경고 검사 | exit 0, GDScript 경고 0 | `warning.log`; 출력 보완한 2파일은 `warning_final2.log`로 재검증 |
| 헤드리스 로드 | exit 0 | `headless.log`: graceful headless shutdown complete, load check passed |
| Vulkan 2020×1246 | exit 0 | `vulkan_wrapper.log`: frames=10,11,12 projectiles=0,1,1 |
| 발견 경로 제거 반증 | 의도한 exit 1 | `red_discovery.log`: Tower event producer 미발견 검출 |
| 이전 release 셀 6 반증 | 의도한 exit 1 | `red_release_frame6.log`: 프레임 10/11 경계 단언 2개 실패 |
| 스코프 diff | exit 0 | `git diff --check` |

반증의 임시 상수 6은 11로 원복했다. 최종 재검증은 변경 후 소스에서 실행했다.
Vulkan의 세 캡처는 `monkey_banana_frame10_held.png`, `monkey_banana_frame11_release.png`,
`monkey_banana_frame12_recovery.png`이며 화면에서 바나나의 생성과 단일 개체 유지를 확인했다.
기본 스킨 폴백 캡처이므로 MF-ART 원숭이 시트의 최종 런타임 시각 수락을 뜻하지 않는다.
nightly 전체와 독점 실플레이 성능 게이트는 이 rev1에서 실행하지 않았다.

Vulkan 종료의 기존 ObjectDB leak 경고는 남고 래퍼의 심각 오류는 0이다.
헤드리스 로드는 기존 `user://tower_run_save.cfg.last_good`를 `combat_node_encounter`로
거절·quarantine한 로그를 냈다. 사용자 저장 영역은 추가 조작하지 않았다.
기존 격리 트리의 에셋 materialization 변경은 그대로 보존하고 rev1 커밋에서 제외했다.

## 커밋 경계

1. B-1: 인카운터·도착 시 불씨 영수증·정글 테마/측정 좌표·진입 프리웜·나무 원숭이 억제.
2. B-2: 선택적 스킨 6역할·별도 스킬 상태와 HUD 2장·실제 draw/update/physics/cleanup 라우팅.
   이 커밋의 상태 소유자는 로드 가능한 인터페이스와 HUD를 제공한다.
3. B-3: Lv.1 바나나/포효 동작·공용 투사체 추출·16셀 재생·생산 경로 씰·검증 보고.

최종 SHA 3개는 제출 응답과 `git log -3 --reverse --format='%H %s'`에 남긴다.
검증 대상은 세 커밋을 모두 적용한 최종 후보이며, 중간 커밋의 개별 수락을 뜻하지 않는다.

## 구현 계약

- `monkey_forest`는 stage 2 / `cheongringwi` 물리 식별자를 유지한다. 표시명은 원숭이.
- 범위형 불씨만 노드 도착에서 런 시드로 1회 롤한다. `visit.encounter_embers`에 보관하여
  표시·선택·저장 복원·생명의 보석 재도전이 다시 뽑지 않는다. 기존 산적의 고정 3은 불변.
  기존 저장의 필드 부재만 결정적으로 복구하며, 명시된 잘못된 영수증은 원자적으로 거절한다.
- 테마 4경로와 tree/leaf/frame-hole 좌표는 `155fbefa8`의 정글 계약이다.
  일반 stage 2의 기존 경로/좌표는 기본 테마 별칭으로 유지한다. 같은 스테이지 재진입도
  테마를 확인하고 프리웜 완료를 기다린다. 정글에서 기존 격노·지진·물대포 상태도 초기화한다.
- 스킨은 walk 4×4/16, idle 4×2/8, attack 4×4/16, cast 4×4/16,
  victory/defeat 8×8/64. MF-ART 미착지이므로 실제 캡처는 기본 스테이지2 보스 시트다.
  필요한 시트가 없으면 별칭을 덮지 않으며 선택적 누락 경고를 내지 않는다.
- 파초미끄럼: 18초 쿨, 0.45초 준비, 플레이어 진영 바나나 1개, 착지 후 5초,
  미끄럼 0.45초/속도 15. 일반 나무 이벤트와 동일한 낙하·착지·충돌·미끄럼 함수를 호출한다.
- 산왕호령: 27초 쿨, 준비 시간 0, 접근 중인 공 반경 180, 유효 공속 ×2.6.
  전용 비행 상한, 실제 소유자의 impact/decay/min 값 전달, 플레이어/방어 반환 7종의
  원속도 복원을 연결했다. 복원은 1회이며 일반 벽 충돌에서는 소비하지 않는다.
- 실제 아이템·상태이상 차단, Star Coil 쿨다운 정지, 공용 패링 게이트,
  득점·라운드·서브 대기·전투 종료·전체 리셋 정리를 검증한다.
- HUD는 `monkey_boss_skill_hud_*` 키와 빠나몽 카드 2장을 사용한다.
  포효는 기존 `lingpet_wild_roar_renderer`를 보스 좌표로 호출한다.

## 병렬 경계와 착지 시 확인할 파일

MF-A의 실물 서술자/풀 등록은 추가하지 않았다. 연결 씰은
`TowerScriptedEventCatalog.new(descriptor_override)`와 테스트 전용 풀 투영으로
도착 → 선택 → 생산 전투 요청 → 전환 → 승리 1회 완료/패배 retry_ready를 통과한다.
새 대사를 만들지 않고 기존 산적 서술자를 테스트에서만 복제한다.

문서의 산적 전투 identity/art/state 템플릿은 이 기준 HEAD에 없다.
본 트리의 미착지 WIP를 가져오지 않고, 기존 stage2 생산 경로와 공용 HUD/패링 계약에
독립 모듈을 연결했다. MF-C 저장 스키마·동료 런타임은 수정하지 않았다.

문서의 좁은 B 소유 파일 밖 수정은 다음 연결에 필요하다. 관제탑은 A→B→C 착지에서
특히 `tower_ascent_scripted_event_node.gd`의 도착/복원/resolve와
`tower_ascent_event_combat_lifecycle.gd`의 node_id 전달을 3-way로 확인해야 한다.

- core/ball/effects: 캐시 키에 인카운터 식별, 스킬 deps/AI/draw 선택,
  공속 복원 및 실제 scene 결과 전달, 라운드/전체 리셋.
- resources/prewarm: 모듈 등록, 선택적 시트/결과 시트, 같은 stage 테마 변경 준비.
- stage2 actor/pillar drawer/background: 스킨·별도 카드·플레이필드 FX와 기존 스킬 억제.
- CI/pre-push 목록 3개 추가, 신규 씰/QA 래퍼, architecture/ownership 문서.

## 검증 기록

원본 로그와 이미지: `D:\codex_tmp\mf_b_evidence`.

| 게이트 | 실제 결과 | 근거 |
|---|---|---|
| 포커스 12종 | exit 0, PASS=12 FAIL=0 | `focused_green.log`, `All Godot smoke tests passed.` |
| 신규 전투 씰 | GREEN | 도착/승패/라우팅/바나나/포효/패링/16셀 |
| 신규 파이프라인 씰 | GREEN, assertions=34 | actual EffectsBuilder→Effects→Applier→Motion/Bounce |
| 신규 불씨 영수증 씰 | GREEN | binary codec roundtrip, flow restore/retry, 불량 영수증 거절 |
| 헤드리스 로드 | exit 0 | `headless_final.log`, `Godot headless load check passed.` |
| 경고/파서 39파일 | exit 0, GDScript warnings=0 | `warning_final.log`, `gd_warning_scan: done` |
| Vulkan 2020×1246 | exit 0 | `vulkan_acceptance_wrapper.log`, `MF-B combat Vulkan QA passed` |
| CI/pre-push 목록 | exit 0 | `inventory_candidate.log`, tests=503, new=0, errors=0 |
| 스코프 diff/index | exit 0 | `git diff --check`, `git diff --cached --check` |
| 하네스 | exit 0 | `harness_final.log`, `agent harness verification: ok` |
| 테마 제거 역방향 | 의도한 exit 1 | `red_theme.log`, 4경로/테마 전환 씰 RED |
| 억제 제거 역방향 | 의도한 exit 1 | `red_suppression.log`, tree reset 씰 RED |
| 소유자 전달 제거 역방향 | 의도한 exit 1 | `red_applier.log`, decay/min 전달 씰 RED |

포커스 12종은 신규 3종, 산적 이벤트, 인카운터 카탈로그/표시명, stage2 router,
나무 바나나 event/visual-contract/payload-factory, pillar draw/render-budget이다.
전체 nightly를 실행했다는 의미는 아니다. render-budget의 기존
`smasher_void_phantom_writhe` unknown preset 경고는 별도 baseline 경고다.
목록의 기존 missing=5는 이미 등록된 allowlist 5건이며 신규 누락은 0이다.

Vulkan 실제 파일은 `D:\codex_tmp\mf_b_evidence\vulkan_acceptance`에 있다.
`monkey_jungle_entry.png`, `monkey_banana_landed.png`, `monkey_roar_active.png`,
`monkey_two_skill_cards.png`, `ordinary_stage2_entry.png`를 2020×1246으로 확인했다.
일반 테마는 기준 HEAD의 변경 없는 렌더러 2개와 당시 경로/좌표를 참조하여
`ordinary_theme_base_11ff0a54.png` → `ordinary_theme_before.png` →
`ordinary_theme_after_monkey.png`의 전바이트 일치 3레그를 통과했다.
범위는 정지된 테마 배경층과 잎 6셀이다. 동적인 HUD/배우 전체의 픽셀 동일을 뜻하지 않는다.

생산 로딩 종료 직후 helper 재초기화 전에 관측한 첫 draw에서 MF-B 텍스처 7개
(테마 4·카드 2·바나나 1)는 owner/cache 모두 준비되어 있었다.
추가 요청 0, I/O/commit 이벤트 0, 캐시 참조 교체 0, 익명 텍스처 이벤트 0,
overflow=false였다. JSON/TSV와 `monkey_first_post_loading_frame.png`를 보존했다.
이는 이 7개 리소스의 준비 증거이며 전체 첫 프레임 비용이나 독점 실플레이 성능 수락은 아니다.
QA 종료에는 ObjectDB leak 경고가 남는다. 심각 오류 분류 0으로 래퍼는 통과했으며,
이 결과를 종료 경고 0 또는 전체 프로젝트 leak-free 증거로 해석하지 않는다.

원본 증빙 및 검증 소스의 SHA-256은
[증빙 매니페스트](qa/tower_monkey_forest_mf_b_evidence.json)에 고정했다.

최초 신규 씰의 assertion은 통과했으나 훈련 게이지 리소스 누락 때문에 래퍼는 RED였다.
최초 headless/Vulkan도 격리 캐시/정확한 LFS 소스 누락으로 RED였으며 해당 로그를 보존했다.
후속 Vulkan 두 번은 남은 import 캐시, 마지막 보완 전 실행은 포인터 상태의
수호령 강화 WAV 3개 때문에 RED였다. 정확 소스·캐시 보완 뒤 최종 Vulkan이 GREEN이다.
`focused_final.log`의 2개 실패는 존재하지 않는 테스트명 입력 오류다.
하네스 최초 실패는 생성형 `.agents/skills` 미러 부재였고, 정식 동기화 후 통과했다.

캐시는 소스 SHA 및 import 설정이 일치하는 항목만 격리 복사했다.
훈련 게이지의 import 차이는 UID 한 줄뿐임을 확인했다. 다른 소스는 HEAD가 지시한
정확한 LFS 객체로 복원했다. headless import는 실행하지 않았다.
캐시 예산은 최초 12GiB에서 필요 항목 보완을 위해 20GiB로 선언했고,
각 복사에서 80GiB 여유를 검사했다. 원본/보완/정확 소스 SHA 영수증은
`D:\codex_tmp\mf_b_*receipt.json`에 있다. 캐시·LFS materialization은 커밋 대상이 아니다.
다른 등록 트리에서 추가로 얻은 36개 캐시는 모두 실제 소스 SHA도 일치했고,
최종 imported 캐시 크기는 17,215,203,882 bytes였다. WAV 3개도 HEAD LFS SHA로 확인했다.
