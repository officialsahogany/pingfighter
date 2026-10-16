# CPU 집합 계측과 동등성 시범

2026-10-16 후보. 측정 레인 허용 정책을 변경하지 않는다. 소유권은 표준
`measurement_lane_ownership.ps1`의 획득·검사·반납을 사용한다.

## 단위와 실행 옵션

- 진입 예산: `other_cpu_cores = (시스템 busy CPU초 - 엔진 CPU초) / 경과초`.
  조용함은 **≤1.6**, 외부 I/O **≤10MiB/s**도 만족해야 한다.
- 실플레이: `external_cpu_cores = 관측한 Godot 외 프로세스 CPU초 합 / 경과초`.
  경합은 **≥4.0**이다. 관측 불가/새로 생김/종료된 프로세스 누락 한계는 유지한다.
- 백분율은 보고용이고 표본마다 `logical_processors`를 기록한다. 옛 %만 있고 논리 수가
  없으면 CPU는 `UNOBSERVED`다. 현재 PC의 32나 과거 PC의 16을 임의 대입하지 않는다.
  수가 있으면 `% × 논리 수 / 100`으로 변환한다. 명시적 cores 필드가 우선하며,
  명시적 null을 퍼센트로 채우지 않는다.
- 진입 실행기의 `-MeasureCpuSet inherit`가 기본이다. 부모 affinity를 상속하며 setter를
  호출하지 않는다. `0xFFFF0000` 같은 16진수 마스크도 가능하다. 직접 만든 launcher와 확인된
  엔진 자식에만 적용하고 confirm marker ACK 전에 검증한다. 첫 명령부터 suspended-start로
  제한하는 기능은 아니다.
- 사용자 대화형 Godot 게임(다른 worktree/호환 내보내기 포함)이나 `F:\sk2kor*` AboveNormal
  게임이 있으면 0~15를 포함한 **명시 마스크만** 거부한다. 기본값 `inherit`는 플레이 중에도
  기존처럼 BelowNormal에서 실행하며 부모 affinity를 유지한다. 실행 직전 플레이 감지 여부와
  PID를 `playing_at_launch`, `play_process_ids`로 기록한다. 다른 프로세스의 affinity는 변경하지 않는다.
- `launcher_parent_affinity`, 실제 `applied_affinity`, 엔진의 직접 부모 마스크를 남긴다.
  프로세서 그룹이 둘 이상이면 실패한다. 마스크는 허용 CPU 집합이며 실제 CCD 체류율은 아니다.

## CPU 집합 안팎 보고

`measurement_cpu.ps1`은 숫자 API `NtQuerySystemInformation(8)`로 논리 프로세서별
kernel+user-idle 누적 시간을 읽어 번역된 카운터 이름에 의존하지 않는다.
[Microsoft API 계약](https://learn.microsoft.com/en-us/windows/win32/api/winternl/nf-winternl-ntquerysysteminformation).

`cpu_set.other_cpu_inside_cores`는 대상 마스크 안 busy 합에서 대상 CPU초를 뺀 값,
`other_cpu_outside_cores`는 밖 busy 합이며 모두 경과초로 나눈다. 커널/DPC/인터럽트도 포함하므로
개별 프로세스의 코어별 추적은 아니다. 표본 경계 시각 차이에 따른 음수는 0으로 제한한다.
PID/생성시각/마스크/논리 수가 달라지면 `unobserved`다. 실행기는 주기적 마스크 변경도 회차
무효로 처리한다. 관측 사이에 바뀌었다가 돌아오는 경우까지 검출했다고 주장하지 않는다.

실플레이 observer의 `-Watch -MeasureProcessId <엔진 PID>`는 같은 분해를 별도 표본 구간으로
보존한다. 미지정이면 null이고 대상 affinity는 변경하지 않는다. calibration의 CPU 최고값도
`external_cpu_peak_cores`다. 과거 `%` CPU calibration은 무시하고 disk/GPU는 유지한다.
새 calibration 도구 schema 2로 산출할 수 있지만 이번 작업에서 기준을 다시 재지는 않는다.

## 시범 실행과 해석

```powershell
./godot/tools/run_cpu32_equivalence.ps1 `
  -ProjectPath <준비된-격리-Godot-프로젝트> `
  -LaneToolsPath <표준-레인-도구-폴더> `
  -EvidenceRoot <새-증거-폴더> -Rounds 5
```

기본 측정 마스크 `0xFFFF`, 반대쪽 `0xFFFF0000`, 부하 16스레드·Normal·최대 1200초다.
회차 종료 직후 stop 신호와 `finally`로 직접 만든 부하만 정리한다. 엔진/검사기는 BelowNormal이다.
quiet A / 반대 CCD / quiet AA / 같은 CCD의 순서를 라운드마다 회전하고 각 5회 이상 계획한다.
기존 진입 러너의 시드 460283828·첫 보스 podo를 사용하며 예산 JSON은 바꾸지 않는다.

각 회차 전 30초 동안 플레이, 모든 SK2 경로 프로세스, 다른 Godot/측정 호스트, 레인,
기존 32MiB/s Git/LFS I/O guard를 검사한다. 실행 중에도 재검사하고 오염 시 회차를 무효화한다.
A(다른 측정/레인/I/O), B(플레이), C(도구/환경), D(설계)의 차단과 원값을 보존한다.
다른 프로세스 종료·affinity 변경·레인 우회는 없다.

사전 기록 규칙: 반대 CCD의 전체 범위가 A/AA를 합친 최소~최대 안에 있어야 하고,
같은 CCD 중앙값이 A/AA 최대보다 커야 감지력이 있다. 비교 지표는 **원값 `cpu_seconds`,
`wall_seconds`, `frames`**다. 지표별 각 조건 5개 이상이 필요하고, 관측한 회차에 입장 거부나
원값 누락이 하나라도 있으면 해당 규칙은 `UNOBSERVED`다. 조건별 중앙값·최소·최대·표본 수와
입장 허용/거부 수·이유를 `result.json`에 남기며 자동 채택하지 않는다.

2026-10-16 리뷰 R2를 사용자 승인으로 채택했다. **실험에서만** 명시 마스크 회차의 조용함을
집합 안 다른 CPU초/초 ≤1.6 및 외부 I/O ≤10MiB/s로 정의한다. `inherit` 회차는 전역 CPU
기준을 사용한다. A/AA/반대 CCD는 이 조용함이 입장 조건이고, 같은 CCD는 경합을 만드는
반증이므로 유효한 원값만 요구한다. 관측 불가/비정상 수치는 조용함으로 보지 않는다.

별도 `experiment_admission`에 정의·범위·판정·입장 여부를 남긴다. 기존 `contention`과
`quiet_cpu_seconds`·`quiet_wall_seconds`는 전역 기준으로 보존하므로 부하 회차에서 null일 수 있다.
**진입 예산 러너의 전역 판정과 공유 레인 허용 정책은 바뀌지 않는다.** 이번 채택은 실험 해석
정의의 채택이며, CCD 분리의 성능 동등성이나 착지 기준 완화를 승인한 것이 아니다.
시범은 현재 BIOS 기본·Process Lasso 없음·현재 전력 상한 한정이며 설정을 변경하거나 firmware
설정을 직접 검증했다고 주장하지 않는다.

`read_mib` 정의·예산은 CPU 수/마스크와 무관하다. 정의 전후의 ‘조용함/경합’ 분류를 직접 비교하지
말고 CPU초/초 원값을 비교한다. 진입 이력 자동 비교 키에 정의 버전·마스크·논리 수가 포함된다.
같은 캐시·렌더러·시드인지도 별도로 확인해야 한다.
