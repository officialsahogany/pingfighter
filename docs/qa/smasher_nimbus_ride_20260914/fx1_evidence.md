# NR-FX-1 실행 증거 (구름 궤적, 2026-09-14)

원본은 `D:/tmp/nimbus_fx1_20260914/`(1차, 기준 `eb8def137`)와 `D:/tmp/nimbus_fx1_20260914/merged/`
(2차, 본 트리 HEAD `249122f56` 병합 뒤 `16807b27c`)에 보존했다. 게이트 트리
`C:/codex_gate_trees/frame_cost_p1_20260911`(브랜치 `claude/smasher-nimbus-cloud-trail-20260914`), 표준 래퍼,
`-AllowDuringPlay`, BelowNormal, 고유 로그. 아래는 원본 SHA-256 과 값/terminal 발췌.

## 증거 보존 고지

1차 실행의 GREEN 로그 4개(`green_seals.log`·`warning_scan.log`·`headless_load.log`·`windowed_fx1.log`)는 2차
재실행 스크립트를 잘못 생성(heredoc 백슬래시 접힘)한 내 실수로 09:00 에 THROW 3줄짜리 파일로 덮였다. Godot 은
기동되지 않았고, 1차 RED 반증 로그 3개·`restore_hash.txt`·`windowed_fx1_engine.log`(1차 엔진 로그)는 아래 해시 그대로
남아 있다. 1차 GREEN 발췌는 첫 후보 커밋 `d58254230` 의 이 문서 판본에 있으나 원본 파일로는 더 이상 검증할 수 없다.
따라서 착지 판정용 GREEN 증거는 **2차(병합 트리) 로그**로 본다.

## 2차(병합 트리 16807b27c, status 0) GREEN

`merged/tree_state.txt`: `HEAD=16807b27c026267bb3c9c8985ed0b171749da0f0 status_lines=0`.

### 씰 3종

`merged/green_seals.log`, wrapper exit 0, SHA-256 `d40bd0874d6d87669e96564afd67831597a5283ab7a6a245c5554e39854e8780`.

```text
smasher_nimbus_cloud_trail_render_smoke: ok
smasher_nimbus_ride_smoke: ok failures=0
warp_gate_afterimage_smoke: ok
Smoke summary: PASS=3 FAIL=0 TOTAL=3
All Godot smoke tests passed.
```

### 접촉 파일 warning scan

`merged/warning_scan.log`, exit 0, SHA-256 `78a70597e62a39b93cf6f23b331b8d1d5474741b6eddb7daa1595d9f3fddb8e0`.
`-Paths`: 렌더러 · `smasher_wheel_cloud_fx_host.gd` · 신규 씰 · `smasher_nimbus_ride_windowed_qa.gd`.

```text
Godot warning scan passed with no GDScript warnings.
```

### headless load

`merged/headless_load.log`, exit 0, SHA-256 `f04d4f1f5e4162057cdb1fb7911857bcfee565b5f7cef6baa9b7f879ac86917f`.

```text
Godot headless load check passed.
```

### 실창 fx1 (Vulkan, 760x750, content_scale DISABLED, NR-2 +80% 속도 포함)

`merged/windowed_fx1.log` SHA-256 `82acb31400705e579dd8dfe7a84a4dc1d68486957a6bc6dbec76e860c3f43b08`,
엔진 로그 `merged/windowed_fx1_engine.log` SHA-256 `d3b2acfc25631d1138cf3d7cbc55f4803f742009a05c550a85cf4b0ac290a967`.

```text
NR-FX1 boot cloud_texture_cached=true load_count=1
NR-QA 10_fx1_cloud_trail_moving physical_pos=(0.0, 350.0) offset=350.0 state=2 gauge=409.333333333331 samples=4
NR-FX1 reflection source=nimbus_ride vy=-12.8788232803345 samples=0 smoke=5
NR-QA 11_fx1_reflection_smoke physical_pos=(0.0, 350.0) offset=350.0 state=2 gauge=409.333333333331 samples=0
NR-FX1 flight load_count_before=1 after=1
smasher_nimbus_ride_windowed_qa: ok captures=2 fx1 root=760x750 content_scale=DISABLED
NR-QA wrapper passed: exit=0 marker='smasher_nimbus_ride_windowed_qa: ok captures=2 fx1' Vulkan 760x750
```

