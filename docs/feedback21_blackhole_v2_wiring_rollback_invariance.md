# 피드백21 — DC-3 블랙홀 v2 배선 롤백 불변 씰

기준: `8513715166cef1197747e7a529cb79d0c71af1f7`.

`2be4a8495`에서 아이콘 3종 배선과 함께 들어간 블랙홀 v2 런타임 배선만 후속으로 되돌렸다. 승인된 세린 기본 초식 아이콘 3종, 안정 경로, SHA/로드/프리웜 씰과 CI 등재는 유지한다.

## 블랙홀 불변 계약

- `viper_chaos_blackhole_sheet_imagegen_v2.png`와 `.import`는 production tree에서 제거한다.
- `viper_chaos_spear_fx_host.gd`, `viper_skill_chaos_spear_effect_renderer.gd`, `writhe_ember_material.gd`의 블랙홀 렌더 경로는 기준 커밋의 Git blob과 byte-identical이다.
- 따라서 동일 상태·동일 elapsed 입력에서 절차형 디스크/균열 프레임의 셰이더 픽셀 산출은 기준 커밋과 동일하다. 새 시트·프레임 선택·ADD 합성·화면 클립 레이어는 production path에 남지 않는다.
- `feedback21_blackhole_invariance_smoke.gd`가 기준 SHA-256, v2 시트 부재, 기존 5-layer/5-texture pipeline, 절차형 블랙홀/균열 가시성과 cleanup을 고정한다.

| 기준 파일 | SHA-256 |
| --- | --- |
| `viper_chaos_spear_fx_host.gd` | `3d76a355f853751400455978e5f265cb6a71e042adadfddeea0997b30df3bf67` |
| `viper_skill_chaos_spear_effect_renderer.gd` | `1089cb2736edddc2baae667b3c8d06cfcb75eba80bbb04547e1844732420bf3d` |
| `writhe_ember_material.gd` | `6b6f0a191e86d7976783845b2551de7faee56d6a825b8939f510b53e8ecb873f` |

DC-2 실창 QA는 아이콘 3종의 캐릭터 선택·도감·TAB production 소비 경로만 한 장에 캡처한다. 블랙홀 단언과 캡처는 제거했다.
