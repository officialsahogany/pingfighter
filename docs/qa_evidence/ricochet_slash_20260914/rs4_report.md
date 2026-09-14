# RS-4 검기파 — 관제탑 검토 후보

기준선 `72d5bef82ea736e22939ee97d52eb3145f14a966`은 작업 시작 시 본 트리 최신 HEAD이며
`1101d6764`의 후손이다. 승인된 게이트 트리 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`을
재사용해 `codex/viper-ricochet-slash-rs4-20260914`에서 작업했다. 본 트리 편집·통합·푸시는 하지 않았다.

## 구현

| 요청 | 결과 |
| --- | --- |
| 검기 속도 +10% | 27.885 px/frame, 실제 발사 벡터 `(±21.36115, −17.92413)` |
| 공 딸려가기 | 접촉 시 18프레임 carry 시작. 검기 이동·반사 후 앞쪽에 부착하고 공 자체 이동을 건너뜀 |
| 보스 넉백 +40% | 방향에 따라 ±16.8, 기존 18프레임·감쇠 0.92·정지 임계 0.3 유지 |
| 보스 스턴 +50% | 27프레임 / 0.45초 |

carry 카운터는 볼 패스에서만 진행한다. 공 중심의 x는 `[공 반경, 폭−공 반경]`에 제한한다.
18프레임 만료, 검기 수명·천장 소멸, 검기 보스 적중, 현재/부착 예정 공 rect의 보스 겹침에서
부착을 중지하며 해제 프레임에는 공 위치를 보정하지 않고 `skip_ball_motion_step=false`를 반환한다.
해제 속도는 `normalize(vel) × min(|vel|, 30)`이고 기존 Viper blade cap 레인에 30을 설정한다.
실제 `BallUpdateController`가 그 프레임부터 일반 이동을 재개하며 일반 상한 26에 잘리지 않는다.

공 한 개를 검기 한 개만 잡는다. 기존 carrier가 배열 뒤쪽에 있어도 다른 검기의 판정을 막는다.
carry 중 intensity 등록은 한 번이며 기력 +30은 기존처럼 검기당 한 번이다. 해제 시 접촉 쿨다운
12프레임을 다시 시작해 즉시 재포획을 막고, 이후 재접촉은 허용한다.

공 비활성화·freeze 관측은 release를 예약하고 볼 업데이트의 조기 반환 전에 결과 딕셔너리로 소비한다.
라운드 리셋은 예약된 과거 속도까지 버리며 기존 `BallRoundState` 리셋/서브 스냅샷이 skip을 false로
정규화한다. 혼천흑창의 소유권이 우선하며 검기 취소가 혼천흑창의 공유 skip을 풀지 않는다.
공 위치·속도·기력에 `owner.set`을 추가하지 않았다.

툴팁 설명은 carry 동작으로 갱신했고 보스 기절 0.45초 행의 6개 로케일을 추가했다.
비한국어 초식 설명의 기존 영문 fallback 6곳도 동일 동작을 설명한다.
기력 90·쿨타임 7초, 수명 96·반경 14·반동 96·입력 잠금 0.4초와 기존 v2 아이콘은 유지했다.

## 검증 결과

- **Focused GREEN**: `run_smoke_tests.ps1` wrapper exit 0, `PASS=8 FAIL=0 TOTAL=8`.
  검기파 719 checks / 0 failures, `wall_leap_slash_facing_smoke`,
  `perk_fusion_character_skill_edge_smoke` 및 혼천흑창 5개 씰 통과.
  지시문의 `viper_chaos_spear_*` 파일명은 없으므로 실제 대응 파일인
  `chaos_spear_port_smoke`, `chaos_spear_hover_combo_smoke`, `chaos_spear_hit_release_smoke`,
  `chaos_spear_stage2_rock_absorb_smoke`, `chaos_spear_draw_transform_smoke`를 실행했다.
- **Warning GREEN**: 접촉 GDScript 10개 `run_warning_scan.ps1 -Paths`, wrapper exit 0 / 경고 없음.
- **Vulkan GREEN**: `run_ricochet_slash_windowed_qa.ps1 -Rs4`, wrapper exit 0,
  `RS1_WINDOWED_QA_PASS exit=0 Vulkan 760x750`. content scale DISABLED.
  실제 Player/BallUpdate/BallStepper/Sprite/Tooltip 경로를 쓰는 고정 fixture의 캡처를 육안 확인했다.
  전체 실플레이 체감 승인은 관제탑 후속이며 별도 신규 VFX는 만들지 않았다.
- **의도된 RED 4건**: 아래 각 변이에서 wrapper exit 1과 해당 레그 실패를 확인한 뒤 원복했다.
  이후 위 최종 8개 스모크를 통과했다.
- **Headless ENVIRONMENT RED**: wrapper exit 1 / engine exit 0, graceful shutdown 완료.
  ERROR 22,537 / SCRIPT ERROR 22이며 SCRIPT ERROR 메시지와 횟수는 직전 RS-3 로그와 동일하다.
  Tower·메뉴 등의 기존 누락 에셋 preload/종속 컴파일 오류다. `Missing runtime perk icon` 0건.
  전체 프로젝트·nightly GREEN을 주장하지 않는다.

| 반증 | 실패 수 | 대표 검출 |
| --- | ---: | --- |
| 속도 25.35로 복귀 | 18 | 레그 6/7 속도·반사 기대값 |
| carry skip=true 누락 | 64 | 레그 8 접촉 위치 오차 약 26px, 실제 공 스텝 이중 실행 |
| 해제 skip=false 누락 | 13 | 레그 8 해제 후 일반 스텝 호출 0, 공 이동 0 |
| 스턴 18·넉백 12로 복귀 | 4 | 레그 9 양방향 상태 수치 |

## 증거

- [접촉 +8프레임](rs4_carry_contact_plus_8.png): 남은 carry 10, skip=true, 기력 440.
- [벽 반사 직후](rs4_carry_wall_reflection.png): 검기 x=752, 공 x≈731.853, 공 vx≈−21.36115, 남은 carry 7.
- [해제 직후](rs4_carry_released.png): 남은 carry 0, skip=false, 속도 27.885 / cap 30.
- [툴팁](rs4_tooltip_300px.png): 검기파·기력 90·쿨타임 7초·carry 설명·보스 기절 0.45초.
- [정방향·warning·Vulkan 로그 발췌](rs4_validation.txt), [반증 로그](rs4_reverse.txt),
  [환경 오류 분류](rs4_environment.txt), [원본 로그·PNG SHA256](rs4_provenance.json).

원본 로그: `E:/claude_tmp/rs4_*_20260914.log`. 증거 패커: `E:/claude_tmp/rs4_pack_evidence.py`.
PNG는 기존 QA 디렉터리의 LFS 규칙을 따른다. 최종 staging은 위 구현과 이 RS-4 증거의 정확한 경로만 사용한다.
