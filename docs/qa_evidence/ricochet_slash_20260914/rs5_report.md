# RS-5 검기파 — 관제탑 검토 후보

작업 시작 시 최신 본 트리 HEAD `f4ec0892ffff935754fb25018f666d7563b369ec`을 기준으로 삼았다.
`4667a1a04`의 후손임을 확인했고, 승인된 게이트 트리
`E:/claude_tmp/bosspong_sound_gate_db055c3e1`에서
`codex/viper-ricochet-slash-rs5-20260914` 브랜치로 작업했다.
본 트리 편집·통합·푸시는 하지 않았다. 착지는 관제탑 소관이다.
커밋 직전 읽기 전용 재스냅샷에서 본 트리 HEAD는
`7e0089af3390a8a63f5c3bb2b0584347015fc917`로 전진해 있었다.
후속 작업은 섞지 않고 작업 시작 기준선 위의 후보를 유지했다.

## 구현과 시점 해석

고정 부착을 최대 18프레임의 접촉 밀기로 교체했다. 접선 속도를 보존하면서 법선 방향의
겹침만 밀어내고, 실제 공 이동·벽·패들 충돌은 매 프레임 실행한다. 접촉 법선이 진행 방향에서
70도를 벗어나거나 거리가 반경 합 +6을 넘으면 즉시 이탈하며 공 속도를 덮어쓰거나
pending release를 만들지 않는다. capture 원 충돌·쿨다운·검기당 기력 +30·player hit 등록은 유지한다.
capture 프레임부터 blade speed cap 30을 활성화하고 충돌 쿨다운 6·impact boost 1을 적용한다.

**지시문의 위치 수식과 §2 8a의 공 스텝 후 거리 조건은 그대로는 동시에 만족하지 않는다.**
이미 이동한 검기 앞 28.3px에 공을 배치한 뒤 정상 공 스텝을 실행하면 거리가 56.185px가 된다.
별도 [시점 실험](rs5_phase_experiment.txt)에서 첫 프레임의 이 값을 확인했다.
사용자 결정의 정면 접촉 유지 조건을 우선해, 밀기 법선·겹침 해소에는 공과 같은 시점인
검기 이동 전 `contact_pos`를 사용한다. 기존 capture 원 충돌은 이동 후 검기 위치로 판정한다.
위치 보정은 `ball_pos + n * max(0, R+r-distance)`로, 떨어진 공을 끌어당기지 않는다.
검기와 공의 정상 스텝이 각각 한 번 진행된 뒤 정면 거리는 28.3px다. 보정 계수나 자석 효과는 없다.

18프레임 만료·보스 rect 접촉·검기 소멸은 기존 pending/consume 경로를 통해 검기 진행 방향의
`normalize(vel) × min(|vel|, 30)`으로 해제한다. 비활성화·freeze 조기 반환에서의 소비와
라운드 리셋의 과거 속도 폐기도 유지한다. 한 검기만 공을 밀 수 있고 혼천흑창 흑점이 소유한 공은
capture하지 않는다. 검기파 런타임의 `skip_ball_motion_step` 출현은 **0건**이다.

§4의 보스 넉백을 **±25.2**로 올렸다. 넉백 18프레임·감쇠 0.92·정지 임계 0.3,
스턴 27프레임·검기 속도 27.885·기력 90·쿨타임 7초는 유지한다.
원장과 한국어 설명, 기존 비한국어 영문 fallback 설명도 밀기·빗맞음 이탈 동작으로 갱신했다.
신규 VFX나 이미지 에셋을 제작하지 않았다.

## 검증

- **Focused GREEN**: 최종 wrapper exit 0, `PASS=5 FAIL=0 TOTAL=5`.
  `viper_ricochet_slash_smoke`는 **845 checks / 0 failures**이며,
  `chaos_spear_hit_release_smoke`, `chaos_spear_port_smoke`,
  `wall_leap_ball_passthrough_smoke`, `perk_fusion_character_skill_edge_smoke`도 통과했다.
