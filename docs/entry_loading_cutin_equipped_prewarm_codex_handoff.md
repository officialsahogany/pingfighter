# 진입 로딩 2단계-1: 장착 기술의 컷인만 진입 때 데우기 (Codex 인계)

사용자 결정 2026-10-04: 진입 로딩을 줄이는 다음 작업으로 스킬 컷인 개선을 Codex 에 맡긴다.
컷인은 비트맵 시트라서 CLAUDE.md 분담상 로더와 예열 경로가 Codex 레인이다. 측정과 근거는 Claude 가
[진입 로딩 예산](entry_loading_budget.md) 도구로 냈다.

## 0. 기준 브랜치 (rev1, 2026-10-04)

첫 발행본은 HEAD 를 기준으로 했지만, 다중 페이지 컷인(철뢰격 v3·빙혼비격 v2·풍운천선무 v3·허공환영 v1·세린 팬텀킥 v14)과
그 렌더러는 9/4~9/5 Codex 작업이 미커밋으로 본 트리에만 있었다(첫 Codex 세션이 정확히 짚고 멈췄다).
사용자 결정("정식으로 쓴다")에 따라 Claude 가 그 작업을 격리 브랜치 `claude/cutin-multipage-base-20261004` 에 묶었다.
**기준은 이 브랜치의 커밋(전달 문구의 해시)이다.** HEAD `111260c0c` 위에 아래 묶음만 얹은 커밋이다.

기준 커밋에 들어 있는 것:
- 코드 5: `battle_skill_cutin_paths.gd`, `skill_cutin_overlay_host.gd`, `skill_cutin_standard_renderer.gd`, `skill_cutin_drive_renderer.gd`,
  `drive_cutin_fx_host.gd` (본 트리 작업본 그대로. 9/4 이후 HEAD 커밋 2건이 더한 줄은 모두 포함돼 있음을 확인했다)
- 자산 27(+`.import`·매니페스트 37): 다중 페이지 4종·세린 팬텀킥 v14 페이지, 미카판 단일 대체 시트, 드라이브·회천비륜·흡인장·한령탄 그림
- 스모크 4: `smasher_power_smash_cutin_smoke`(본 트리판에서 전신 컷인 효과음 진입점 단언 4개만 HEAD 동작인 "기존 파워스매싱 효과음 1회"로 바꿈.
  효과음 진입점은 다른 미커밋 작업이다), `smasher_drive_cutin_fx_host_smoke`, `smasher_shield_kiting_cutin_smoke`, `smasher_magnum_grip_cutin_smoke`

기준 커밋에 없는 것(본 트리에만 남은 다른 작업, 의존하지 말 것): `battle_entry_background_prewarm.gd`·`battle_pso_prewarmer.gd` 의 미커밋 변경
(기준 커밋은 HEAD판이라 메뉴 선적재는 대체 시트·드라이브만 데운다), `battle_resources` 의 풍운천선무 페이지 예열, 전신 컷인 효과음 진입점,
스킬 상태·번역 데이터 변경, 풍운천선무 전신 컷인·한령탄 컷인 스모크, 보스 전신 컷인.

기준 커밋에서 원래 실패하는 테스트(순수 HEAD 에서도 같은 메시지로 실패, 이 작업 탓 아님): `smasher_drive_cutin_smoke`(컷인 제목 4단언, 이름 변경 미반영),
`smasher_void_phantom_smoke`(보스 AI 상수 파싱 오류).

검증(Claude, HEAD 판 사설 프로젝트 + 묶음): 경고 스캔·헤드리스 로드 GREEN, 컷인 스모크 4 GREEN, 컷인 소비자 HEAD 스모크 10 GREEN
(`battle_boot_resource_prewarm_smoke` 는 4번 중 1번 "real active-item boot prewarm must finish" 로 실패했다. 액티브 아이템 예열의 시간 제한이라
디스크 경합에 흔들린다. 같은 상태 재실행 2번과 첫 실행은 GREEN), 위 원래 실패 2는 메시지 불변.
아래 1절의 수치는 본 트리(모든 미커밋 작업 포함)에서 쟀다. 부팅 예열은 기준 커밋에서도 16페이지를 다 읽으니 크기는 비슷하겠지만,
전후 비교는 기준 커밋에서 다시 잰다.

## 1. 근거 (실측)

`godot/tools/run_entry_loading_budget.ps1 -Legs 1 -ReadSet` 를 본 트리에서 스매셔 새 런(빈 저장, 1층, 챔피언)으로 돌렸다.
캐릭터 선택 확정부터 부팅 워밍업 완료까지 엔진이 읽은 바이트는 1168MiB 였고, 리소스 로더 목록으로 875MiB(75%)가 잡혔다.
그중 **스킬 컷인 시트가 457MiB(78파일)** 다.

