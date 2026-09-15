# PW-6 배치 B — 와이드 플레이어 이동·활주

상태: **review_pending**. 착지는 관제탑 소유입니다.

- 기준선: `77bd8647e2f1785c43d8393b069387d9a1488c58`
- 지정 트리: `C:/codex_gate_trees/m6_highlight_20260911`
- 브랜치: `codex/wide-player-movement-20260915`
- 범위: PW-6 지시서의 **배치 B만**. 데스크톱 풀블리드 전장에 적용합니다.
- 본 트리 파일 편집·통합·푸시는 수행하지 않았습니다.

## 구현과 소유 경로

`battle_playfield_width_policy`가 이동 **1.5**, 활주 거리 **1.3**을
소유합니다. 760 전장은 두 배율 모두 1.0을 반환합니다.

공용 플레이어 설정 빌더에서 최고속도 배율·가속·방향 전환 감속을
합성합니다. 놓았을 때 감속은 그대로입니다. 마지막 선택적 탑승 덮어쓰기
훅은 와이드 배율 뒤로 이동했습니다.

일반·연속·반쪽·소울버스트 활주와 센서 활주의 두 시작 지점이 전장 폭을
`smasher_dash_state.start`에 전달합니다. `compute_dash_distance_multiplier`는
퍽/주사위 배율과 전장 배율을 합성하고 시작 스냅샷에 한 번 저장합니다.
기존 직접 호출은 기본 폭 760으로 호환됩니다. 해당 시그니처를 사용하는
융합 스모크의 가짜 상태도 함께 갱신했습니다.

5캐릭터 컨트롤러 모두 공용 활주 상태를 사용합니다. 세린 그림자 활주의
`ShadowDashDistance`, 활주 분신, 반환보·링 대시, 온라인 복제는 기존
`dash_distance_multiplier` 스냅샷을 소비합니다. 세린 도달거리와 일반
컨트롤러 이동은 실행 검증했고, 나머지 스냅샷 소비처는 코드 경로를 감사했습니다.
TAB 이동·활주 수치와 배율 내역도 같은 전장 정책을 읽습니다.

## 기능 GREEN

| 검사 | 결과 |
| --- | --- |
| 5캐릭터 × 좌우 최고속도 | 760 대비 **1.5000배** |
| 5캐릭터 × 좌우 기본 활주 | **210.0000 → 273.0000px**, 비율 **1.3000** |
| 거리 배율 1.03 합성 | **216.3000 → 281.1900px**, 비율 **1.3000** |
| 760 | 기존 최고속도·210px 활주 유지 |
| 근두운 | 기존 1.8과 합성해 2.7 |
| 세린 제트팩 | 기존 비행 배율과 와이드 배율 합성 |
| 센서·반쪽 활주 | 같은 전장 거리 채널 사용 |
| 세린 그림자 활주 | 시작 스냅샷에서 273px 도달거리 재구성 |
| 로프 반동 | 거리 퍽 유무 모두 **99.6757507px**, 소리 1회 |
| TAB 실제 행 | 760: 이동 6 / 활주 210, 와이드: 이동 9 / 활주 273 |
| 보스 가드율 | 와이드 **168/200 = 84.0%**, 760 **171/200 = 85.5%**, timeout 0 |

통과한 focused 씰 9개:

- `wide_player_movement_scale_smoke`
- `stage1_wide_player_movement_scale_smoke`
- `stage1_wide_boss_guard_rate_smoke`
- `player_rope_bounce_smoke`
- `boss_rope_bounce_smoke`
- `mystic_dice_stat_apply_smoke`
- `viper_shadow_step_lockon_smoke`
- `soul_burst_dash_boost_free_dash_smoke`
- `perk_fusion_ball_event_hooks_smoke`

래퍼 로그는 `godot/.godot/pw6_b/` 아래 `green_final.log`(5개),
`guard_rope_shadow_final.log`(3개), `fusion_consumer.log`(1개)입니다.
각 묶음은 wrapper exit 0, `All Godot smoke tests passed.`로 확인합니다.

추가 GREEN: `load_retry.log`의 정상 graceful shutdown 및 headless load,
`warning_final.log`(8개) + `fusion_warning.log`(1개)의 GDScript 경고 0,
`git diff --check`, `harness.log`의 하네스/스킬 미러 검증.
`inventory.log`는 CI/pre-push 570개 락스텝, 기존 허용 누락 5개,
신규 누락·stale·오류 0입니다. 전체 focused 570개를 실행했다는 뜻은 아닙니다.

## 의도적 RED와 원복

