# 배치 F 수정2 — F2-0 실행 결과, 기준 종료 RED 원인 회신

작성: 2026-09-06 KST. **F2-0 네 경로 실행·기준 RED 원인 확인 / F2-0 GREEN 아님 / F1~F5 최적화 미착수.**
사용자가 지정한 에디터 없는 단독 실행·companion 0·다른 세션 Godot과 순차 실행 조건을 유지했다.

## 1. 기준과 트리

- 본 트리의 실제 HEAD: `56a4ca9633f505492eeb8d0ec2e78e9ca2253463`.
- sparse 편집: `D:\codex_tmp\bosspong_stutter_f_rev2_56a4ca963`.
- 후보 브랜치: `codex/stutter-f-rev2-56a4ca963-20260906`.
- 지정 측정 트리: `D:\codex_tmp\bosspong_g_gate_4e6817c99`.
- 게이트 HEAD를 `36cfa0b0e`에서 위 기준 HEAD로 갱신했다. 새 풀 트리 0개.
- 게이트에 남아 있던 H2 파일 53개를 외부 증거 경로에 보존한 뒤 현재 HEAD 또는
  수락된 H2 후보 `680fa9399`와 대조했다. 서로 다른 문서/CI 4경로도 H2 후보 일치를 확인했다.
  HEAD의 후속 UI/영물 수정까지 정확한 blob으로 반영했다. 본 트리의 dirty WIP는 가져오지 않았다.
- 갱신 후 Git 필터 때문에 수정 표시되는 367경로는 디스크 바이트가 HEAD blob과 **367/367 동일**하다.
  `gate_source_audit.json`에 기록했다. 이를 숨기기 위해 assume-unchanged를 설정하지 않았다.
- `godot/scripts`, `godot/scenes`, `godot/tests`는 게이트 HEAD와 diff 0이다.
  `battle_resources.gd`, H 부트 큐·번들·입력 게이트를 수정하지 않았다.
- 기존 게이트의 자체 `.godot` 캐시를 유지했다. 형제 캐시 복사·import·본 트리 수정·착지·push 없음.
- 현재 게이트에는 아래 프로브 3경로만 후보와 동일하게 준비했다. 원본도 `probe_before/`에 보존했다.

증거 루트: `D:\tmp\stutter_audit_0902\f_rev2_20260906`.
`gate_before.json`, `gate_before/`, `gate_source_audit.json`, `probe_before/`가 기준 보존 자료다.
초기 `gate_lfs_audit.json`은 HEAD가 LFS 포인터일 것이라는 분류 시도이며 최종 판정에 사용하지 않는다.
실제 HEAD는 해당 367경로의 원본 바이트를 보유하고 있으며, 최종 검증은 `gate_source_audit.json`이다.

## 2. F2-0 실행 판정

**실행 결과는 기준 RED 회신이다.** 네 경로 모두 실제 계측은 가능하지만, 3→4 전환의
생산 종료 경로에서 RID/리소스 누수 오류를 재현했다. 원인 대조까지 수행했으며, 지시문대로
F1~F5 최적화에는 착수하지 않았다. 하네스 수집 성공과 성능·시각 수용을 분리한다.

Godot 4.6.2 stable / Vulkan Forward Mobile / RTX 5070, 프로브 72fps·72 physics ticks,
기존 게이트 캐시 유지·fresh process·격리 userdata 조건이다. 상세 계측·프레임 링을 켠
진단 실행이며, 로그/Samples만 켜는 정본 실플레이와 조건이 다르다.

