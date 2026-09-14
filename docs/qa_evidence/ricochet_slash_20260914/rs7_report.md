# RS-7 검기파 — 관제탑 검토 후보

기준선은 작업 시작 시 본 트리 최신 HEAD `a015aef66ee0daf7bf19b882dea9fdceee3b7779`이며,
`6e0e9be34`의 후손임을 확인했다. 브랜치는 `codex/viper-ricochet-slash-rs7-20260914`다.
지시문에 따라 `E:/codex_tmp/bosspong_ricochet_rs6_20260914`를 재사용했다.
재사용 직전 상태는 detached `42897f441f6ffa0c5c9eac73e9477ea7aeb40933`, porcelain 0이었다.
RS-6 후보 브랜치는 보존했고 본 트리 편집·통합·푸시는 하지 않았다. 착지는 관제탑 소관이다.

## 구현

- 활주 후딜만 남은 상태에서 발동한다. 첫 탭에는 후딜을 유지하고, 유효한 두 번째 탭에서
  액션 라우터의 `release_dash_recovery(deps)`가 실제 `clear_recovery()`와
  `stop_dash_delay()`를 각각 1회 호출한다. 비행 중·자원 부족·쿨타임·공통 잠금은 계속 차단한다.
- 혼천흑창 `blackhole` 중에도 발동한다. `startup`·`flying`·`impact`에서는 발동하지 않는다.
  흑점 상태·공 소유·해제 대기 중에는 공 capture만 막고 검기의 이동·벽 반사·수명·보스 적중을 유지한다.
  진행 중인 밀기는 `_end_push_contact`로 끝내고 공의 위치·속도를 덮어쓰거나 지연 발사하지 않는다.
- 월영참·혈영참 phase 2 하강과 검기 비행 중에 발동한다. phase 0/1, 선풍각 윈드업·핵플립·무영발은 차단한다.
  `_reset_blade_motion_only(deps)`로 몸 동작을 종료하고 이미 발사된 검기는 보존한다.
  이 공용 함수는 후속 연계 창도 초기화하므로 호출 전후 `blade_air/dark_combo_window`와
  `blade_air/dark_fire_frames`를 보존한다. 0.4초 창의 고도 고정과 이후 제트팩 낙하를 검사했다.
- 새 접촉의 법선이 앞면 70도 이내면 기존 밀기를 시작한다. 옆면·꼬리는
  `normalize(0.65*d + 0.35*normal) * max(1.05*|v|, 7.65*1.10)`으로 즉시 flick한다.
  캡슐 축 최근접점에서 반경 `22+r`만큼 밖으로 보정하고 정상 공 스텝을 이어간다.
  타격 등록, 충돌 쿨 최소 6, 검기당 기력 +30 1회, 접촉 쿨 12, 기존 속도 상한 30을 공유한다.
  `carrying`은 세우지 않으며 기존 표시 필드 `released_frame`·`release_serial`을 1회 갱신한다.

### 실제 공 경로에서 확인한 공유 skip 플래그

처음에는 지시문대로 혼천흑창 조건만 제거했으나, 실제 Player→BallUpdate 캡처에서 두 번째 탭이 사라졌다.
`wall_leap_state.is_ball_unavailable`가 흑점의 `skip_ball_motion_step`을 정지 상태로 판단하고,
공 패스 및 관측 패스에서 검기파를 reset하는 것이 원인이었다.

`is_ball_unavailable`는 흑점 소유가 확인된 경우에만 가용성 검사 사본에서 그 skip 플래그를 제외한다.
나머지 공통 가용성 검사는 그대로 호출한다. 씰은 실제 Player/BallUpdate 패스를 반복하여 입력·발사·검기 존속을
확인하고, 서브 대기·stopwatch 프리즈·resume 프리즈·비활성 공·흑점 외 skip의 차단도 확인한다.
공유 skip 원본은 수정하지 않으며 흑점은 계속 공 이동을 소유한다.

## 수치와 범위

- 정면 8a: 유지 18프레임, 정상 공 스텝, 앞끝 거리 36.3, 속도 27.885, 상한 30의 기존 값이 모두 통과했다.
- 옆면: 속도 0이면 8.415, 16이면 16.8. 직접 공 접촉 훅의 입력 40은 42다.
  전체 BallUpdate는 접촉 훅 전에도 속도 상한을 적용하므로 상한 30이 활성인 입력 40은
  `40 → 사전 상한 30 → flick 31.5 → 최종 상한 30`으로 검사했다.
