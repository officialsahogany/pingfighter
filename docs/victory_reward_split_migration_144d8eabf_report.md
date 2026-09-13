# 144d8eabf 승리 보상 헝크의 분할 모듈 이관

요청한 헝크를 격리 트리의 분할 renderer에 이관했고 `victory_reward_polish_smoke`가 통과했다. 앞선 본 트리 편집·통합·push·headless import 금지를 유지했다. **본 트리에는 미적용이며 관제탑 적용용 패치다.** 기존 브랜치 `codex/victory-reward-polish-20260913`에서 검증했다.

착지 HEAD는 `144d8eabff7f82c83dd3519b8bbc27d386c47bf3`이고, 본 트리에는 별도의 미커밋 renderer 분리 WIP가 있다. 해당 소스 22개(462,609 bytes)를 읽기 전용으로 스냅샷하여 기존 격리 트리에 준비한 뒤 이관했다. 새 트리 생성, 추가 에셋/캐시 복사, 예약량 하향은 없었다. 기존 reserve 80GiB 정책을 유지한다. 분할 WIP 전체를 새 구현 커밋으로 포장하지 않고 **WIP 대비 이 작업 헝크만 패치로 보존**한다.

| 소유자 | 이관 내용 |
| --- | --- |
| `runtime_perk_reward_screen_renderer.gd` | `build_tower_reward_caption`, 캡션 draw, Continue 28px/기하 리시트, 전체 polish 리시트. status/stats의 결과를 조합한다. |
| `runtime_perk_status_panel_renderer.gd` | FB24 보상 카운터 네 종류 생략과 실제 제출 개수. 레거시 카운터 유지. |
| `runtime_perk_stats_panel_renderer.gd` | `reward_personal_title`, `_refresh_reward_stats_title`, owner/type/locale 제목 캐시와 리시트. 기존 폰트·프레임 시각 인자를 보존한다. |
| `runtime_perk_overlay_renderer.gd` | 기존 caption/receipt/title API와 title-cache 조회의 위임만 추가. 일반 능력치 띠는 기본 flag false. |
| `victory_reward_polish_visual_qa.gd` | spy를 facade의 사용되지 않는 텍스트 메서드에서 status 모듈의 실제 text 의존성으로 이동. 별도 캡처 출력 경로 환경 변수 지원. |

stats 모듈은 각 draw 시작에 제목 리시트를 비워 작은 창이나 일반 선택으로 전환할 때 이전 보상 제목 리시트를 재사용하지 않는다. reward 모듈은 해당 결과를 자기 리시트에 조합한다. 캐시/리시트의 소유권과 facade 호환 표면을 architecture/ownership ledger에도 기록했다.

| 검증 | 래퍼 exit / 터미널 | 결과 |
| --- | --- | --- |
| `victory_reward_polish_smoke` 최종 | 0 / `victory_reward_polish_smoke: ok`; `Smoke summary: PASS=1 FAIL=0 TOTAL=1` | GREEN |
| status 카운터 생략 임시 해제 | 1 / `VICTORY_POLISH R2 actual counter draw calls are absent`; `Smoke summary: PASS=0 FAIL=1 TOTAL=1` | 의도한 RED, finally 원복 |
| touched 5-script warning scan | 0 / `gd_warning_scan: checked 5/5`; `Godot warning scan passed with no GDScript warnings.` | GREEN |
| Vulkan 3해상도×2캐릭터 | 0 / `victory_reward_polish_visual_qa: ok`; `VICTORY_REWARD_POLISH_VULKAN_PASS phase=after engine_exit=0` | GREEN |
| headless load | 1 (engine 0) / graceful headless shutdown 완료 후 `Godot headless load check emitted an error despite exit code 0` | 환경 RED |
| scoped diff / 패치 적용 사전 검사 | 0 / 진단 없음 | GREEN |

스모크는 실제 reward start/update/draw와 legacy draw를 통과하며, 6개 상태의 캡션 비겹침·카운터 0/>0·이름 분기·캐시 무효화·Continue 크기를 검증한다. 새 spy 경로가 실제 카운터 복구를 검출함도 확인했다. 반증 후 최종 정상 스모크와 Vulkan을 실행했다.

이전 승인 `after_measurements.json`과 이번 6개 측정 dictionary는 모두 동일하다. LIVE stats_budget 284, MIN 269, capacity 10, Continue 300×58, tray overlap 132px²를 유지했다. 캡션/버튼/개인명 제목 ROI와 정보칸 crop 모두 변경 픽셀 0이다. 전체 화면은 상태/효과를 포함해 2,444~8,722픽셀 차이가 있어 전체 이미지 동일성은 주장하지 않는다. 760×750의 능력치 띠 부재도 기존과 같다.

headless load의 고유 오류 20종은 이전 검증과 같은 unified button 6종 import 산출물 및 `main_menu.tscn` ext_resource 누락이다. 캐시를 추가 준비하거나 import를 실행하지 않았다. 포커스 로그에는 기존 threaded prewarm/ObjectDB 종료 경고가 남아 있으며, 전체 프로젝트 GREEN이나 nightly 통과를 의미하지 않는다.

관제탑 산출물:

- [migration.patch](art_candidates/victory_reward_polish_20260913/split_migration_144d8eabf/migration.patch): 현재 본 트리 WIP 기준 10경로 패치. 4개 renderer와 owner 문서를 수정하고, 본 트리에 없는 landed smoke/QA 두 스크립트와 UID를 공급한다. 기존 staged 삭제는 이번 작업에서 변경하지 않았다.
- [baseline_manifest.json](art_candidates/victory_reward_polish_20260913/split_migration_144d8eabf/baseline_manifest.json), [patch_manifest.json](art_candidates/victory_reward_polish_20260913/split_migration_144d8eabf/patch_manifest.json): 입력 WIP 및 결과 SHA-256. 패치 생성 시 본 트리 스냅샷 drift 0.
- [검증 로그](art_candidates/victory_reward_polish_20260913/split_migration_144d8eabf/logs/), [픽셀 비교](art_candidates/victory_reward_polish_20260913/split_migration_144d8eabf/pixel_comparison.json), [실측·캡처](art_candidates/victory_reward_polish_20260913/split_migration_144d8eabf/qa/).

현재 본 트리에서 아래의 읽기 전용 검사를 실행해 exit 0을 확인했다. 실제 적용은 관제탑 소유다. 추가 WIP가 들어온 경우 manifest와 패치 문맥을 다시 확인해야 한다.

```powershell
git apply --check --whitespace=error-all C:/codex_gate_trees/victory_reward_polish_20260913/docs/art_candidates/victory_reward_polish_20260913/split_migration_144d8eabf/migration.patch
```

검증 소스와 원본 로그는 `C:/codex_gate_trees/victory_reward_polish_20260913/godot/.godot/victory_split_migration/`의 스냅샷/리시트 및 해당 격리 트리 `godot/scripts/hud/`에 남아 있다. headless load 원본 15,684,820 bytes는 원본 SHA를 기록하고 고유 오류/종료부만 추출했다. 분할 WIP는 검증용으로 격리 트리에 남기며, 이 인계의 커밋 범위는 패치·증거·보고서다.