| 하네스 | 실행 증거 | 판정 |
|---|---|---|
| 아이템 첫 사용 | Smasher / grenade 획득 → 실제 SPACE·1 입력 → 해당 leaf 정확히 1회, max 145µs. wrapper exit 0, serious 0. | 측정 가능. 아이템 전체 행렬 미실행. 이 초기 레그의 창은 3072×1670. |
| S1 클리어 | 최근 실제 visual frame → 7:0 최종 득점 → 실제 frame renderer 재생. 단독 실행 4회 wrapper exit 0. | 과거 `highlight never became active` 미재현. 시각 수용은 미통과(아래). S2~7 미실행. |
| 3→4 진입 | 실제 tower transition → 플레이 가능 → 5초 수집·760×750 캡처. engine exit 0이나 종료 serious 오류 10건으로 **wrapper exit 1**. | 계측 가능 / 기준 종료 RED. 창 크기 역분기에서도 재현. |
| 보상 3세트 | 실제 production route, 세트당 target draw 200회 및 renderer 호출 220회. 실제 Vulkan 760×750 캡처 3장, wrapper exit 0. | 측정 가능 / 4ms 성능 RED. |
| steady / 정본 판정 | 기존 링 수집은 실제 item/clear/transition 덤프 및 링 스모크로 확인. | S1~4 각 2분, F6~F8·정본 더블링은 이번 범위에서 미실행. |

모든 수치를 채택한 성능 레그는 `run.json`의 companion_before/during 모두 0이다.
5개 레그는 다른 세션 Godot 유입 때문에 wrapper exit 1로 중단·무효화했다. 일부
`battle.json`이 `collected=true`여도 해당 레그를 채택하지 않았다. 추가 비교 2건은
preflight exit 3으로 엔진 실행 없이 막혔다. 경쟁 프로세스를 종료하지 않았다.

### H 입력 게이트와 클리어

- 실제 `_is_mobile_touch_scene_ready()` 통과 후 `_is_boot_warmup_finished()==true`를 요구했다.
  입력 게이트 우회, 합성 리플레이 클립 주입, 부트 페이싱 수정은 없다.
- native 창 진단 레그 `43672_20260905194604046`: 득점 직전 최근 1.5초 visual 108개,
  마지막 visual 나이 9.505ms, ball_active=true. 득점 후 clip_count 0→1, 점수 7:0.
  `playback_start`가 실제 호출되고 재생이 활성화됐다. 과거 실패가 고쳐진 원인까지
  이번 실행으로 확정하지 않는다. 고정 5초 대기 fixture의 모든 랠리·스테이지 안정성도 미검증이다.
- 760×750 / 진단 옵션 없는 레그 `43988_20260905195313491`:
  `physics.scoreboard_result.victory_presentation` max **1.330ms**, playback_start **1.212ms**.
  득점→첫 캡처 **3.018590초**는 scoreboard 대기를 포함한 벽시계이며, 컴포넌트 비용이 아니다.
- 추가 상태/이미지 레그 `6012_20260905200111036`: 실제 `frame_full_canvas`,
  `victory_highlight_frame_renderer`, frame payload 2개, startup_fallback 없음.
  첫 프레임에는 검은 사각형이 있고, 1초 후에는 실제 녹화가 보이지만 보드·HUD가
  안쪽에 다시 나타나는 중첩 표시가 관찰됐다. `highlight_first.png`와 `highlight_1sec.png`를
  모두 보존했다. **진입 성공을 시각 GREEN이나 픽셀 동등성으로 올리지 않는다.**
- 첫 검은 사각형은 창 크기 수정 전 native 캡처에서도 관찰된다. 시작 시 host 생성은
  `victory_highlight_playback_state._build_host`, host 배치 갱신은 playfield drawer의
  `sync_host_layout`에 있다. 최초 배치/페이드/캡처 crop 경계가 후속 조사 대상이다.
  native 1초 캡처는 다른 세션 Vulkan QA 때문에 처음에는 preflight에서 차단됐다.
  레인 반환 뒤 `45224_20260905201054579`를 실행해 wrapper exit 0·companion 0을 확인했다.
  이 3072×1670 캡처에서도 보드·HUD 중첩이 재현되므로 760×750 고정이 중첩의 원인인 것은
  배제할 수 있다. 시각 현상의 단일 원인은 아직 확정하지 않았고 생산 코드는 수정하지 않았다.

### 3→4 종료 RED의 원인

