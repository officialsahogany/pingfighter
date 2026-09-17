# 산적 전용 스킬: 방망이강타

산적 조우는 기존 저장 식별자 `stage=1, variant=podo`를 유지하지만 포도대장의
포졸소환·포승줄·공유 쿨타임 상태를 사용하지 않는다. 일반 포도대장 전투는 기존
경로를 유지한다. 이번 변경은 로컬 작업이며 커밋·스테이징·푸시하지 않았다.

## 동작

- 이름: **방망이강타**, 타격 발동, 쿨타임 **30초**. 첫 발동도 30초 충전 후다.
- 공이 활성화된 전투 시간에 충전한다. 서브 대기/점수판/일시 정지·기존 쿨타임
  정지 효과에서는 충전하지 않는다. 쿨타임은 실제 타격에서 소비한다.
- 충전이 끝나면 위로 오는 공의 도착 예상 시간이 0.5초 이내일 때 방망이를
  들어 준비한다. 접촉 시 공과 산적을 고정하고 **1초 동안 에너지를 응축**한다.
  1초가 끝나면 내려치는 공격 프레임과 같은 물리 틱에 공을 발사한다.
- 타격 공은 **x속도=0, y속도>0**, **일반 타격 직후 실효 공속의 1.5배**로 내려간다.
  같은 타격의 순간 가속과 랠리 속도 상한까지 반영한 평타 결과를 기준으로 삼는다.
  예를 들어 들어오던 공속이 12이고 평타 공속이 26.5라면 강타 공속은 39.75다.
  일반 타격 impulse를 중복 적용하지 않으며 비행 도중 기존 상한에 바로 잘리지 않는다.
- 플레이어가 받아치면 강타 직전 실효 공속으로 정확히 복원하고 복원 권한을
  소비한다. 위 예에서는 12로 돌아온다. 발사 기준과 복원 속도는 독립적으로
  저장한다. 일반 벽 반사로는 소비하지 않는다. 기존 플레이어 방어 반사 이벤트도
  위쪽으로 공을 돌려보냈을 때 이를 소비한다.
- 점수/라운드 경계에서 준비 자세·공 가속·복원 기록을 지운다. 쿨타임은 다음
  라운드에 이어지며 새 전투에서는 초기화한다. 기존 스킬 패링 계약도 따른다.
- 응축 시간은 실제 공 업데이트에서만 진행한다. 전역 공 정지 중에는 시간이
  멈추며, 산적 이동·대시·바람 후처리는 고정 위치를 바꾸지 않는다. 응축 중
  스턴 등으로 취소되면 원래 속도의 일반 공을 돌려보내 정지 공이 남지 않게 한다.
- 산적 이벤트 조우는 기존에 일반 보스 체크포인트 대상에서 제외되어 있으며,
  저장 후 재진입하면 전투를 다시 시작한다. 이 계약을 유지하므로 스킬도 초기
  쿨타임 30초로 재시작한다. 공용 체크포인트에 산적 상태를 새로 기록하지 않는다.
  작업 중 열린 세션이 기록한 임시 산적 쿨타임 필드는 읽기 호환 후 무시한다.

## 표시와 소유권

기존 산적 AutoSprite 공격 시트를 재사용한다. 준비 frame 0, 응축 frame 1,
발사 frame 3, 후속 frame 3~7을 사용한다. 추가 생성 크레딧은 쓰지 않았다.
`tower_sanjeok_charge_renderer.gd`는 기존 금빛 backplate와 mote 비트맵을
공 주위로 축소·이동해 응축을 표시한다. 새 셰이더나 절차적 픽셀 소스는 없다.
`tower_sanjeok_combat_art.gd`가 진입 시 두 텍스처를 미리 로드하고 actor context로
전달한다. 1024² RGBA backplate와 192² mote의 원본 상한은 합계 약 4.14 MiB이며,
추가 이미지/캐시 생성이나 첫 발동 시 로드가 없다. stage exit에서 별칭을 지우고,
응축 플래그가 꺼지면 그리기도 즉시 끝난다. 별도 FX 노드는 생성하지 않는다.
HUD는 산적 전용 상태에서 방망이강타와 [화약탄 투척](sanjeok_powder_bomb.md)을 받아 이름·발동 표식·쿨타임·툴팁을 표시한다.
카드 배치/테두리 코드 재사용은 포도대장 스킬 상태 연결과 별개다.

일반 포도대장과 산적은 같은 stage/variant를 쓰므로 dependency cache의 키도
전용 스킬 소유자로 구분한다. 실제 전투와 legacy builder, effects, actor, AI, HUD를
함께 분리해 외형만 바뀌거나 이전 포도대장 캐시가 남는 경로를 차단한다.

## 검증 기록

현재 **평타 직후 실효 공속 기준** 변경 검증은
[`qa/sanjeok_normal_speed_20260913/README.md`](qa/sanjeok_normal_speed_20260913/README.md)에
기록했다. 산적 235 assertions, 공유 원숭이 경로, 이전 계산식 역검사,
변경 GDScript 5개, headless load와 실제 Vulkan 전투를 확인했다.
실제 전투에서 들어오는 공속 20 → 평타 기준 26.5 → 강타 39.75 → 방어 후 20이다.