- 좌우·양쪽 옆면, 이탈 표시 초기화, 12프레임 재접촉, 반복 기력 미지급을 검사했다.
  스윕 (c)만 성립하는 꼬리 접촉도 8프레임 delta의 마주 오는 공으로 추가 검사했다.
- 프로덕션 변경은 검기파의 `try_update_or_activate`, `_can_enter`, `apply_ball_motion`,
  `is_ball_unavailable`과 액션 라우터의 새 헬퍼뿐이다.
  `draw_effects`, `sync_fx_host`, `get_actor_draw_context`, 스냅샷·캡슐 기하·이탈·해제·reset 본문은 기준선과 같다.
  FX 호스트·셰이더·텍스처·툴팁·컨텍스트 키를 변경하지 않았다. [함수 해시와 diff 통계](rs7_scope.txt).

## 검증 결과

| 분류 | 결과 |
| --- | --- |
| Focused GREEN | 검기파 **1,760 checks / 0 failures**, FX **83 checks / 0 failures**, `chaos_spear_hit_release`, `chaos_spear_port`, `chaos_spear_hover_combo`, `perk_fusion_character_skill_edge`의 6개 씰 통과 |
| 기준선 RED | `viper_air_blade_*` 검색 결과인 `viper_air_blade_venom_edge_fallback_smoke`는 기준선과 최종 실행에서 같은 오류 3개. Venom Edge 대신 `blade_rush`가 선택되는 기존 실패이며 수정 범위 밖이다. 합산 wrapper exit **1**, `PASS=6 FAIL=1 TOTAL=7` |
| Warning GREEN | 접촉 GDScript 4개, wrapper exit 0, 경고 0 |
| Vulkan GREEN | `run_ricochet_slash_windowed_qa.ps1 -Rs7`, wrapper exit 0, `RS1_WINDOWED_QA_PASS exit=0 Vulkan 760x750`; 아래 2장 육안 확인 |
| 의도된 RED | 후딜 허용 제거 5 failures, 흑점 허용 제거 28, phase 2 허용 제거 56, flick 제거 193. 모두 wrapper exit 1 / SCRIPT ERROR 0. 각 원복 후 런타임 SHA256 일치; 최종 정방향 재검증 완료 |
| Headless 환경 RED | wrapper exit 1 / engine exit 0. 정상 종료 마커 확인. ERROR 22,816 / SCRIPT ERROR 22. 전체 SCRIPT ERROR 메시지·횟수는 기존 RS-6 실행과 동일 |

전체 프로젝트 및 nightly GREEN이나 RS-FX-2 합본의 시각 승인을 뜻하지 않는다.
headless 실패는 기존 Tower·메뉴 리소스와 종속 컴파일 오류로 분리했다.

## 캡처와 증거

- [옆면 flick 직후](rs7_side_flick.png): 속도 16.8, `carrying=false`, `released_frame=true`, serial 1,
  기력 440. 노란 선은 QA 진행 방향 표시이며 흰 공은 정상 공 스텝 이후 위치다.
- [흑점 활성 중 발사](rs7_blackhole_launch.png): 실제 Player 발동, 공은 흑점 소유·skip 유지,
  검기파 1개 발사, 기력 410. 기존 프로덕션 흑점·검기파 호스트를 사전 준비하여 표시했다.
- [정방향·기준선·경고·Vulkan 로그](rs7_validation.txt), [반증 로그](rs7_reverse.txt),
  [환경 분류](rs7_environment.txt), [소스·로그·PNG 해시](rs7_provenance.json).

기존 경량 캐시는 유지했다. 흑점 캡처에 필요한 에셋 5개·파일 10개(추가 11,039,801 bytes)만
등록된 다른 트리에서 source/.import 해시 일치를 확인하여 준비했다. 본 트리와 donor는 읽기만 했다.
실물화 에셋은 HEAD/index/clean-filter OID 일치를 확인한 뒤 해당 5개 경로의 index stat만 갱신했다.
에셋 변경·캐시는 커밋 대상에 포함하지 않는다. 원본 실행 로그는 `E:/codex_tmp/rs7_*_20260914.log`,
증거 패커는 `E:/codex_tmp/rs7_pack_evidence.py`에 있다.