캡처: `10_fx1_cloud_trail_moving.png` — 좌향 비행으로 왼쪽 벽(x=0)에 닿은 직후, 오른쪽으로 구름 퍼프 4샘플이 꼬리처럼
남고 뒤로 갈수록 옅고 작다(+80% 속도라 간격이 넓다). 캐릭터 실루엣·발밑 구름 분신 없음.
`11_fx1_reflection_smoke.png` — 반사 직후 샘플 0, 소비 연기 5 퍼프만 남음. 캐릭터 실루엣 없음.

종료 시 `Leaked instance: RefCounted … Reference count: 0` 줄은 1차·2차 모두 찍혔으나 래퍼의 심각-오류 분류에
걸리지 않아 PASS 다(ObjectDB 누수 줄은 기존에도 비결정적으로 관측됨). 후보 코드가 만든 누수 인스턴스 경로는
확인되지 않았다(미확인).

## 1차 RED 반증 (기준 eb8def137, 렌더러 코드는 2차와 동일)

### (a) 캐릭터 잔상 루프의 근두운 필터 제거 (조기 return + `continue`)

`red_a_filter_removed.log`, wrapper exit 1, SHA-256 `5d3812643c3a63782c06e073b6d76621ddb014c65efeea8792a1e8b647349a35`.

```text
ERROR: NR-FX1-01 nimbus samples must not blit the character sprite (got 4)
ERROR: NR-FX1-01 nimbus trail must not emit any region blit or polygon
ERROR: NR-FX1-01 all-nimbus trail must not resolve the current character pose
ERROR: NR-FX1-02 warp gate trail resolves the pose exactly once
smasher_nimbus_cloud_trail_render_smoke: FAIL failures=5
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

### (a2) `continue` 만 제거 (조기 return 유지)

`red_a2_continue_only.log`, wrapper exit 1, SHA-256 `36c70cd9d8dfdbad14207da26036c72505394316861d4e48268198a218037bad`.

```text
ERROR: NR-FX1-02 mixed trail keeps each source on its own drawer
smasher_nimbus_cloud_trail_render_smoke: FAIL failures=1
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

### (b) 지터 x 시드를 `randf()` 로

`red_b_randf_seed.log`, wrapper exit 1, SHA-256 `c88c294ef74ebb6960d00982d9eb7f657b3b61bc3052f6a2276bfeff8b9bb7d3`.

```text
ERROR: NR-FX1-04 drawing the cloud trail must not advance the global RNG
ERROR: NR-FX1-04 same sample id must draw identical puff geometry (puff 0) … (puff 11)
ERROR: NR-FX1-04 jitter helper must be pure
ERROR: NR-FX1-04 canvas puff center must equal sample center + deterministic jitter - rise
smasher_nimbus_cloud_trail_render_smoke: FAIL failures=15
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

반증 뒤 바이트 복원: `restore_hash.txt`
(SHA-256 `b7d12f907d45d9617d3b9ba82fd1c20cd03f41527f7a34352bd3185016aae24f`) —
`renderer=78D6E9EF…DD4D0 backup=78D6E9EF…DD4D0` 동일.

1차 엔진 로그 `windowed_fx1_engine.log` SHA-256 `00f21177706fd89bdd11528b45815813e7014a5d517d25e0caa83f38655b58c9`
(값: `boot cloud_texture_cached=true load_count=1`, `flight load_count_before=1 after=1`, `ok captures=2 fx1`).

## 락스텝 등재

`verify_focused_smoke_inventory.ps1 -Treeish HEAD`(첫 후보 커밋 d58254230):

```text
Focused smoke inventory: ok tree=b2768b05be856ed6446eabecbbb20bd9e5adfc7f tests=531 missing=5 allowed=5 new=0 stale=0
```
