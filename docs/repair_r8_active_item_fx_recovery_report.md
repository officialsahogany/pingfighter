# 수리 R8 — 액티브 아이템 필드 FX 파사드 복구 보고

작업 브랜치: `codex/repair-r8-active-item-fx-facade-20260905`
워크트리: `D:/codex_tmp/bosspong_repair_r8_active_item_fx_f9dbb9545`
기준: 핸드오프 발행 커밋 `7a89547fc`의 부모 `f9dbb9545`
복구 정본: `codex/tower-live-feedback-r4-23cf`의 `f86896206`

**R8 대상 씰 5종, 역방향 5종, 관련 GREEN 묶음 25종, T5·BA 보존, 실창 캡처를 완료했습니다.**
전체 요청 게이트를 일괄 GREEN으로 판정하지 않습니다. 부트·리셋·모닥불의 기존 씰 3종은 기준 코드에서도 같은 이유로 RED이며, 실창 종료에는 ObjectDB 경고가 남습니다. 본 트리 편집·통합·푸시는 하지 않았습니다.

## 복구 내용과 핸드오프 정정

- `active_item_effect_renderer.gd`의 회중시계·흡인진·금강결계·축지부 위임과 경신단 깃털 경로를 정본에서 이식했습니다. 이미 있는 BA 모닥불 위임은 보존했습니다. 전용 렌더러 5개 자체는 변경하지 않았습니다.
- 숫자 시계판·축지부 원형 오라/원형 파티클·경신단 3주기 호 경로 및 사용되지 않는 해당 레거시 보조 함수를 제거했습니다. 복구된 함수 6개는 정본과 일치합니다.
- 다섯 렌더러의 `prewarm_assets()`를 효과 파사드 사다리의 독립 단계 9~13에 배치했습니다. T5 게이지 크롬 프리웜은 기존 단계 7에 남습니다.
- 카탈로그 렌더러 4키와 관련 라벨, 축지부 payload를 정본에서 복구했습니다. 카탈로그 전체를 덮으면 사라지는 후발 `treasure_hunt_runtime` 항목은 보존했습니다.
- **클린 기준에서 추가로 확인한 필수 잔여**: 대상 5아이템의 획득 이름, 흡인진 payload·독립 RNG 소유자, 금강결계 payload·회전 갱신, 축지부/흡인진의 이에 대응하는 형제 씰도 정본과 맞췄습니다. 무관한 아이템 이름과 `mythic_item_*` WIP는 이식하지 않았습니다.
- 축지부·금강결계의 64px 인장 PNG와 `.import` 4파일도 HEAD에 없었습니다. 본 트리 실물의 SHA-256을 정본 LFS OID와 대조한 뒤 복구했습니다. 신규 생성이나 미술 수정은 없습니다.
- 흡인진 씰의 `_draw_heupinjin_octagon` 게이지 요구는 T5 이전 계약이었습니다. 옛 장식을 되살리지 않고 현재 카탈로그 아이콘과 2행 게이지 계약을 검사하도록 수정했습니다. T5 생산 씰도 별도로 통과했습니다.

`git log --oneline -S_chukjibu_renderer.draw f9dbb9545 -- godot/scripts`는 생산 코드의 이력 히트가 0입니다. 기준 씰은 위임/카탈로그/파티클 누락으로 5/5 RED였습니다. 최초 기준 실행의 자산 없음 오류는 위의 미착지 PNG 두 개와 관련되며, 소스 단언 RED와 함께 원문을 보존했습니다.

증거: [기준 이력](repair_r8_active_item_fx_recovery_evidence/baseline_history.txt), [기준 씰 RED](repair_r8_active_item_fx_recovery_evidence/baseline_seals.log), [소스 감사](repair_r8_active_item_fx_recovery_evidence/source_audit.json).

## 충돌 7곳과 T5·BA 보존

`git merge-file -p --diff3 HEAD a5e1c4edd f86896206`의 충돌 7곳을 [인용된 출력](repair_r8_active_item_fx_recovery_evidence/three_way_conflicts.txt)에 남겼습니다. 그 결과를 통째로 적용하지 않고 HEAD에 필요한 함수/선언만 이식했습니다.

| 구간 | 해결 |
|---|---|
| 헤더 상수 | BA 환경변수 유지, 숫자 시계판 상수 제거, 전용 렌더러 선언 추가 |
| 프리웜 5/6/7 관련 충돌 | HEAD의 아이콘·T5 단계 유지, 전용 프리웜은 뒤에 독립 단계로 추가 |
| 필드 디스패치 2곳 | HEAD 함수 전체 유지: T5 `claim_rows`, 행 간격, 현재 호출 순서 보존 |
| 흡인진 함수 | 함수 내부의 레거시 그리기를 정본 위임으로 교체 |