| 반증 | 실제 실패 | 로그 |
| --- | --- | --- |
| 이동 노브를 1.0으로 임시 복원 | wrapper exit 1, 실패 assertion 31개 | `red_movement_knob.log` |
| 활주 시작에서 전장 거리 채널 우회 | wrapper exit 1, 실패 assertion 43개 | `red_dash_bypass.log` |

두 반증은 좁은 패치로 주입·원복했고, 원복 뒤 새 씰과 소비처 검사를
다시 통과했습니다. 로프 반동은 활주 거리가 바뀌는 두 조건에서도 같은
실이동 거리로 검증해 활주 배율과의 독립성을 확인했습니다.

## Vulkan / 픽셀 GREEN

실제 프로덕션 전투 장면, Windows Vulkan mobile 렌더러,
**1920×1080**에서 공용 설정·의존성 빌더와 플레이어 컨트롤러를 호출했습니다.

- 활주 실이동: **273px**, 760 기준 **210px**, 비율 **1.3**.
- 플레이어 영역 변경 픽셀: **17,790개**. 시작/종료 화면을 직접 확인했습니다.
- 기존 로프 접촉 렌더: 밝아진 링 픽셀 **2,901개**, 반동 **99.6758px**.
- wrapper exit 0, serious engine error 0, `Vulkan HEAD_art` 및 `tree_quit` 확인.

증거:

- [활주 시작](../godot/.godot/pw2/captures/pw6_b_35400_20260915145612386_dalji_stage1_1920x1080_wide_dash_start.png)
- [활주 종료](../godot/.godot/pw2/captures/pw6_b_35400_20260915145612386_dalji_stage1_1920x1080_wide_dash_end.png)
- [로프 반동 종료](../godot/.godot/pw2/captures/pw6_b_35400_20260915145612386_dalji_stage1_1920x1080_rope_rebound_end.png)
- [Vulkan 엔진 로그](../godot/.godot/pw6_b/vulkan_35400_20260915145612386/engine.log)
- `godot/.godot/pw6_b/vulkan_final.log`, `vulkan_metrics.json`.

## 기준선 RED / 가정 / 미실행

- `character_info_live_stats_smoke`: 기존 소스명·루나비 이미지·수호령 두 번째
  액티브 능력치 관련 assertion **14개**가 실패합니다. 수정한 런타임 5파일을
  기준선으로 임시 원복한 `baseline_info.log`와 후보 `regression_retry.log`의
  실패 메시지 14개가 동일합니다. 이번 배치의 새 TAB 행 검사는 GREEN입니다.
  이 기존 실패와 해당 테스트 종료 누수는 별건으로 남깁니다.
- 백린 고정 8: 기준선 `lingpet_egg_runtime`에
  `apply_player_movement_config` 구현이 없습니다. 빌더의 선택적 훅 순서와
  속도 8 최종 덮어쓰기는 명시적 fixture로 검증했습니다. **실제 백린 탑승
  속도 8의 프로덕션 검증은 미실행**이며, 이 배치에서 새 탑승 구현을 만들지
  않았습니다.
- 전체 nightly, 전체 warning scan, 4K/모바일, 수동 체감 플레이는 미실행입니다.
- 기존 `WritheEmberMaterial` preset 및 일부 리소스 부재 경고는 남습니다.
  Vulkan 검사는 무경고 전체 프로젝트 인증이 아닙니다.

## 지정 트리와 자원 보존

착수 시 porcelain은 자산 유령 더티 **208개만** 있었고, 그 외 항목과
인덱스는 0이었습니다. `protected_asset_audit.json`에서 208개 전부
기준선 SHA-256 동일, 불일치 0을 확인했습니다. 이 목록에는 쓰지 않았습니다.

초기 로드/렌더 실패는 빈 임포트 캐시와 미실물화 LFS 소스 때문이었습니다.
필요한 소스는 LFS OID가 일치하는 것만 실물화했고, donor는 읽기 전용으로
사용했습니다. 소스·sidecar가 일치하는 임포트만 복사했으며, 남은 14개는
지정 트리 `.godot/pw6_b/editor_*`의 최소 창 모드 에디터에서 생성했습니다.
Windows용 14개 아티팩트의 소스/복사 해시 검증은 `import_windows.log`에
있습니다. 첫 복사 단계의 Android ASTC 부재는 플랫폼별 수집으로 해결했습니다.

본 트리 에디터를 종료하지 않았고 headless import도 실행하지 않았습니다.
자동화는 `-AllowDuringPlay`, BelowNormal, 고유 로그와 caller priority 복구를
사용했습니다. 캐시·로그·캡처·자산 실물은 커밋에서 제외하고 검토용으로 남깁니다.
작업 뒤 임포트 캐시는 약 2.88GB입니다. 새 worktree나 전체 시딩은 만들지
않았습니다. 트리는 후보 보호용 잠금을 유지합니다.
