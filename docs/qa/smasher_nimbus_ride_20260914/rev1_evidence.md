# NR-1 rev1 검증 기록

대상: 후보 `2d6c429f726040c82229e3a2235bec4031926c95` 위의 rev1 변경.
실행 트리: `C:/codex_gate_trees/mi_e_bf763d0_20260910/godot`.
로그 원본: `D:/tmp/nr1_rev1_20260914/`.
모든 검증은 저장소 래퍼의 `-AllowDuringPlay`, BelowNormal, 프로세스별 고유 Godot 로그 경로를 사용했다. 래퍼의 실제 종료와 terminal을 함께 확인했다.

## GREEN

`final_green.log`, 래퍼 exit 0:

```text
NR-10 GREEN regen_wait elapsed=600 moved=60 samples=0
NR-10 GREEN regen_ready elapsed=1528 moved=60 phase=2 samples=3
NR-17 GREEN real wheel cutin freeze=true parabola=false
NR-17 GREEN A-W-D wheel_active=true phase=2 offset=204.0 paddle_y=496.0
NR-17 GREEN cinematic expiry launch=false freeze=false parabola=false
NR-17 GREEN normal power smash expiry launch=true parabola=true
NR-18 GREEN stun next_frame phase=3 y=374.0 speed=24
NR-18 GREEN landed frames=15 y=700.0 phase=0 cooldown=6.0
NR-19 GREEN approved orb size=(512.0, 512.0) imported=true battle/mini/unlock_same=true/true/true
NR-19 GREEN orb alpha corners=0.0/0.0
smasher_nimbus_ride_smoke: ok failures=0
smasher_wheel_port_smoke: ok
smasher_wheel_rebound_smoke: ok
warp_gate_afterimage_smoke: ok
smasher_power_smash_cutin_smoke: ok
Smoke summary: PASS=5 FAIL=0 TOTAL=5
All Godot smoke tests passed.
```

NR-16은 `ko/en/zh/ja/es/pt-BR/ru` 각각 두 이름에 대해 `description_contains=true detail_contains=true`를 단언했다. NR-17의 실제 Detector → EventProcessor → PaddleBounce 결과는 `smasher_wheel_hit=true`, 패들 y 496, 반격 공 y 466(패들 윗면에서 ball_size 28 + 여유 2), 상향 속도였다. NR-18 y 열은 374, 398, 422, 446, 470, 494, 518, 542, 566, 590, 614, 638, 662, 686, 700으로 단조 증가했다. 별도 쿨을 제거해 독립 검사한 재이륙 100ms 차단 / 301ms 이후 허용도 GREEN이다.

`warning_final.log`, 래퍼 exit 0:

```text
gd_warning_scan: scanning 11 scripts
gd_warning_scan: checked 11/11
gd_warning_scan: done
Godot warning scan passed with no GDScript warnings.
```

`load_final.log`, 래퍼 exit 0:

```text
[ApplicationQuitCoordinator] graceful headless shutdown complete
Godot headless load check passed.
```

`qa_final.log` / `qa_final_engine.log`, 래퍼 exit 0:

```text
NR-QA rev1 wheel_active=true offset=204.0 physical_y=496.0
NR-QA 07_airborne_wheel physical_pos=(274.9, 496.0) offset=204.0 state=2 gauge=219.333333333332 samples=1
NR-QA rev1 shared_stun=true land_frame=3 physical_y=422.0
NR-QA 08_airborne_stun_fall physical_pos=(324.4, 422.0) offset=278.0 state=3 gauge=475.333333333333 samples=0
smasher_nimbus_ride_windowed_qa: ok captures=2 rev1 root=760x750 content_scale=DISABLED
NR-QA wrapper passed: exit=0 captures=2 Vulkan 760x750
```

전체 main.tscn, 실제 컨트롤러/결과 적용자/상태/렌더 경로의 760×750 Vulkan 캡처를 직접 검토했다. QA 소유 장면의 자율 진행만 멈추고 입력을 공급했다. 공중 천선무는 실제 컷인 freeze와 효과 owner를 종료까지 진행한 직후, 스턴은 공유 상태 적용 후 세 번째 낙하 프레임이다. 07의 작은 검증 패널도 실제 orb slot / runtime mini / unlock renderer를 사용하며 준비는 draw 밖에서 끝낸다.

