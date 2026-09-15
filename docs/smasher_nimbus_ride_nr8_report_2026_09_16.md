# NR-8 근두운비행 개편 검증 보고서

상태: **review_pending**. 구현·검증을 마친 격리 후보이며 착지는 관제탑 소유입니다.

- 기준: `73defdafd474cbdb41a0d03546726f5f07e5a74e`
- 브랜치: `codex/nimbus-ride-nr8-20260916`
- 작업 트리: `C:/codex_gate_trees/frame_cost_p1_20260911`
- 본 트리 편집·통합·푸시는 수행하지 않았습니다.
- 지시문: [NR-8 계약](smasher_nimbus_ride_nr8_codex_directive_2026_09_16.md)

## 구현과 소유 경로

| 계약 | 구현·검증 |
|---|---|
| N1 비용 200 | 설정의 비용과 최소 기력을 200으로 맞췄습니다. 상태 → Smasher controller → actor result applier의 기존 기력 반환 경로로 발동 프레임에 한 번 차감합니다. 199 거부, 200→0, 500→300, 홀드 중 중복 차감 없음이 통과했습니다. |
| N2 12초 지속 | LAUNCH 시작에 12초를 설정하고 이후 `fps_scale / 60`만큼 감소시킵니다. 12초에 LAND를 시작합니다. 시작·절반·만료, 0.5/1/2 배율, 일시정지, 잠금 중 만료, reset 및 snapshot 왕복을 검증했습니다. |
| N3 드레인 제거 | 초당 30 소비와 기력 0 착지 분기를 제거했습니다. 발동 이외 프레임의 반환 기력은 입력과 같습니다. 아이템 투척·허공환영 차징 중에도 유지됩니다. |
| N4 기력 획득 | 실제 패들 접촉은 IDLE/LAUNCH/FLY/LAND 모두 100→150으로 증가합니다. 활주·후딜은 차단을 유지합니다. 구름 잔상은 이벤트 처리자가 `nimbus_trail_hit`를 표시해 획득을 막습니다. 기존 파동 태그도 유지하며 잔상·파동의 기력 100 유지와 1회 반사를 검사했습니다. |
| N5 방향전환 | 반전 시 가속·방향전환 감속 모두 /1.15입니다. 이동속도 ×1.8과 순방향 감속은 유지됩니다. |
| 지속 바 | playfield context가 준비된 스킬 아이콘 맵을 전달하고 effects drawer가 `nimbus_ride` 키로 공용 스택과 sustained drawer를 사용합니다. 새 자산 로드나 이미지 가공을 draw 경로에 추가하지 않았습니다. |
| 문구·컷인 | KO/EN/ZH/JA/ES/PT-BR/RU 설명, 비급 상세, 컷인의 `motion_hint`, 툴팁 `12초 · 기력 200`을 동기화했습니다. 컷인 테스트는 실제 unlock showcase가 새 설정을 받는 경로를 검사합니다. |

기존 도술 착지, 파동 수명·보상, A/D 활공, 봉인, 활주 토큰, 정화, 천선무 연계, RNG 분리, actor context 7키 계약도 focused 검사에 포함됩니다.

## 검증

| 구분 | 결과 |
|---|---|
| 기능 GREEN | 최종 wrapper exit 0, `Smoke summary: PASS=7 FAIL=0 TOTAL=7` |
| 지속 바 GREEN | `routes=18 cases=252 failures=0`, 7개 언어 × 2개 LOD, 근두운 아이콘·6/12 잔여·스택 0 확인 |
| 경고 GREEN | `run_warning_scan.ps1 -Paths`, 변경 GDScript 16개, 경고 0, exit 0 |
| 로드 GREEN | `run_headless_load_check.ps1`, graceful headless shutdown complete, exit 0 |
| Vulkan GREEN | 실제 main scene, Forward Mobile / Vulkan / RTX 5070, 760×750, wrapper exit 0 |
| 등록 GREEN | CI/pre-push 각각 580개, 목록 차이 0. locale 2종과 unlock showcase 검사를 양쪽에 추가했습니다. |
| Git tree inventory GREEN | staged immutable tree 검사 exit 0, tests=580 / missing=5 / allowed=5 / new=0 / stale=0. 기존 allowlist의 다른 작업 누락 5개는 별도로 유지됩니다. |
| 하네스 GREEN | `verify_agent_harness.ps1` exit 0, mirror 64개 및 관련 fixture 통과 |
| diff GREEN | `git diff --check` 통과 |

