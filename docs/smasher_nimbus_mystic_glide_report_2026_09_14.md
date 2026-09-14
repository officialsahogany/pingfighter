# NR-7 rev1 도술 착지·활공 후보 보고서

상태: `review_pending`. 구현·집중 게이트·의도적 RED 4건·Vulkan 실창 4장 완료.
본 트리 착지와 push는 하지 않았으며 관제탑 소유다.

## 기준과 격리

- 지시문: `smasher_nimbus_ride_nr7_dive_and_glide_dash_codex_directive_2026_09_14.md`의
  `NR-7 rev1`, 커밋 `c5519e11de8e5859b30592790bda0e0aa897b625`.
- 후보 부모도 `c5519e11de8e5859b30592790bda0e0aa897b625`이며 NR-6 착지
  `7cb28fc0e`를 포함한다. rev1 수신 전에 작성한 DIVE 작업은 되돌렸다.
- 기존 게이트 `C:/codex_gate_trees/mi_e_bf763d0_20260910` 재사용.
  브랜치 `codex/smasher-nimbus-dive-glide-20260914`. 새 완전시딩 트리는 만들지 않았다.
- 마감 전 본 트리 HEAD 재스냅샷:
  `3cea36e33c4d0d37e9b7e331b66bfb68af41fce6`.
  후보 기준 이후 추가된 RS-8 지시문, 로딩 도움말, 수련 결과 알림 부호 커밋은
  이번 접촉 코드와 겹치지 않는다. 본 트리 파일·index를 편집하지 않았다.
- 상속된 게이트 raw status 949건(시딩 자산 변경 916 + 미추적 import 33)을 보존했다.
  스냅샷은 `D:/tmp/nr7_20260914/inherited_status.txt`.
  이번 후보는 코드·테스트·도구·소유권 문서 17개, 캡처 4개, 이 보고서 1개만 포함한다.

## 최종 동작과 소유권

FLY 중 S 더블탭은 glide 중에도 같은 컨트롤러 프레임에서 물리 좌표를
`(302.5, 700)`(패들 폭 155 기준)으로 반환하고 IDLE이 된다. 잔상·glide를 지우며,
렌더러는 IDLE에서 도약 FX host를 tear down한다. 도술 착지 추가 비용은 0이다.
보유 기력을 0으로 만드는 기능은 아니다. 일반 기력 소진·스턴 낙하 착지를 포함해
근두운 쿨타임은 30초, 별도 재이륙 제한은 300ms다.

파동 시계·rect·1회 소비는 근두운 상태가 소유한다. IDLE에서도
`BallUpdateController._build_frame_context`가 파동을 기존 환문 잔상 배열에 덧붙인다.
따라서 착지 후 봉인이 풀린 건곤환문과 파동이 서로의 배열을 덮어쓰지 않는다.
파동과 본체가 겹치면 파동이 첫 접촉을 소유한다. 이벤트 프로세서는
`source=nimbus_wave`를 소비하고 일반 잔영 반사를 재사용한다.
`nimbus_wave_hit`으로 기력·골드 획득을 차단한다. 골드 결과는 총 잔액이므로
0으로 덮지 않고 결과 필드를 생략하여 기존 잔액을 보존한다.
첫 반사 뒤 판정만 없어지며 그림은 수명 종료까지 남는다.

파동은 기존에 프리웜된 NR-FX-1 퍼프 텍스처를 즉시 드로우하고
`play_nimbus_launch`를 재사용한다. 별도 아트·리소스·import·프리웜 등록은 없다.
actor 컨텍스트는 기존 7키이며 파동 그림 자료는 `smoke_puffs`의 태그 엔트리다.
스냅샷 3필드와 상태 enum(IDLE/LAUNCH/FLY/LAND)도 유지했다.

FLY A/A 또는 D/D는 실제 활주 토큰 소유자의 full-token 확인과 소비 성공 후
활공한다. `Weather.ICE_DASH_SLIDE_INITIAL_SPEED`/`DECAY`의 25/0.96을 참조한다.
수평 입력은 활공을 바꾸지 않고 W/S와 잔상은 계속된다. 벽 또는 속도 1 미만에서
끝나며 도술 착지가 즉시 끊는다. 다른 방향·S 탭, 착지/유지 락, 좌클릭 소유권은
버퍼를 폐기한다. 지상 A/D 더블탭과 우클릭 동작은 추가하지 않았다.

DIVE, 공 예측 헬퍼, 착지 반격 속도 배수는 후보에 없다. 보스 예측·날씨 동작은
수정하지 않았다. 7개 로케일 설명·비급 detail과 도술 착지/활공 툴팁을 동기화했다.

