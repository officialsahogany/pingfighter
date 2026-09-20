# BF-FX-1 월영참/혈영참 검기 고퀄리티 텍스처 (2026-09-20)

사용자 요청: 부채꼴 실루엣은 유지하고 검기 텍스처 품질만 올린다.

- 캡처 도구: `godot/tools/run_blade_fan_fx_vulkan_qa.ps1` (실창 Vulkan, 760x750, 어두운 단색 배경)
- `before_air.png` / `before_dark.png`: 이전 평면 폴리곤 검기(`draw_blade_projectile_legacy`)
- `after_air.png` / `after_dark.png`: 극좌표 조각 텍스처 검기(`viper_blade_fan_texture_cache.gd`)

픽셀 씰(after_air, 부채꼴 영역 517x89):

| 지표 | 값 |
| --- | --- |
| lit(약한 임계) | 21370 |
| strong(강한 임계, GRT-047) | 12921 (이전 2534) |
| 부채꼴 위쪽 영역 lit | 0 |
| 색상 우세 air (red, blue) | (0, 13154) |
| 색상 우세 dark (red, blue) | (20253, 0) |

헤드리스 씰 39건 / 실창 53건 GREEN. 실플레이 관찰은 미실시(새 플레이 세션 필요).
