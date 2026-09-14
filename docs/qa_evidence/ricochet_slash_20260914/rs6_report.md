# RS-6 검기파 — 관제탑 검토 후보

기준선은 작업 시작 시 본 트리 최신 HEAD
`379720be89a66c917470be6ed37071d699e27d61`이며, `60513ec64`의 후손임을 확인했다.
브랜치는 `codex/viper-ricochet-slash-rs6-20260914`, 작업 트리는
`E:/codex_tmp/bosspong_ricochet_rs6_20260914`이다. 본 트리 편집·통합·푸시는 하지 않았다.
착지는 관제탑 소관이다.

지정 게이트 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`은 확인 당시
`claude/viper-ricochet-slash-fx-20260914` / `73f54a1565900dcbe9aed51a7e80a28573c2ed20`에서
RS-FX-1 잠금과 미추적 texture cache·shader 파일을 포함해 사용 중이었다. 해당 트리는 읽기만 하고
별도 트리를 만들었다. LFS 자동 다운로드를 끄고 작업용 캐시 0.25GiB를 예약했다.
기본 잔여 예산 80GiB 검사는 통과하지 못했고, `-ReserveGiB 40`으로 조정한 보수적 검사에서는
가용 76,659,556,352 / 예상 추가 22,485,663,744 / 예상 잔여 54,173,892,608 bytes로 통과했다.
실제 집중 검증 준비는 source/.import 해시가 맞는 18개 에셋, 45개 파일, 약 5.4MB였다.

## 구현

- 공 판정을 축 뒤 80·앞 26, 반지름 22(+공 반경)의 캡슐로 바꿨다.
  현재 캡슐/현재 공, 이전 캡슐/이전 공, 앞끝 이동 세그먼트/공 이동 세그먼트 순으로 검사한다.
  `previous_ball_pos`가 없으면 `ball_pos - ball_vel * step`을 사용한다.
- 벽에 닿는 실제 지점을 계산해 앞끝 스윕을 반사 전·후 두 경로로 나눈다.
  과도하게 이동한 벽 밖 위치나 회전 전후 앞끝을 잇는 가짜 대각선을 사용하지 않는다.
  좌우 대칭 반증 fixture는 단일 대각선이라면 잡힐 공을 정상적으로 미포착한다.
- 보스도 같은 캡슐과 앞끝 스윕으로 검사한다. 세그먼트와 rect 네 변의 실제 최단 거리를 사용하며,
  코너 밖의 공백을 단순 확장 rect로 적중 처리하지 않는다. 스턴 27·넉백 ±25.2는 유지한다.
- 밀기 법선은 같은 시점의 캡슐 축 최근접점 기준이다. 법선만 밀고 접선 보존, 70도 앞면,
  거리 슬랙 6, 최대 18프레임, capture cap 30, 정상 공 스텝, 혼천흑창 우선권을 유지한다.
- `_end_push_contact`의 쿨은 4프레임이며 capture 직후 쿨은 12프레임이다.
  이탈 후 f+3까지 재포착하지 않고 f+4에서 다시 등록한다. 검기당 기력 +30은 반복 지급하지 않는다.

프로덕션 수정 범위는 상수, `apply_ball_motion`의 판정·접촉점, 판정 전용 helper 5개,
`_end_push_contact`뿐이다. `draw_effects`, `get_actor_draw_context`, `get_snapshot`,
입력·스윙·reset·consume 경계는 기준선 함수 본문과 동일하다. 새 스냅샷/렌더 컨텍스트 키도 없다.
`prev_pos`와 `ball_contact_kind`는 검기 엔트리 내부의 충돌 관측값이다.
[함수별 SHA256과 변경 범위](rs6_scope.txt)로 RS-FX-1과의 분리를 확인했다.
그 외 수정은 기존 씰과 QA 도구의 `-Rs6` 경로다. 원장·툴팁·아이콘·VFX 소스는 수정하지 않았다.

## 지시문의 수치 충돌과 적용한 해석

확정 표의 캡슐 정의를 우선했다. §3의 다음 예시는 그 정의와 동시에 만족할 수 없으므로
의미를 바꿔 통과 처리하지 않고, 실제 포함 관계와 미충돌 경계를 각각 검사했다.

| 항목 | 적용 및 근거 |
| --- | --- |
| 중심선 −100 / +30 미capture 예시 | 축 끝점 −80 / +26에서 각각 20 / 4px이므로 반경 36.3 안이다. 둘 다 hit로 검사하고, 밖인 −117 / +63을 miss로 검사했다. 중심선 포함 범위는 −116.3~+62.3px다. |
| 보스 −100 미적중 예시 | 6×6 rect를 쓰면 뒤 축 끝과 rect 사이가 17px이라 반경 22 안이다. −100 hit, −106 miss와 별도 코너 양·음성 경로를 검사했다. |
| 1프레임 정면 터널링 | 상대 이동 27.885+26=53.885가 RS-5의 합산 지름 2×28.3=56.6보다 작다. 해당 조건으로는 정수 프레임 사이 정면 누락을 만들 수 없다. 두 끝점 검사는 모두 빗나가고 (c)만 잡는 4프레임 delta를 사용했다. |
| 꼬리 옆면 capture | −70·접선 20은 타격 등록되지만 축 최근접점 법선이 진행 방향과 수직이다. 유지 계약인 70도 조건에 따라 같은 프레임에 이탈하며 위치·속도는 덮어쓰지 않는다. 타격 검출과 지속 밀기를 구분했다. |

스윕 사례는 이전 공을 `origin + d×70`, 현재 공을 `previous_ball - d×26×4`에 놓고
실제 `BallUpdateController.update(4/60)`를 실행했다. **누적 frame 4 / 첫 update에서 kind=3으로 capture**했다.
기준선 RS-5 런타임을 Git blob 그대로 임시 로드해 같은 입력을 준 별도 실행은
`hits=0, result={}` / wrapper exit 1로 실패했다. 이전 중심 거리 70, 현재 중심 거리 145.540이다.
정상 1프레임 정면 밀기는 별도 레그 8에서 계속 검증한다.

## 레그 8 관측값

| 항목 | RS-6 결과 / RS-5와 차이의 원인 |
| --- | --- |
| 정면 유지 | frame 0~17 유지, frame 18 만료, 정상 공 스텝 19회, 속도 27.885·cap 30. 최근접 앞끝과 거리 36.3±0.5, 중심과 거리 62.3±0.5, 방향 dot≥0.99. 이전 중심 거리 28.3은 반경과 축 앞끝이 바뀌어 유지할 수 없다. |
| 접선 ±18 이탈 | frame 2, 속도 24.3980 보존, 진행축 기준 접선 성분 ±14.5956. 반경이 28.3→36.3으로 커져 초기 법선 각도가 작아지므로 이전 frame 1·속도 21.5449와 달라진다. |
| 재포착 | 이탈 f=2, frame 5(f+3)까지 거부, frame 6(f+4)에 재포착. intensity는 두 번째로 등록하고 기력은 첫 +30만 유지. |
| 벽 엇갈림 | 같은 입력 2회 결과 일치. 더 앞에 놓이는 공이 frame 1에 먼저 반사한다. frame 3 검기 반사 시 이탈, 공 x=745.650으로 벽 안쪽을 향한다. 이후 x=745.599→745.549→745.499. 큰 캡슐의 벽 근처 법선 때문에 이전과 속도 방향·궤적이 달라지며, 정상 공 벽 반사/상한 레인이 이를 처리한다. |

## 검증 결과

- **Focused GREEN**: 최종 wrapper exit 0, `PASS=4 FAIL=0 TOTAL=4`.
  검기파 **938 checks / 0 failures**, `chaos_spear_hit_release_smoke`,
  `wall_leap_ball_passthrough_smoke`, `perk_fusion_character_skill_edge_smoke` 통과.
- **Warning GREEN**: 접촉 GDScript 3개, wrapper exit 0 / 경고 0건.
- **Vulkan GREEN**: `run_ricochet_slash_windowed_qa.ps1 -Rs6`, wrapper exit 0,
  `RS1_WINDOWED_QA_PASS exit=0 Vulkan 760x750`. 실제 Player/BallUpdate/BallStepper/BallPhysics/
  WallBounce/Sprite 경로의 고정 fixture에 QA 캡슐 윤곽을 덧그린 캡처 2장을 육안 확인했다.
  전체 실플레이 체감이나 병행 중인 RS-FX-1의 합본 승인을 뜻하지 않는다.
- **의도된 RED 4건**: 아래 변이에서 wrapper exit 1과 해당 레그의 실패를 확인했다.
  SCRIPT ERROR는 없고, 원복 후 위 최종 4개 스모크를 통과했다.
- **Headless ENVIRONMENT RED**: wrapper exit 1 / engine exit 0, graceful shutdown 완료.
  ERROR 22,816 / SCRIPT ERROR 22. 전체 SCRIPT ERROR 메시지와 횟수가 직전 RS-5 로그와 같다.
  Tower·메뉴 에셋의 기존 preload/종속 컴파일 오류이며 대표 `.ctex` 3개 부재를 확인했다.
  `Missing runtime perk icon` 0건. 전체 프로젝트·nightly GREEN을 주장하지 않는다.

| 필수 반증 | 실패 수 | 대표 검출 |
| --- | ---: | --- |
| 축 앞/뒤 0·반경 14 원으로 복귀 | 155 | 6c 꼬리 capture 누락, 앞쪽 rounded cap 누락; 확대된 접촉점/보스 계약도 실패 |
| 스윕 (c) 무시 | 3 | 6d capture 0, kind 0, 기력 320(기대 350) |
| 이탈 쿨 12로 복귀 | 10 | 6e f+4 재포착 누락, 쿨·등록 수 불일치 |
| 보스 판정 28×28 rect로 복귀 | 19 | 9b 꼬리·코너·스윕 적중 및 상태 값 누락 |

## 증거

- [꼬리 타격 순간](rs6_tail_contact.png): kind 1, hit 1, 기력 440, 측면 법선에 따른 즉시 이탈.
- [스윕 타격 frame 4](rs6_front_sweep.png): kind 3, 누적 hit 2, 기력 440, 정상 공 스텝 후 위치 포함.
  청록은 이전 캡슐, 주황은 현재 캡슐, 초록은 앞끝 스윕, 분홍은 공의 입력 이동 경로다.
- [정방향·warning·Vulkan 로그](rs6_validation.txt), [반증 및 기준선 RS-5 미포착](rs6_reverse.txt),
  [함수 본문 불변 증거](rs6_scope.txt), [환경 분류](rs6_environment.txt),
  [로그·PNG·검증 소스 SHA256](rs6_provenance.json).

원본 로그와 증거 패커는 `E:/codex_tmp/rs6_*_20260914.log`, `E:/codex_tmp/rs6_pack_evidence.py`다.
해시가 일치하는 실물화 에셋 9개의 Git HEAD/index/clean-filter OID가 같음을 확인한 뒤
해당 경로의 index 메타데이터만 갱신했다. 에셋 내용 변경이나 캐시는 커밋 대상에 포함하지 않는다.
커밋 대상은 구현·씰·QA 도구 4개와 이 RS-6 증거 경로뿐이다.