| 컷인 | 기술 ID | 진입 때 읽는 것 | 크기 |
|---|---|---|---|
| 철뢰격 | `power_smashing` | v3 페이지 4장 + v2 단일 대체 시트 | 100 + 16MiB |
| 빙혼비격 | `ghost_shot` | v2 페이지 4장 + 단일 대체 시트 | 100 + 16MiB |
| 허공환영 | `void_phantom` | v1 페이지 4장(대체 시트는 빙혼비격 것 공유) | 100MiB |
| 풍운천선무 | `smasher_wheel` | v3 페이지 4장 + v1 단일 대체 시트 | 100 + 16MiB |

페이지 한 장은 25.0MiB 다(`compress/mode=2` BPTC 고품질, `size_limit=0`, 픽셀당 1바이트이므로 약 5120² 급).
스매셔 기본 장착은 `smasher_skill_config.EQUIPPED_SKILLS = ["drive", "power_smashing"]` 이다.
나머지 기술은 무공 선택으로 해금된다. 그래서 **새 런 첫 전투에 필요 없는 빙혼비격·허공환영·풍운천선무 약 330MiB(진입 읽기의 28%)** 를
진입마다 읽고, VRAM 에도 올린다. 세린도 같다. 기본 장착이 `["shadow_step", "marshal_kick", "blade_rush"]` 인데 진입 때
팬텀킥 페이지 4장(장당 25.0MiB, 100MiB)과 단일 시트(`viper_serin_phantom_kick_v14_page_0N`, `viper_phantom_kick_cutin_sheet`)를 데운다.

이 PC 는 디스크를 여러 세션이 함께 써서, 진입 시간의 대부분이 읽기 대기다. 측정 회차의 로딩 프레임 80~90% 가 단계 작업 1ms 미만인
기다림 프레임이었다. 읽는 양을 줄이는 것이 진입 시간을 가장 직접적으로 줄인다.

## 2. 현재 코드

| 위치 | 하는 일 |
|---|---|
| `scripts/hud/skill_cutin_overlay_host.gd` `_build_asset_prewarm_steps(normalized_character)` | 캐릭터만 보고 그 캐릭터의 모든 컷인 페이지와 대체 시트, 드라이브 정지 이미지를 예열 목록에 넣는다 |
| 같은 파일 `_get_cutin_profile(skill_name)` | 기술 ID → `sheet_path`(대체)·`sheet_paths`(페이지) 대응. 대응표의 정본으로 쓸 수 있다 |
| 같은 파일 `_get_cutin_sheet_texture(path)` | 캐시에 없으면 **그리기 경로에서** `_prewarm_cutin_sheet_texture` → `load_imported_texture` 로 동기 로드한다(페이지당 25MiB) |
| 같은 파일 `_asset_prewarmed_characters` / `_is_asset_prewarmed_for` | 완료 표시가 캐릭터 단위다. 장착이 바뀌어도 다시 데우지 않는다 |
| `scripts/core/battle_boot_resource_prewarm_controller.gd` `_prewarm_selected_character_module_assets_step` | 부팅 17단계(07 selected_character)에서 `prewarm_assets_for_character_step(character)` 를 부른다 |
| `scripts/ui/battle_entry_background_prewarm.gd` 352~363행 | 캐릭터 선택 대기 중 선적재. 호스트 목록을 손으로 베낀 사본이고 이미 어긋났다(파워스매싱은 v2 대체 시트, 미장착 빙혼비격 페이지 4장을 읽는다) |
| `runtime_perk_unlock_choice_apply.gd:85`, `runtime_perk_level_side_effects.gd:200`, `runtime_perk_unlock_swap_flow.gd:739` | 무공 선택으로 `<캐릭터>_skill_config.unlock_and_equip_skill` 이 불리는 세 곳 |
| `scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd:402` | 이어하기 런의 장착 복원(`EquippedSkillSnapshot.restore`). 부팅 19~20단계에서 일어난다 |

## 3. 바꿀 것

1. **대응표 한 곳.** 기술 ID → 컷인 페이지·대체 시트 대응을 한 정본 함수로 둔다(`_get_cutin_profile` 재사용 또는 `battle_skill_cutin_paths.gd`).
   예열 목록은 "캐릭터 + 장착 기술 집합"으로 만든다. 드라이브 정지 이미지처럼 항상 쓰는 것은 그대로 둔다.
2. **부팅 진입은 장착 기술만.** 17단계의 컷인 예열이 현재 장착 집합의 컷인만 데운다.
3. **이어하기 함정.** 17단계에는 아직 기본 장착만 보인다(복원은 19~20단계). 둘 중 하나로 막는다.
   (a) 17단계에서 이어하기 항목(`GameSelectionState.tower_resume_entry`)의 장착 스냅샷(`EquippedSkillSnapshot.KEY`)을 읽어 집합을 만든다.
   (b) 복원 뒤 재검증 단계(예: `prewarm_tower_resume_after_bootstrap` 또는 전투 진입 재검증)에서 빠진 컷인을 채우고, 그동안 입력을 열지 않는다.
   7/2 수호령 패널 필터가 바로 이 순서 때문에 실전에서 늘 빈 목록이었다. 가짜 저장소 씰로는 이 결함을 못 잡는다.
