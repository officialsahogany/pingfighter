# M1 입력 감사 — 실로드아웃 정본 확정 전 차단

2026-09-09. 상태: **M1 미완료 / M1-1 입력 차단**. 이 문서는 성능 개선본이나
M1-1 하네스 수용본이 아니다. 실로드아웃 모드와 최적화 코드는 아직 추가하지 않았다.

## 작업 경계

- 사용자 정본: 본 트리의 `docs/stutter_audit_0902_m1_real_loadout_codex_handoff.md`.
- 고정 베이스: `9a1cdb4ec984d147cf509f0ecb434d18123a919e`.
- 격리 브랜치: `codex/m1-real-loadout-20260909`.
- 격리 트리: `D:/codex_tmp/bosspong_m1_real_loadout_9a1cdb4ec`.
- 본 트리 편집·착지·푸시 없음. 관제탑이 착지를 소유한다.
- 생성 전 `PreviewCreate -PlannedCacheGiB 40` 통과: 추가 예산
  68,082,361,959 bytes, reserve 85,899,345,920 bytes, 예상 잔여
  107,942,091,161 bytes. LFS smudge를 생략한 checkout이며 import cache는
  준비하지 않았다. 일부 기존 tracked binary의 LFS pointer 경고는 그대로 보존했다.
- 사용자 실플레이는 발견하지 않았다. 다른 세션의 측정 레인 점유 및 이후
  headless 검증 프로세스는 관찰했다. 이번 작업은 Godot를 실행하지 않았다.

## 확정된 입력 사실

원본: `D:/tmp/stutter_audit_0902/live_play_20260909_full/godot.log`.

- SHA-256: `79f5b3f3783911040a3a989c6a1096cd5417aab218942beeafc0f707b45c6562`.
- 19,869,959 bytes, 4,978 lines.
- Boundary/Gap/Physics/Samples 각각 **841창**.
- Spikes 799행, SpikeWindow 765행. 이들은 **집계창**이며 프레임 링이 아니다.
- 직렬화된 JSON Dictionary 후보 **0개**. 로그 tag 전수와 비성능 행도
  확인했으며 아이템/퍽/수호령 ID·레벨 상태 기록은 없다.
- `snapshot`/`inventory`라는 이름의 비용 라벨은 로드아웃 스냅샷이 아니다.
- 같은 디렉터리에는 `godot.log`와 355-byte `summary.txt`만 있다.
  사용자 데이터의 기존 `plaza_save*.cfg`는 지갑·광장 진행 상태이며,
  해당 전투 아이템·퍽·수호령 상태를 담은 `tower_run_save.cfg`는 발견하지 못했다.

재현 명령:

```powershell
py -3.12 godot/tools/audit_stutter_m1_source.py D:\tmp\stutter_audit_0902\live_play_20260909_full\godot.log --output docs/stutter_audit_0902_m1_source_audit_20260909.json
py -3.12 -m unittest discover -s godot/tools/tests -p test_audit_stutter_m1_source.py -v
```

[기계 판독 결과](stutter_audit_0902_m1_source_audit_20260909.json)는 전체 창의
통계를 `unfiltered_stage_statistics`에 따로 보존한다. 메타/외부 경합을 제외한
379창의 정본과 혼용하지 않으며 `acceptance=not_evaluated`다.

## 로드아웃 외의 재현 조건 차이

| 조건 | 실제 로그 | 베이스의 기존 프로브 |
|---|---|---|
| 렌더러 | 2행: Vulkan / **Forward+** / RTX 5070 | `run_stutter_f_probe.ps1:144`: `--rendering-method mobile` |
| 실제 창/해상도 | 101행 이후 826개 Boundary: **fullscreen, 3840×2160** | 같은 wrapper에서 windowed 760×750; `stutter_f_battle_perf_probe.gd:366`에서 boot 후 다시 760×750 강제 |
| FPS/물리 틱 | 72/72 | 72/72 |
| VSync | off | 실제 실행 receipt 재확인 필요 |
| 입력/로드아웃 | 사용자의 실제 입력, 보유물 상세 미기록 | `stutter_f_battle_perf_probe.gd:939`: 반복 SPACE·점수 rearm, 기본 smasher |

따라서 **로드아웃만이 차이라는 인과 결론은 현재 자료로 확정할 수 없다.**
실로드아웃 비용 재현과 픽셀 비교는 먼저 Forward+·3840×2160·동일 창 모드·
72/72·VSync off를 맞춘 프로브 receipt를 필요로 한다. 760×750 Mobile 수치는
원인 진단용으로도 이 차이를 명시해야 한다. 이 감사는 어느 차이가 몇 ms를
설명하는지 측정하지 않았다.

## 로드아웃 픽스처 정의 상태