`draw_field_effects`, `_claim_duration_gauge_rows`, `draw_campfire_effect`, `is_campfire_render_route_enabled`는 기준 HEAD와 동일합니다. T5·BA 씰의 실제 종료 코드는 모두 0입니다.

## 프리웜·회귀·역방향 검증

생산 호출 경로:

`BattleBootResourcePrewarmController.prewarm_active_item_runtime_resources_step` → `ActiveItemRuntime.prewarm_assets_step` → `ActiveItemRuntimeRenderFacade.prewarm_assets_step` → `ActiveItemEffectRenderer.prewarm_assets_step` → 전용 렌더러 5개.

부트 씰에 가짜 런타임 검사 외에 실제 런타임을 추가했습니다. **단계 호출 완주 후 다섯 인스턴스의 캐시 필드를 직접 읽어 모두 준비됐음을 확인**합니다. 작업 스레드 폴링 횟수는 실행마다 달라지므로 15초 제한으로 완주를 검사하고, 실제 호출 수를 로그에 기록합니다. lazy getter를 검증에서 호출해 누락을 가리지 않습니다. [최종 부트 씰](repair_r8_active_item_fx_recovery_evidence/boot_final.log)은 아래의 기존 단언 2건 때문에 RED지만 R8 부트 실호출 단언은 통과했습니다. 실창에서도 실제 부트가 완료된 동일 파사드를 사용했습니다.

| 검사 | 결과 |
|---|---|
| R8 대상 씰 5종 | 모두 `: ok`, 실제 wrapper exit 0 |
| 각 위임 한 줄을 `pass`로 임시 제거 | 대응 씰 5종 모두 exit 1, `field dispatcher must invoke … exactly once`; 복원 완료 |
| 복원 후 관련 씰 묶음 | `Smoke summary: PASS=25 FAIL=0 TOTAL=25`, exit 0 |
| runtime prewarm·T5·BA | 위 25종에 포함, 각각 GREEN |
| touched `.gd` 경고 스캔 | 19/19, `Godot warning scan passed with no GDScript warnings.`, exit 0 |
| headless load | graceful shutdown terminal + passed, exit 0 |
| harness | `agent harness verification: ok`, exit 0 |
| diff check | 전체 및 범위 검사 exit 0 |
| CI/pre-push 등재 | 대상 5종 각 1회, 387/387 순서 동일, 차집합 0 |

[GREEN 원문](repair_r8_active_item_fx_recovery_evidence/final_green.log), [역방향 종료 코드](repair_r8_active_item_fx_recovery_evidence/reverse_status.json), [경고 스캔](repair_r8_active_item_fx_recovery_evidence/final_warning.log), [headless](repair_r8_active_item_fx_recovery_evidence/headless.log), [검증 상태](repair_r8_active_item_fx_recovery_evidence/validation_status.json).

역방향 원문: [축지부](repair_r8_active_item_fx_recovery_evidence/reverse_chukjibu.log), [회중시계](repair_r8_active_item_fx_recovery_evidence/reverse_watch.log), [경신단](repair_r8_active_item_fx_recovery_evidence/reverse_gyeongsinhwan.log), [흡인진](repair_r8_active_item_fx_recovery_evidence/reverse_heupinjin.log), [금강결계](repair_r8_active_item_fx_recovery_evidence/reverse_barrier.log).

## 실창 캡처

Godot 4.6.2, Mobile/Vulkan, 실제 `main.tscn`의 스테이지 1 전투 상태를 사용했습니다. 재현을 위해 배우 포즈와 씬 시뮬레이션을 고정하고, 생산 `ActiveItemEffectController`를 1/60초씩 갱신하며 기존 전투 드로어를 호출했습니다. 효과 렌더러를 단독으로 그린 목업이 아닙니다. 전체 창 1280×860과 내부 760×750을 함께 저장했습니다.

