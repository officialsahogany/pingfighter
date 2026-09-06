# D1 v1 관제탑 판정용 실제 Vulkan 캡처

측정 레인 플래그 해제를 기다린 뒤 실행했다. 기존 v1 생산 자산/렌더 코드는 변경하지 않았다.
실제 `ActiveItemEffectRenderer.draw_field_effects`에 흡인진·금강결계 활성 context를
전달한 고정 장면이다. 단색 배경이므로 전체 전투/게임 플레이 인증은 아니다.

| 해상도 | v1 | 크롬 제거 | 정적 LOD |
|---|---|---|---|
| 760×750 | [v1](qa/d1_v1_760x750.png) | [제거](qa/d1_removed_760x750.png) | [LOD](qa/d1_static_lod_760x750.png) |
| 2020×1246 | [v1](qa/d1_v1_2020x1246.png) | [제거](qa/d1_removed_2020x1246.png) | [LOD](qa/d1_static_lod_2020x1246.png) |

원본 프레임과 [receipt](qa/capture_receipts.json)를 보존한다. 2020×1246에서는
760×750 플레이필드를 중앙에 놓았다. 행은 0/2, LOD는 48 FPS 조건이다.
채움/아이콘을 제외한 크롬 제거 픽셀 차이는 두 해상도 모두 4,371(요구 >180)이다.

```
FB23_D1_CURRENT_CHROME_OK
FB23_D1_WRAPPER_OK exit=0 serious=0 captures=6 priority=BelowNormal
```

관제탑 v1 유지/v2 재생성 판정 대기. 17개 공용 지속형 게이지 드로어 배선은 이 판정 이후다.
