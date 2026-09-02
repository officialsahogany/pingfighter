# 피드백21 블랙홀 불변 씰 반송 (본 트리 RED — 디스크 SHA 핀은 CRLF·WIP에 깨진다)

2026-09-02 관제탑. 후보 `b1a6b0fc3` 의 `godot/tests/feedback21_blackhole_invariance_smoke.gd` 는 본 트리에서
RED 라 **이번 착지에서 제외**했다(CI/pre-push 등재 줄도 함께 제외, 파일은 `D:\tmp\fb21_ref\held_seal\` 보관).
아이콘 배선 씰 `feedback20_dc2_dc3_art_wiring_smoke` 는 `icon_only` 로 GREEN 이라 그대로 착지했다.

## 왜 깨졌나

씰이 `FileAccess.get_sha256(res://scripts/...gd)` 로 **소스 파일의 디스크 바이트 전체**를 기준 커밋 blob 의 SHA 와
비교한다. 그런데
- 본 트리는 autocrlf 체크아웃이라 `viper_chaos_spear_fx_host.gd` 가 디스크에 CRLF(CR 1059개)로 놓인다.
  더티 0·HEAD 변경 0 인데도 SHA 가 다르다(`575713a36` vs blob `a626b48db`).
- `writhe_ember_material.gd` 는 다른 세션의 미커밋 WIP 가 얹혀 있어 어떤 SHA 핀도 맞지 않는다.
- 앞으로 두 파일에 정당한 수정(프리웜·성능)이 들어올 때마다 이 씰이 무관하게 RED 가 된다.

## 재설계 요구

블랙홀 "불변" 은 **사실 단언**으로 씰하라. 소스 텍스트는 `FileAccess.get_file_as_string` 로 읽고 `\r` 을 제거한 뒤:
1. `fx_host` 에 `BLACKHOLE_SHEET_` 로 시작하는 상수·`_blackhole_sheet_` 식별자가 **0건**.
2. `res://assets/.../viper_chaos_blackhole_sheet_imagegen_v2.png` 파일과 `.import` 가 **존재하지 않음**
   (`ResourceLoader.exists` false 도 함께).
3. `viper_skill_chaos_spear_effect_renderer.gd` 의 `func draw_chaos_blackhole(` 본문(다음 `func` 직전까지, `\r`
   제거·공백 정규화)의 SHA 가 기준 커밋 `851371516` 본문 SHA 와 일치 — 함수 단위 핀.
4. `build_pipeline_status()` 가 시트 키 없이 레거시 블랙홀 경로 `ok` 를 보고(현행 `_verify_legacy_runtime_path`
   유지).
역방향 RED: 임시로 `BLACKHOLE_SHEET_COLS := 4` 한 줄을 넣은 사본 문자열로 1번 단언이 RED 되는지 자체 검증.
표준 게이트 후 같은 브랜치 후속 커밋으로 tip 회신. 3장 배선 커밋과 합쳐도 된다.