아래 1초 응축 기록의 공속 수치는 이전 기준의 이력이다.

2026-09-13의 **1초 응축 변경**은
[`qa/sanjeok_charge_20260913/README.md`](qa/sanjeok_charge_20260913/README.md)에
기록했다. 최종 집중 6개 PASS, 산적 145 assertions, 변경 GDScript 15개 경고
없음, headless load와 실제 Vulkan 전투 통과. 실제 전투의 tick 18에서 포획,
tick 78에서 공격 frame 3과 1.5배 수직 발사가 함께 시작하고 방어 시 복원된다.

아래는 기존 즉시 발사 버전의 검증 이력이다.

로그 경로: `docs/qa/sanjeok_club_strike/`.

- `smokes.log`: wrapper exit 0, 집중 6개 PASS. 전용 상태/타격/공속/준비 자세,
  일반 포도대장 역방향, dependency cache, 기존 시트와 랠리 속도 상한 검사.
- `reverse.log`: wrapper exit 1, 의도적으로 전용 타격 소유자를 제거하자
  수직/1.5배/상한 유지/방어 복원 검사가 실패했다. 프로덕션 파일 토글 없음.
- `warnings_complete.log`: 변경 GDScript 20개, wrapper exit 0, 경고 없음.
- `smokes_defense.log`: wrapper exit 0, 전용 스킬 67개 assertion 및 dependency/
  effects/랠리 상한 스모크 4개 PASS.
- `smoke_barrier_dispatch.log`: wrapper exit 0, 69개 assertion. 실제 공 이벤트
  처리기에서 무충돌 비행은 가속을 유지하고 성스러운 방어막 반사는 원속도로 복원한다.
- `vulkan.log`: 초기 검증 도구의 콜백 조회 위치 오류로 exit 1. 실제 소유자인
  `battle_scene_update_driver._callbacks`를 사용하도록 고쳤다. 첫 실패 로그도 보존한다.

- `smokes_final.log`: wrapper exit 0, legacy 경로 포함 전용 스킬과 기존 S5
  저장 supervisor 2개 PASS. 저장 테스트의 `event_combat_checkpoint_out_of_scope`
  표식으로 산적 조우의 재진입 계약을 재확인했다. 공용 체크포인트 변경은 제외했다.
- `vulkan_final.log`: wrapper exit 0. 실제 부트/조우/공 물리 업데이트에서
  공속 **20 → 30 → 방어 후 20**, 39개 물리 프레임, 1440×900 화면을 확인했다.
  실제 이벤트 snapshot export/restore와 전투 재진입 후 초기 쿨타임 30초도 통과했다.
  `production_ball=1`, `vertical=1`, `hud_only_sanjeok=1`, `reentry_cooldown=1`.
  BelowNormal 우선순위를 294회 확인했다.
  [준비 화면](qa/sanjeok_club_strike/windup.png),
  [타격 화면](qa/sanjeok_club_strike/impact.png),
  [방어 화면](qa/sanjeok_club_strike/guard.png),
  [프레임별 속도 기록](qa/sanjeok_club_strike/trace.json).

`headless_final.log`의 wrapper는 exit 0이지만, 작업 중 임시 필드를 기록한 실제
세션 저장을 `combat_owners` 사유로 격리했다. 원인은 신규 캡처 스키마를 되돌린 뒤
그 필드가 남은 저장의 읽기 호환까지 제거한 것이었다. 정확히 이 선택적 필드만
검증 후 무시하는 호환 처리를 추가했다. 최신 저장과 격리 원본은 덮어쓰지 않았다.
호환 검사는 격리 원본을 읽기 전용으로 codec에 통과시키며, 기존 전체 owner
복원 검사와 잘못된 필드/알 수 없는 owner 거부 검사도 함께 실행한다.

최종 저장 호환 재검증 결과:

- `smokes_save_compat.log`: wrapper exit 0, PASS=2. 실제 격리 저장의 읽기 전용
  decode 성공. S5 write/read/wait 자식 exit 0, 각 175/170/181개 assertion 통과.
- `smoke_save_compat_final.log`: wrapper exit 0, 최종 전용 스킬 71개 assertion.
  임시 필드를 이용해 미지원 캐릭터를 통과시키는 역방향도 거부한다.
- `warnings_save_compat.log`, `warnings_save_compat_final.log`: wrapper exit 0,
  추가 변경한 owner/fixture/스모크 경고 없음.
- `headless_save_compat.log`: wrapper exit 0, 저장 거부/격리 메시지 없음,
  graceful shutdown 및 load passed 확인.
- 최종 작업 범위 `git diff --check`: exit 0. 커밋/스테이징/푸시 없음.

이는 기능/픽셀 증거이며 독점 성능 측정 결과가 아니다. 사용자 게임은 종료하지 않는다.