생산 경로:
`BattleUpdateStageRuntimeDepsBuilder.build_deps`의 `stage_background`
→ `BattleEffectsUpdateController.update`의 배경 update
→ `stage4_pillar_background.gd:75`의 `last_stage4_deps = deps.duplicate()`.
얕은 복사된 사전은 **자기 자신을 강하게 참조**한다.
`battle_scene_teardown_lifecycle.gd:71`의 `registry.clear_all()`은 캐시 소유권을 놓지만
배경의 이 자기 참조를 끊지 않는다. 종료 전에 `reset()`을 호출하는 단계도 이 경로에 없다.

| 조건 | 자기 참조 / 종료 증거 | 실제 wrapper 판정 |
|---|---|---|
| 생산 종료, 760×750 (`38012`) | RID·shader·texture/font 오류 10건, resource 651개 잔류 | exit 1 (engine exit 0) |
| 생산 종료, native 창 + verbose (`45932`) | 동일 resource 651개. detached Node 10개 및 VenomMist host를 포함한 보유 그래프. verbose Node 경로 진단 오류까지 serious 20건 | exit 1 (engine exit 0) |
| **측정 후에만** Stage 4 캐시 reset (`21216`) | 캐시 39항목, 자기 참조 key=`stage_background`. 실제 scene 해제 후 WeakRef 소멸. serious 오류 0 | exit 0, diagnostic_only |

마지막 레그는 프로브의 `--retire-stage4-cache`로 원인을 분리한 진단이다. 생산 수리가 아니며
성능 수용 레그로 사용하지 않는다. **일반 ObjectDB 종료 경고 1건은 이 레그에도 남는다.**
오류 10→0과 배경 해제까지가 증명 범위이며, 전체 무누수라고 보고하지 않는다.
기준 수리는 관제탑 회신 대상으로 남겼다.

참고 계측(`38012`, 종료 RED 레그의 수집 자료):

- 3→4 wall **10.285606초**. 진입 후 5초 physics.shell.total max **8.639ms**(8ms 초과),
  draw.shell.total max **8.572ms**. 성능 합격 자료로 승격하지 않는다.
- 전환 step.6 max **79.539ms**; 하위 result_screen.threaded_step **79.363ms**.
  전환 중 pillar_hud_overlay.total **18.753ms**. 모두 원자료 라벨 기준이며 다른 단계와 합산하지 않는다.
- 첫 프로세스와 후속 프로세스 모두 기존 import/shader 캐시를 유지했다. 이번 direct-main
  프로브의 부트 벽시계를 H 메뉴→입력 게이트 14초와 같은 시험으로 비교하지 않는다.

### 보상 화면

| 선택지 | n | p95 | max | ≤4ms |
|---|---:|---:|---:|---|
| general | 200 | 8.781ms | 10.023ms | FAIL |
| vision | 200 | 6.456ms | 7.553ms | FAIL |
| dowsing_five | 200 | 9.553ms | 11.339ms | FAIL |

현재 HEAD에는 미착지 캐시의 leaf 계측이 없으므로 `leaf_coverage_complete=false`다.
보상 캐시 off 역검증이나 새 최적화를 이번 단계에서 수행하지 않았다. 세 캡처는 직접 확인했으며,
카드 텍스트 일부의 넘침도 보존했다. 픽셀 수정이나 UI 전체 품질 인증은 하지 않았다.

## 3. 후보 도구 변경

준비 커밋 `6016a75e3`의 독점 실행 가드·보상 프로브 복구·부트/클리어 진단에 추가했다.

1. battle 프로브의 760×750 창 고정: 생산 `BattleViewLayout.configure_window()`가 CLI 요청을
   데스크톱 80% 크기로 덮고 있었다. 실제 부트 게이트가 열린 뒤 자기 프로브 창만 변경하고,
   두 process frame 및 frame_post_draw 뒤 계측을 시작한다. 캡처 실패/치수 불일치도 수집 실패로 처리한다.
   `--native-window-size`는 원래 fixture의 창 조건을 보존하는 역분기다.