| 필요한 필드 | 원본에서 확보한 값 | 연결할 production owner | 상태 |
|---|---|---|---|
| 캐릭터 | smasher | GameSelectionState | 확정 |
| 층/시작 맵 | S1~7; 4행 map_seed=1693100966, opening_variant=podo | stage selection / tower flow | 시작값만 확정 |
| 보유 아이템 ID·roll·강화, 장착 슬롯 | 없음 | mythic_item_runtime inventory/equipment facade | 차단 |
| 액티브 아이템 슬롯 및 사용 상태 | 없음 | active_item_runtime.grant_item_to_slot, scene slots | 차단 |
| 퍽 ID·레벨·융합 record·누적 성장 | 없음 | runtime_perk_state의 unlock save / tower reward mutation snapshot | 차단 |
| 수호령·장착 skill·레벨·duration | 없음 | lingpet_egg_runtime save snapshot / skill owners | 차단 |
| 장착된 플레이어 스킬 | 없음 | 캐릭터 skill config save snapshot; 퍽 보유와 별개 | 차단 |
| 랠리·스킬 입력 자극 | 입력 replay 없음 | production input/serve/ball/skill 경로 | 차단 |
| 프레임별 VFX·시전·보유물 상태 | 집계 라벨만 있음 | ring와 같은 frame/tick의 상태 기록 필요 | 미구현 |

해당 필드를 임의로 채운 구성은 실판에서 추출한 픽스처가 아니다. 외부 스냅샷
또는 사용자/관제탑이 지정한 근사 구성이 오면 출처, 단계별 값, 빠진 항목을
명시해 고정한다. 슬롯 수만 맞추거나 스킬 소유를 스킬 활성으로 간주하지 않는다.

## 비용 통계의 단위

핸드오프는 비용 표를 **전투 창 평균의 최대**로, `summary.txt`도
`p-avg 최대`로 기록한다. 이는 전체 프레임의 가중평균 또는 단일 호출 최대가
아니다. 입력 감사기는 셋을 각각 `max_window_mean_usec`, `weighted_mean_usec`,
`max_call_usec`로 구분한다.

실판 범위 재현 표에는 정본과 동일한 통계와 창 포함 규칙을 써야 한다. 원본
디렉터리에는 379창의 개별 행 번호 및 외부 경합 제외 시간표가 없다. 전체
841창에서 계산한 더 낮은 가중평균을 이용해 **이미 합 ≤7ms**라고 선언하는 것은
허용하지 않는다. 실로드아웃 수용 뒤의 전후 비교에도 같은 모집단·통계를 쓴다.

## 요청된 단계별 현재 판정

| 단계 | 수행/근거 | 판정 |
|---|---|---|
| M1-1 실로드아웃 모드·픽스처·실판 범위 재현 | 입력 감사 및 owner 경로 조사만 수행; 모드 추가·대표 구성 고정·비용 재현 미수행 | **입력 차단 / 미완료** |
| M1-2 S5·S7·S1 × 2, 링 ON | 신규 레그 **0/6**; 프레임별 주인/보유물 표와 비례 판정 없음 | M1-1 선행조건으로 유예 |
| M1-3 하위 top 3×2, 합 ≤7ms | 최적화 **0건**, 실로드아웃 재수집·픽셀 동일·역검증·교차 2쌍 미수행 | M1-1/2 선행조건으로 유예 |
| M1-4 S1~7 × 3 | 신규 레그 **0/21** | 미검증 |

아래는 사용자 정본의 **입력 기준**을 옮긴 것이다. 재측정 또는 개선 결과가 아니다.

| 층 | 정본 실판 전투 창 | 더블링 창 | 실판 % | M1 신규 레그 | M1 재판정 |
|---|---:|---:|---:|---:|---|
| S1 | 60 | 11 | 18.3 | 0/3 | 미검증 |
| S2 | 62 | 17 | 27.4 | 0/3 | 미검증 |
| S3 | 88 | 15 | 17.0 | 0/3 | 미검증 |
| S4 | 57 | 10 | 17.5 | 0/3 | 미검증 |
| S5 | 42 | 23 | 54.8 | 0/3 | 미검증 |
| S6 | 31 | 12 | 38.7 | 0/3 | 미검증 |
| S7 | 39 | 21 | 53.8 | 0/3 | 미검증 |

기본 로드아웃의 과거 0~6.8%는 어느 수용 판정에도 사용하지 않았다.

## 검증과 재개 입력

- 입력 감사기 실제 실행: exit **0**, terminal `M1_SOURCE_AUDIT ... sample_windows=841 json_candidates=0 acceptance=not_evaluated`.
- Python 검증 **5개 통과**: 스냅샷 비용 라벨의 오인 방지, 불완전 JSON의
  수용 방지, 창 평균 최대/가중평균/호출 최대 분리, 렌더러·실해상도 보존.
- 런타임 파일 변경 없음. `agent_operating_posture.md#validation-exemptions`의
  읽기 전용 조사·문서·도구 범위에 해당하여 Godot load/warning/Vulkan 검사를
  성능 증거처럼 실행하지 않았다.
- 재개 입력: **당시 로드아웃 스냅샷/대표 구성**과 가능하면 **379창 포함 목록 및
  외부 경합 제외 범위**. 이를 확보한 후 M1-1 모드/픽스처를 구현하고, 실제
  렌더 조건을 맞춘 상시 비용 재현부터 통과해야 후속 단계로 진행한다.

원본 로그와 사용자 저장 파일은 수정하지 않았다. 측정 레인 토큰 취득·차용·
삭제, 캐시 복사·reimport, 사용자 프로세스 종료는 하지 않았다.