## 수치 씰

최종 근두운 로그: `D:/tmp/nr7_20260914/smoke_final3.log`.

| 씰 | 관측값 |
| --- | --- |
| NR-23′ | 같은 프레임 phase=0, pos=(302.5,700), speed=0, actor/physics 동일, 바닥 그림자 override 없음, 실제 패들 충돌. 비용 0, trail=0, cooldown=30, actor keys=7 |
| NR-23′ 재이륙/정리 | 쿨을 분리한 재이륙 검증에서 100ms IDLE, 301ms LAUNCH. 라운드 reset 뒤 파동 판정·그림 모두 없음 |
| NR-24′ | 0/7/15/90프레임 폭 155/342.2/555/555px; y=700, 높이=50. 102프레임 alpha=0.5, 114프레임 판정·그림 없음 |
| NR-25′ 실경로 | IDLE의 production frame에서 건곤환문+파동 2엔트리 공존. 겹친 본체 접촉도 source=nimbus_wave. 중심 ±300px 접촉 없음 |
| NR-25′ 반사 | vy=-7.357638, 속도=일반 반사=12.615071, 비율 1.0. 기력 100 유지, 골드 123 유지, 골드 지급 호출 1→1. 두 번째 접촉 없음, 그림 1엔트리 유지 |
| NR-26′ | glide 중 S 더블탭 후 phase=0, pos=(302.5,700), glide=0 |
| NR-27 첫 이동/곡선 | 첫 이동 25px, 토큰 1→0, speed=24. 10프레임 dx=209.479584, 수식 기대 209.479603, speed=16.620816. 반대 A 무시, W offset=211, trail=2 |
| NR-27 경계 | 토큰 0 불발, A→D 불발, 251ms 불발, 250ms 왼쪽 성공. 벽 x=605에서 speed=0. fps_scale=0.5일 때 dx=12.5, speed=24.494897. 자연 감쇠 종료·지상 무동작·락/좌클릭 버퍼 폐기 GREEN |
| NR-28′ | 기력 소진 착지 cooldown=30, phase=0. 7개 로케일 도술 착지/활공 설명·비급 detail·툴팁 30·행 번역 GREEN |
| 기존 NR-18/20/22 | 스턴 다음 프레임 LAND, 24px/frame 단조 낙하, 15프레임 바닥·쿨 30. 투척 유지 12프레임 드레인 6.0. 허공환영 유지 20프레임 드레인 10.0, 해제 후 W 상승 재개 |
| 기존 NR-16/RNG | 7개 로케일 300px 설명 7줄 제한·30/80%·봉인 명칭·기력 획득 불가 문구 GREEN. 게임 RNG 차분 일치 |

**지시 수치 차이:** 사용자 요약의 7프레임 폭 `≈248`은 지시문 원문의
`155 + 2 × (200 × 7/15)` 및 0.25초에 좌우 각 200px 전개와 일치하지 않는다.
질의 후 별도 답변이 없어 지시문 수식의 선형 전개를 적용했다. 정확한 기대값은
341.667px이며 정수 ms 시계의 117ms 관측은 342.2px, 허용 오차 ±2px 안이다.
파동 수명은 지시문의 90/114프레임 씰대로 생성 시각부터 1.5초 유지 + 0.4초 페이드다.

## 의도적 RED 반증 4건

각각 실제 생산 코드만 임시 되돌린 뒤 동일 wrapper를 실행했다.
모두 wrapper exit=1, `Smoke summary: PASS=0 FAIL=1 TOTAL=1`을 확인하고 복원했다.
아래 인용은 `D:/tmp/nr7_20260914/`의 각 로그에서 발췌했다.

1. `red_land_restored.log`: FLY S 더블탭을 `_begin_land()`로 복원.

   ```text
   NR-23 RED mystic same_frame phase=3 pos=(106.5, 364.0) speed=6.5 collision=<null>
   NR-24 RED wave missing after mystic landing
   NR-26 RED glide mystic phase=3 pos=(27.96, 539.0) glide=0.0
   smasher_nimbus_ride_smoke: FAIL failures=6
   ```

2. `red_wave_unlimited.log`: `consume_wave_hit`이 hit_available을 계속 true로 유지.

   ```text
   NR-25 RED wave second_hit={ "event": "player_paddle", "paddle_x": 102.5, "paddle_w": 555.0,
   smasher_nimbus_ride_smoke: FAIL failures=1
   ```

   두 번째 접촉 Dictionary 인용은 해당 줄의 앞부분이다.