- **Warning GREEN**: 변경 GDScript 5개 `run_warning_scan.ps1 -Paths`, wrapper exit 0 / 경고 0건.
- **Vulkan GREEN**: `run_ricochet_slash_windowed_qa.ps1 -Rs5`, wrapper exit 0,
  `RS1_WINDOWED_QA_PASS exit=0 Vulkan 760x750`. content scale DISABLED.
  실제 Player/BallUpdate/BallStepper/BallPhysics/WallBounce/Sprite/Tooltip 경로를 쓰는
  고정 fixture의 캡처 4장을 육안 확인했다. 전체 실플레이 체감 승인을 뜻하지 않는다.
- **의도된 RED 4건**: 아래 변이마다 wrapper exit 1과 해당 레그의 실패를 확인했다.
  네 변이 모두 SCRIPT ERROR는 없고, 원복 후 위 최종 5개 스모크를 통과했다.
- **Headless ENVIRONMENT RED**: wrapper exit 1 / engine exit 0, graceful shutdown 완료.
  ERROR 22,513 / SCRIPT ERROR 22. 줄바꿈을 복원한 SCRIPT ERROR 전체 메시지와 횟수가
  직전 RS-4 로그와 동일하다. Tower·메뉴 등의 누락 import cache/에셋 preload 종속 오류이며
  대표 3개 `.ctex` 부재를 확인했다. `Missing runtime perk icon`은 0건이다.
  전체 프로젝트 및 nightly GREEN을 주장하지 않는다.

| 필수 반증 | 실패 수 | 실제 검출 |
| --- | ---: | --- |
| 접선 성분 제거 (`n × v_n`) | 6 | 8b 접선 성분이 ±1.0849 대신 0, 정면 말기 오차도 발생 |
| 상한 30을 release에만 설정 | 54 | 8a 속도 26, 접촉 거리 26.415px; 8g capture cap 0 |
| 70도 앞면 조건 제거 | 4 | 양쪽 빗맞음 이탈이 frame 1 → 2로 지연, 벽 이탈 기대도 실패 |
| 넉백 16.8로 복귀 | 2 | 9의 양방향 ±25.2 상태 값 불일치 |

접선 제거 변이에서도 이 fixture의 공은 이탈했다. 지시문 괄호의 “영원히 안 이탈”을
관측 결과로 주장하지 않으며, 실제 접선 속도 보존 계약을 검증해 RED로 잡았다.
별도 시점 실험은 첫 정면 거리의 모순을 확인하는 진단이다. 원문 수식으로 바꾼 뒤 빗맞음 fixture가
첫 접촉부터 이탈해 후속 `ball_vel` 접근 오류 2건도 발생했으며, 필수 반증 4건에는 포함하지 않는다.

## 관측값과 증거

- 정면: capture를 frame 0으로 두고 frame 0–17 접촉 유지, frame 18 만료.
  정상 공 스텝 총 19회, 속도 27.885. 각 유지 프레임에서 거리 28.3±0.5·방향 dot≥0.99 확인.
- 빗맞음: 접선 오프셋 ±18px 모두 **frame 1 이탈**, 속도 21.5449 유지.
  진행 방향 기준 접선 성분은 각각 −14.5232 / +14.5233이다.
- 벽: 같은 입력 2회 결과 일치. frame 2에 공이 먼저 반사(x=745.7),
  frame 3 검기 반사 시 **carrying=false**, 공 x=725.407로 벽 안쪽을 향한다.
- [정면 +8프레임](rs5_frontal_push_plus_8.png), [빗맞음 이탈 직후](rs5_glancing_exit.png),
  [벽 반사 직후](rs5_wall_reflection.png), [300px 툴팁](rs5_tooltip_300px.png).
- [정방향·warning·Vulkan 발췌](rs5_validation.txt), [필수 반증](rs5_reverse.txt),
  [환경 오류와 cache 확인](rs5_environment.txt), [원본 로그·PNG·소스 SHA256](rs5_provenance.json).

원본 로그는 `E:/claude_tmp/rs5_*_20260914.log`, 증거 패커는
`E:/claude_tmp/rs5_pack_evidence.py`다. PNG는 기존 QA 디렉터리의 LFS 규칙을 따른다.
커밋 대상은 구현 7개 파일과 이 RS-5 증거 경로로 한정한다.