4. **해금 순간에 뒤에서.** `unlock_and_equip_skill` 이 성공한 세 경로에서 그 기술의 컷인 페이지를 스레드 로드로 요청한다.
   무공 선택 창은 플레이어가 읽는 시간이라 이때 데우면 체감 비용이 없다. `ProjectResourceLoader` 의 2단 바운드와
   교차 경로 규칙(GRT-005)을 지키고, 메인 스레드 동기 로드는 하지 않는다.
5. **층 전환이 장벽.** 스테이지 전환 로딩의 런타임 예열이 현재 장착 집합 기준으로 빠진 컷인을 채운다.
   완료 표시는 캐릭터 단위가 아니라 장착 집합이나 경로 단위로 바꾼다.
6. **그리기는 동기 로드 금지.** 발동 때 페이지가 준비되지 않았으면 `_get_cutin_sheet_texture` 가 읽지 말고 요청만 건다.
   그 발동은 컷인을 건너뛰거나 가벼운 대체(정지 이미지)로 그린다. 컷인은 연출이라 게임플레이는 그대로다.
   어느 쪽을 골랐는지 이유와 함께 보고한다. 기본안은 건너뛰기 + 경고 로그 1회다.
7. **대체 시트.** 페이지판이 준비되면 단일 대체 시트(v1/v2)는 쓰이지 않는다. 진입 예열에서 빼도 되는지 판단해 보고한다.
   빼면 기술당 16MiB 가 더 준다. 빼지 않으면 이유를 적는다.
8. **선적재 사본 제거.** `battle_entry_background_prewarm.gd` 가 3번과 같은 정본 함수로 목록을 얻게 해서 다시 어긋나지 않게 한다.
   캐릭터 선택 대기 중에는 그 캐릭터의 기본 장착(새 런) 또는 이어하기 장착 기준으로 데운다.

범위 밖: 컷인 그림 해상도와 임포트 설정 변경(5120² 페이지를 2560² 로 낮추면 4배 준다. 그림 품질 판단이 걸려 별도 결정),
다른 캐릭터의 컷인 그림 추가.

## 4. 완료 조건 (전부 충족해야 끝)

1. 스매셔 새 런 진입의 `read_set.tsv`(`run_entry_loading_budget.ps1 -Legs 1 -ReadSet`)에 빙혼비격·허공환영·풍운천선무 페이지와
   그 대체 시트가 없다. 같은 트리에서 전후 `read_mib` 를 재서 감소량을 보고한다(기대 약 300MiB 이상).
2. 세린 새 런 진입에 팬텀킥 페이지·시트가 없다(기본 장착이 아니면).
3. 해금 기술이 든 이어하기 런으로 진입하면 첫 발동 전에 그 컷인이 준비돼 있다. 실제 이어하기 경로를 관통하는 씰로 보인다.
4. 무공 선택으로 기술을 해금하면 그 컷인 요청이 즉시 걸리고, 다음 층 전환 로딩이 끝날 때 준비돼 있다. 실제 해금 경로 씰.
5. 준비되지 않은 컷인 발동이 그리기 경로에서 동기 로드를 하지 않는다. 동기 로드를 되살리면 실패하는 반증 RED 를 남긴다.
6. 메뉴 대기 선적재와 부팅 예열이 같은 정본 목록을 쓴다는 씰이 있다.
7. 표준 게이트: 집중 스모크(역방향 포함), `run_headless_load_check.ps1`, `run_warning_scan.ps1 -Paths`, `git diff --check`,
   CI·pre-push 목록 동기화, Vulkan 실창에서 해금 직후 첫 컷인 캡처.
8. 문서: [진입 로딩 예산](entry_loading_budget.md) 에 전후 `read_mib` 한 줄, 소유 원장 또는 체크리스트에 컷인 예열 계약.

막히면 분류해 기록하고 다음 항목으로 넘어간다. A 설계 결정 필요, B 선재 RED, C 환경(디스크 경합·타 세션), D 자산 부재, E 기타.
기록된 막힘은 끝난 항목으로 친다.

## 5. 측정 방법

- 판정 지표는 `read_mib` 다. 같은 트리에서 거의 일정하다(±3%). CPU 와 벽시계는 이 PC 에서 경합 때문에 80~90% 흔들리므로 참고만 한다.
- 전후 비교는 같은 트리에서 한다. 본 트리는 다른 세션 WIP·재임포트와 경합하니 격리 트리를 권장한다.
- 러너는 표준 래퍼 규칙(`-AllowDuringPlay`, BelowNormal, 측정 레인 플래그 존중)을 따른다.

## 6. 규칙

- 격리 브랜치에 커밋해 SHA 를 보고한다. 본 트리 편집·통합·푸시 금지. 착지는 관제탑이 한다.
- 동기 로드로 "준비됨"을 흉내 내지 않는다.
- 기준선은 `claude/cutin-multipage-base-20261004` 브랜치의 커밋(전달 문구의 해시)이다. `-ReadSet` 측정 기능도 그 커밋에 있다.
  착지는 관제탑이 기준 커밋과 후보를 함께 작업 브랜치 HEAD 위로 3-way 로 올린다.