| 증상 | 생산 위임/시각 확인 | 내부 캡처 |
|---|---|---|
| 축지부 구형 오라 | 접힌 길, 청·금 잔상, active draw 60회 | [축지부](repair_r8_active_item_fx_recovery_evidence/dash_boost_760x750.png) |
| 회중시계 숫자판 | 시간속박 링과 회복 되감김, active draw 150회 | [정지](repair_r8_active_item_fx_recovery_evidence/stopwatch_760x750.png), [회복 추가 장면](repair_r8_active_item_fx_recovery_evidence/stopwatch_recovery_760x750.png) |
| 경신단 3주기 호 | 바람 깃털 줄기, 깃털 그리기 946회 | [경신단](repair_r8_active_item_fx_recovery_evidence/vitamin_pill_760x750.png) |
| 흡인진 레거시 필드 | 금·옥색 진과 안쪽으로 흐르는 파티클, active draw 60회 | [흡인진](repair_r8_active_item_fx_recovery_evidence/magnet_field_760x750.png) |
| 금강결계 레거시 필드 | 금색 띠·인장·꽃잎, active draw 60회 | [금강결계](repair_r8_active_item_fx_recovery_evidence/holy_barrier_760x750.png) |

주요 5장에 회중시계 회복 1장을 추가했습니다. [전체 창 예시](repair_r8_active_item_fx_recovery_evidence/dash_boost_full_1280x860.png), [390프레임 로그](repair_r8_active_item_fx_recovery_evidence/frames.jsonl), [캡처 해시](repair_r8_active_item_fx_recovery_evidence/capture_hashes.json), [Vulkan wrapper 원문](repair_r8_active_item_fx_recovery_evidence/vulkan_final.log).

전용 텍스처 로딩 getter를 계측한 결과, 부트에서 최초 해결 4건, **프리웜 이후 대상 필드 FX에서 콜드 해결 0건**입니다. 프레임 로그는 실제 위임 호출 수·스테이지·컴파일에 사용한 파사드 소스 해시·레거시 시그니처 0을 기록합니다. 게임 전체의 모든 `load()`를 전역 계측한 수치는 아닙니다. 레거시 0 판정은 해당 소스 경로 제거와 실호출/픽셀 확인을 결합한 것이며, 이미지 분류기로 모든 픽셀을 자동 판독한 수치는 아닙니다.

최종 Vulkan wrapper는 exit 0 및 `R8 active-item field FX Vulkan QA passed.`입니다. 처음 나타난 RID/셰이더 오류는 사용하지 않은 부트 프리웜 독무 호스트를 QA에서 기존 `tear_down_venom_mist_fx(true)` API로 해제해 제거했습니다. **비치명 `ObjectDB instances leaked at exit` 경고 1건은 남아 있습니다.** 무경고 전체 게임 인증이나 전체 플레이 수용 판정으로 확대하지 않습니다.

## 기준 코드에서도 남는 RED

R8에서 수정한 생산 파일 8개와 부트 씰을 임시로 기준 `f9dbb9545` 내용으로 되돌려 실제 wrapper를 실행했습니다. 다음 3종은 후보와 동일하게 실패했고, 이후 후보를 복원하여 25종 GREEN을 재확인했습니다. 테스트 삭제·단언 완화·환경변수 우회는 하지 않았습니다.

| 기존 RED | 동일한 기준 실패 |
|---|---|
| `battle_boot_resource_prewarm_smoke` | 로딩 화면 staged-threaded 소스 단언, impact burst 18-ray 검색 제거 소스 단언 |
| `active_item_effect_controller_reset_smoke` | `smasher_void_phantom_state.gd`의 `hologram_disk` 토큰 잔존 |
| `active_item_campfire_smoke` | 전체 stepper가 모닥불보다 겹친 플레이어 패들을 먼저 선택하고, 뒤따르는 반사·파괴 단언 7건 실패 |

[기준 대조 원문](repair_r8_active_item_fx_recovery_evidence/baseline_controls.log). 이 3종의 수리는 이번 파사드 복구 밖에 남겼습니다. 현재 CI 목록 전체나 nightly 전체를 통과했다고 주장하지 않습니다.

격리 캐시 준비는 LFS 소스 2,034개와 소스/`.import` 해시가 일치하는 임포트 2,365개·캐시 파일 2,647개를 씨딩했습니다. 본 트리 에디터에는 importer를 실행하지 않았습니다. 캐시는 커밋 대상에서 제외했습니다.

격리 트리에는 LFS 실물화에 따라 Git 상태가 `M`으로 표시되는 기존 바이너리가 있습니다. 소스 씨딩은 정본 pointer OID와 SHA-256이 일치하는 실물만 허용했습니다. 예를 들어 기존 벽돌 시트와 mythic ribbon 실물은 각 HEAD pointer의 OID와 동일합니다. 이 환경 준비 파일은 스테이징하지 않으며, 작업 범위가 깨끗하다는 판정을 워크트리 전체가 무변경이라는 뜻으로 사용하지 않습니다.