- [07 공중 천선무](07_airborne_wheel.png): SHA-256 `7091c96c4329763acf828bdd2a9e11a2b87776cd852019532e5d8152a7ac35e7`.
- [08 공중 스턴 낙하](08_airborne_stun_fall.png): SHA-256 `f3b1e04bc512e22836fa9984b13f8f271f5635273062653b0909d3eb46c03d21`.
- 기존 01–06 PNG와 [원래 증거](evidence.md)는 변경하지 않았다.

## 의도적 RED 4건

아래는 각각 한 변경만 임시 적용해 실행한 실제 로그다. 각 래퍼 프로세스 종료를 기다린 후 임시 패치를 되돌렸다. 공통으로 wrapper exit 1 및 `Smoke summary: PASS=0 FAIL=1 TOTAL=1`을 확인했다. 초기 비동기 프로세스가 겹친 시행 로그는 인용에서 제외하고 `_verified.log`만 채택했다.

### R1 EN 이름 되돌림

`red_r1_en_verified.log`: EN 근두운 설명의 `Heaven-Earth Exchange Gate`를 `Dimension Gate`로 되돌림.

```text
NR-16 RED locale=en name=Heaven-Earth Exchange Gate description_contains=false detail_contains=true
smasher_nimbus_ride_smoke: FAIL failures=1
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

### R2 잔상 재생성 무한 대기

`red_r2_regen_verified.log`: 소비 시 재생성 시각을 int64 최대값 `9223372036854775807`로 변경.

```text
NR-10 RED regen_ready elapsed=1528 moved=60 phase=2 samples=0
smasher_nimbus_ride_smoke: FAIL failures=1
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

### R2 공중 천선무 게이트 복원

`red_r2_wheel_verified.log`: wheel update_input 앞에 `not nimbus_airborne` 복원.

```text
NR-17 RED A-W-D wheel_active=false phase=2 offset=204.0 paddle_y=496.0
NR-17 RED contact=player_paddle smasher_wheel_hit=false paddle_y=496.0 counter_y=468.0 vy=-13.2969045639038
NR-17 RED active wheel blocks takeoff phase=1
smasher_nimbus_ride_smoke: FAIL failures=3
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

### R2 외부 락 즉시 착지 복원

`red_r2_stun_verified.log`: 외부 락의 `_begin_land(true)`를 `force_land()`로 변경.

```text
NR-18 RED stun next_frame phase=0 y=700.0 speed=24
NR-18 RED landed frames=1 y=700.0 phase=0 cooldown=0.0
NR-18 RED fast land rearm100 phase=1
smasher_nimbus_ride_smoke: FAIL failures=3
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## 기준선 / 환경 분류

- 최초 windowed run `qa_engine_20260914.log`는 천선무가 기존 facade를 호출할 때 `Nonexistent function 'begin_cinematic_freeze' in base 'RefCounted (smasher_power_smash_runtime_state.gd)'`로 래퍼 RED였다. runtime/lifecycle 연결 2파일을 보완했고, 최종 QA는 같은 경로에서 오류 없이 exit 0이다. 실제 freeze 시작과 cinematic 만료 후 parabola 미발동 / 일반 power smash 발동을 NR-17에서 검사한다.
- 추가 컷인 스모크의 최초 환경 RED는 `viper_phantom_kick_cutin_sheet.png` LFS 소스/압축 캐시 누락이었다. source SHA `5d02ba5a2e0f59cf5354e2616d213488a094c9d1fe6a3d5670e84ddd16299f18` 및 import 메타데이터가 같은 기존 donor의 산출물을 복사한 뒤 재실행해 GREEN. 이 캐시와 기존 소스는 커밋 대상이 아니다.
- 격리 에디터 PID 40376, 창 ID 3937324의 포커스 재임포트로 Nimbus `.import`/ctex 생성. 헤드리스 `--import` 미사용. 미시딩 LFS 파일의 에디터 스캔 오류가 만든 부수 `.import` 1138개와 무관한 UID 253개는 정확한 경로/패치로 원상 정리했다. 본 트리 에디터 PID 49404는 종료하지 않았다.
- 최종 windowed 종료에는 이전 후보에서도 관측된 RefCounted/ObjectDB 경고가 남는다. 심각한 엔진 오류는 없고 실창 래퍼 exit 0이며, headless load의 엄격한 graceful shutdown/leak 게이트는 GREEN이다. 이 기록을 프로젝트 전체 무경고 판정으로 확장하지 않는다.
- loading budget, 원래 지시문의 기준선 RED, 전체 nightly는 이번 rev1에서 실행·수정하지 않았다.