2. 최초 및 1초 후 하이라이트 캡처/실제 host snapshot을 함께 보존한다. 첫 캡처를 뒤 프레임으로
   대체해 검은 프레임을 숨기지 않는다.
3. 측정 종료 후 Stage 4 자기 참조·WeakRef 진단. `--retire-stage4-cache`에서만 종료 전 reset을
   실행하며 JSON에 진단 여부를 표시한다. 기본값은 생산 종료 경로다.
4. PS wrapper의 `-VerboseEngine`: 종료 누수 상세 로그 수집용. 엔진 출력의 ERROR 판정은 유지한다.

실행 중 companion 유입 가드는 실제 5회 무효화로 검증했다. 창 실행의 engine priority가
시작 직후 AboveNormal인 경우를 기록하고 BelowNormal로 복구했다. 해당 시작 구간은 부트이며,
item/clear/transition 측정 시작 이후의 priority drift는 없었다. caller 환경·priority는 finally 복원한다.

## 4. 검증

| 검증 | 실제 결과 / terminal |
|---|---|
| H2 입력/전환, F 승리 시작, F 수호령 전환, frame ring | exit 0, `Smoke summary: PASS=4 FAIL=0 TOTAL=4`, `All Godot smoke tests passed.` |
| 수정 .gd 2개 warning | exit 0, `Godot warning scan passed with no GDScript warnings.` |
| headless load | exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` |
| PowerShell AST / diff | `F_WRAPPER_PARSE_OK`, `git diff --check` exit 0 |
| 실제 Vulkan 캡처 | 보상 3장·S1 클리어·S4 진입 확인. 위 시각 잔여는 통과 처리하지 않음 |

스모크의 부트 입력 정·반대 분기, 수호령 enabled/reverse, frame gate/ring 검증을 실제 실행했다.
전체 warning/nightly나 사용자 실플레이를 실행한 것으로 보고하지 않는다.
표준 wrapper의 `-AllowDuringPlay` 선언을 유지하고, 이번 검증은 순차 실행했다.
스모크·load 엔진의 BelowNormal을 실제 PID로 확인했으며 caller priority 복원도 확인했다.

증거 루트의 `smokes_final.txt`, `warning_final.txt`, `load_final.txt`,
`f2_0_execution_summary.json` 및 `raw/`를 참조한다. raw 이름은 아래와 같고, 원본은 게이트
`godot/.godot/codex_captures/`에도 남아 있다. 각 `run.json`에 실제 probe/wrapper SHA256이 있다.
`probe_versions/`에는 각 측정 당시 프로브 버전을 보존했고 원자료의 SHA256과 대조했다.
최종 후보와 게이트의 `.gd` 2개는 바이트 동일, PS wrapper는 줄바꿈을 정규화한 소스가 동일하다.

| 목적 | raw 폴더(접두사 `stutter_f_probe_`) |
|---|---|
| grenade | `battle_10580_20260905193906170` |
| native clear 진단 | `battle_43672_20260905194604046` |
| 760 clear 기본 | `battle_43988_20260905195313491` |
| 760 clear 첫/1초 캡처 | `battle_6012_20260905200111036` |
| native clear 1초 화면 대조 | `battle_45224_20260905201054579` |
| 보상 | `reward_46732_20260905194528072` |
| 전환 기준 RED | `battle_38012_20260905194813988` |
| native 전환 RED + verbose | `battle_45932_20260905195156280` |
| 종료 캐시 reset 진단 | `battle_21216_20260905195611780` |

## 5. 다음 경계

F2-0의 기준 RED 원인 회신을 완료한다. **생산 Stage 4 종료 자기 참조 수리와 클리어 시각 잔여
처리/판정 후** 기본 옵션(종료 reset 진단 OFF)으로 재검증해야 F2-0 GREEN을 말할 수 있다.
그 전에는 F1~F5 최적화 및 F2-3 정본 수용을 진행하지 않는다. 본 트리의 WIP·런타임·인덱스는
수정하지 않았고, 후보 도구/보고서만 sparse 브랜치에 커밋한다. 착지·push는 하지 않았다.
