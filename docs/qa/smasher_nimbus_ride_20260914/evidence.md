# NR-1 실행 증거

원본은 `D:/tmp/nr1_20260914/`에 보존했습니다. 아래는 원본 SHA-256과 값/terminal의 발췌입니다.

## RED window

`red_window.log`, wrapper exit 1, SHA-256 `38aa67761323981b071262915dc6c870a474947201b87e3ea11c15ad5c5afbc4`.

```text
NR-01 RED phase=0 gauge=500.000000
NR-01 RED launch_48_frames gauge=500.000000 y=700.000000
smasher_nimbus_ride_smoke: FAIL failures=60
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED claim

`red_claim.log`, wrapper exit 1, SHA-256 `b95b7f4cff3e72a50fb3a027f23e5dd77554391cc937e8a72c7583062a55ba59`.

```text
NR-02 RED claimed phase=1 gauge=499.333333333333
smasher_nimbus_ride_smoke: FAIL failures=1
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED physical_y

`red_physical_y.log`, wrapper exit 1, SHA-256 `e367a13a19b456bbccfa97b9f9b94025f9befe15385bb34c0304a3b331f2912a`.

```text
NR-04 RED final_y=700.0 phase=2
NR-04 RED collision_y=700.0 contact=none
smasher_nimbus_ride_smoke: FAIL failures=2
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED clamp

`red_clamp.log`, wrapper exit 1, SHA-256 `a3e413b186bd7d4839c10ba12a513bd1729aa4a73d4e042565fb54e73d2ab510`.

```text
NR-05 RED offset=1360.0 y=-660.0
NR-05 RED hold_down offset=960.0 phase=2
smasher_nimbus_ride_smoke: FAIL failures=2
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED drain

`red_drain.log`, wrapper exit 1, SHA-256 `d730432fb2f4b0e3389ad3ae91365f501f6a014636271d20334630517d253263`.

```text
NR-07 RED 120_frames drain=0.00000000
NR-07 RED depletion gauge=3.00000000 phase=2
smasher_nimbus_ride_smoke: FAIL failures=3
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED seal

`red_seal.log`, wrapper exit 1, SHA-256 `0ac22e66697b6f7c26ba8bd1a2649688147d6f317e05d17901b22689301315d6`.

```text
NR-09 RED held1s plasma_frames=60.0 warp=true gauge=340.0
NR-09 RED sealed plasma=true warp=false slots=5
smasher_nimbus_ride_smoke: FAIL failures=6
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED trail

`red_trail.log`, wrapper exit 1, SHA-256 `80a529b2d7a95537ec39abd30ec59f5e66165e175e5ec077a61ae62ca14d0202`.

```text
NR-10 RED samples=5 width=142.600006103516
NR-10 RED 700ms samples=5
smasher_nimbus_ride_smoke: FAIL failures=5
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## nimbus_final.log

SHA-256 `e22f305673375a86ffb66c93bf4c85dfbb62acc5a3c8b752816a3a1adf723cb7`.

```text
smasher_nimbus_ride_smoke: ok failures=0
Smoke summary: PASS=1 FAIL=0 TOTAL=1
All Godot smoke tests passed.
```

## focused_v2.log

SHA-256 `2ddbad9e0a3642e904a38dbfb358f3d5df6c61c6ae30076f6baf65a49e910cea`.

```text
smasher_nimbus_ride_smoke: ok failures=0
Smoke summary: PASS=5 FAIL=2 TOTAL=7
```

## prewarm_all_v2.log

SHA-256 `f209683eb8ca019d9356c64e623984b9a0e8accade457f8c8e04e13f8c8034cc`.

```text
Smoke summary: PASS=23 FAIL=12 TOTAL=35
```

## prewarm_retry_final.log

SHA-256 `f62a9e1645abd4416ac6f78bd7cbc36e5e139593f81b31093df9499a64a9013f`.

```text
smasher_nimbus_ride_smoke: ok failures=0
Smoke summary: PASS=8 FAIL=6 TOTAL=14
```

## baseline_failures.log

SHA-256 `74045877ee64e02775aa89adac6f3729d0d6b3f4355fc8a2669b3d48a53f0d71`.

```text
Smoke summary: PASS=4 FAIL=9 TOTAL=13
```

## baseline_pillar_loop.log

SHA-256 `e812a924acdf7b87097fc7a0a669d08b02ac251dadc856381baeaca8758d4b22`.

```text
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## load_final.log

SHA-256 `46305702207a9d395117ef0b42235023ec6cfeffe3764c881777f88848109491`.

```text
Godot headless load check passed.
```

## warnings_final.log

SHA-256 `1ee0d3096edb683a51234af94cfa789403b98df3d9e15bb93c48c6c52df524c1`.

```text
gd_warning_scan: scanning 40 scripts
Godot warning scan passed with no GDScript warnings.
```

## harness_final.log

SHA-256 `446cdeac03a7bd4e0df43353e599bda6aa11e858236f27b9bc392140ce84cd70`.

```text
agent harness verification: ok
```

## budget.log

SHA-256 `188b337e65fe4f1c432d069787872f5ae485537c7bfffbbe9970ebb2f023bc4d`.

```text
LOADING_I_BUDGET scripts=357 audio=225 textures=61 synthetic_frames=4
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## budget_baseline.log

SHA-256 `7f02480855705349c5c4e16695377b346f4129e4b5b056b20562892b34ea6bc7`.

```text
LOADING_I_BUDGET scripts=356 audio=225 textures=60 synthetic_frames=4
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## 그대로 복사한 지정 테스트

| 파일 | 후보 SHA-256 | 현재 본 트리와 bytes 일치 |
|---|---|---|
| warp_gate_afterimage_smoke.gd | `6a4c9206f5b2870eaf7367b4997303bacdcc3146170392ac9d5eacb9cdd05f41` | True |
| smasher_warp_gate_presentation_smoke.gd | `8227822b0587a308d3dd0f01653f2550443c8d2271783aa011b6df39620502f1` | True |
| smasher_wheel_direction_lock_smoke.gd | `e43e0022dcc1d4bc151c6024581f42837d745be1699e734080103586b47fe0ad` | True |