3. `red_wave_gauge.log`: 이벤트 라우터의 `nimbus_wave_hit` AND 게이트 제거.

   ```text
   NR-25 RED wave rewards gauge=150.0 gold_calls=1 -> 1 gold_result=123
   smasher_nimbus_ride_smoke: FAIL failures=1
   ```

4. `red_cooldown6_full.log`: 근두운 쿨타임 map과 카드 기본값을 6초로 복원.

   ```text
   NR-28 RED depletion land cooldown=6.0 phase=0
   NR-28 RED locale=en landing/glide copy=true/true tooltip=Cooldown: 6s
   smasher_nimbus_ride_smoke: FAIL failures=11
   ```

   7개 로케일의 NR-28 툴팁이 모두 RED다. 최초 반증 로그 `red_cooldown6.log`는
   기존 테스트 중간 조기 종료 때문에 NR-08까지만 실패를 기록했다. 그 조기 종료를
   제거하여 모든 레그의 실패를 최종 terminal에서 합산하도록 고친 뒤 재실행했다.

## 게이트와 실창

| 구분 | 실제 결과 / 로그 (`D:/tmp/nr7_20260914/`) |
| --- | --- |
| 집중 스모크 | `smoke_final2.log`: wrapper exit=0, PASS=5 FAIL=0 TOTAL=5. nimbus ride, nimbus launch FX, warp gate afterimage, plasma parity, cloud trail render 모두 각 terminal `ok` |
| 최종 테스트 수정 후 재검증 | `smoke_final3.log`: wrapper exit=0, `smasher_nimbus_ride_smoke: ok failures=0`, PASS=1 FAIL=0 TOTAL=1 |
| 접촉 warning scan `-Paths` | `warning_final2.log`: 14개 GD, 14/14, 경고 0, exit=0. 조기 종료 제거 후 `warning_final3.log`: 테스트 1개 추가 재검증, 경고 0, exit=0 |
| Headless load | `headless_final2.log`: wrapper exit=0, `[ApplicationQuitCoordinator] graceful headless shutdown complete` |
| Vulkan 실창 | `windowed_final2.log`: wrapper exit=0, `ok captures=4 mystic_glide root=760x750 content_scale=DISABLED` |
| CI/pre-push 목록 | 기존 smoke 확장으로 목록 변경 없음. `inventory.log` 및 후보 staged tree 대상 `inventory_staged.log`: exit=0, tests=535, missing=5, allowed=5, new=0, stale=0, errors=0 |
| Diff | 접촉 파일 `git diff --check` 통과. 정확한 22경로 staging 후 `git diff --cached --check` exit=0 |

검증 wrapper는 `-AllowDuringPlay`, BelowNormal, PID/시각별 고유 엔진 로그 및
finally 우선순위 복원을 사용했다. 에디터·사용자 게임 종료나 headless import는 없다.
Vulkan 로그 전체의 경고 0을 주장하는 것은 아니며 접촉 GD warning scan 결과가 0이다.
초기 실창 fixture는 실제 토큰 최대 2를 1로 가정하여 실패했고, 토큰 감소량 1을
검증하도록 수정했다. 최종 실창은 production controller와 ball frame builder를 사용한다.

캡처 4개는 모두 실제 760×750 Vulkan 렌더이며 직접 열어 검사했다.

- [파동 전개](qa/smasher_nimbus_ride_20260914/19_mystic_wave_expand.png)
- [파동 반사](qa/smasher_nimbus_ride_20260914/20_mystic_wave_reflect.png)
- [파동 페이드·쿨타임 툴팁](qa/smasher_nimbus_ride_20260914/21_mystic_wave_fade_cooldown30.png)
- [활공 미끄러짐·잔상](qa/smasher_nimbus_ride_20260914/22_glide_slide.png)

페이드 캡처의 약 29.8초는 진행 중인 남은 쿨타임이다. 총 쿨타임 30초는
NR-23/28 및 카드 기본값으로 단언했다. 파동은 바닥에 붙고 반사 뒤에도 페이드가 남으며,
활공 시 캐릭터와 잔상이 공중에 함께 렌더되는 것을 확인했다.

전체 CI/pre-push 실행·nightly 전수·성능 인과 실험은 이번 집중 게이트 결과로
대체하거나 완료했다고 주장하지 않는다. 기존 온라인 스냅샷 실행 경로의 미해결 제한은
별도 기준선이며 이번 후보에서 해결하지 않았다. 파동 연출 다듬기는 지시대로 Claude 후속이다.