최종 focused 목록:

- `smasher_nimbus_ride_smoke.gd`
- `language_settings_smoke.gd`
- `language_settings_locale_policy_smoke.gd`
- `runtime_perk_unlock_showcase_smoke.gd`
- `sustained_timer_gauge_unified_smoke.gd`
- `smasher_nimbus_launch_fx_smoke.gd`
- `smasher_nimbus_cloud_trail_render_smoke.gd`

실제 300px 툴팁에서 줄 수는 KO 7 / EN 8 / ZH 5 / JA 7 / ES 8 / PT-BR 8 / RU 8이며, 8줄 예산 안에서 원문 전체가 보존됩니다.

## 의도적 RED 반증

각각 독립 임시 패치를 적용하고 실제 smoke wrapper의 exit 1과 실패 종결을 확인했습니다. 임시 패치는 모두 제거했으며, 제거 후 위 7개 검사를 다시 통과했습니다.

| 역패치 | 관측 |
|---|---|
| 초당 30 드레인 복원 | `FAIL failures=9`, 120프레임에 기력 60 소비, 500 발동 결과 299.5 |
| airborne 획득 게이트 복원 | `FAIL failures=3`, LAUNCH/FLY/LAND 패들 접촉 모두 100에 머묾 |
| 12초 자동 LAND 제거 | `FAIL failures=5`, 0.5/1/2 배율에서 12초 후 FLY 유지, hold-lock 만료·착지 쿨타임도 실패 |

## 실제 렌더 증거

![비행 6초 잔여 지속 바](qa/smasher_nimbus_ride_nr8_20260916/01_flight_remaining_6s.png)

- 잔여 6초, ratio 0.5, 기력 300, 스택 row 0, icon draw 1, chrome draw 2.
- 현재 Stage 1의 1334-unit 필드를 760×750 framebuffer에 표시했습니다. 생산 경로의 scale 0.5697151424로 좌표를 변환해 채움 픽셀 **117개**를 확인했습니다.
- 12초 만료 뒤 다음 실제 draw에서 스택 index -1 및 Nimbus draw receipt 소멸을 확인했습니다.
- PNG SHA-256: `370045f87fa8b368cbbb5906bfe859589101921ce819f4606bbe2548fe174371`

## 가정·보정·검증 범위

- 12초는 실제 벽시계가 아닌 게임 진행 시간입니다. LAUNCH를 포함하고, 조기 착지 시 바가 사라지며 기존 30초 쿨타임·300ms 재발동 잠금은 유지됩니다.
- 아이핑의 기존 controller 분기와 연습모드 정책은 변경하지 않았습니다. 진행 중인 게임·에디터를 종료하거나 headless import를 실행하지 않았습니다.
- 현재 기준선의 부트 요청 수는 361인데 오래된 smoke가 358을 요구했습니다. Nimbus 무자산 소유 계약에 맞게 총 개수 대신 해당 상태의 부트 등록 제외 및 FX 소유자 포함을 직접 검사하도록 바꿨습니다.
- 반복 FX 검사는 각 발동 전에 기력 500을 준비하도록 보정하고, 발동 실패 시 두 대기 루프가 멈추도록 phase 조건을 추가했습니다. 이전 fixture의 세 번째 발동은 기력이 부족해 대기했으므로 해당 작업 소유 headless 프로세스만 종료했습니다. 수정 후 FX 검사와 전체 focused 재실행은 통과했습니다.
- Vulkan의 첫 픽셀 검사는 canvas 좌표를 framebuffer 좌표로 오인해 실패했습니다. 생산 layout 변환을 적용한 재실행이 최종 증거입니다.
- 최종 Vulkan 로그에 `Leaked instance` 진단 65줄이 남습니다. serious engine error는 0이며 wrapper는 통과했지만, 누수의 변경 귀속과 프로젝트 전체 종료 누수 해소는 검증하지 않았습니다.
- 전체 nightly 및 전체 CI/pre-push 실행, 온라인 실전, 비경합 성능 측정은 수행하지 않았습니다.
- 로그는 격리 트리 `godot/.godot/nr8_logs/`에 있습니다. [검증 요약](qa/smasher_nimbus_ride_nr8_20260916/validation.txt)은 후보에 포함합니다.
