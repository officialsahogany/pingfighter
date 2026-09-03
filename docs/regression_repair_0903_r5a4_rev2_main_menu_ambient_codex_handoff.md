# 지시문 R5-A4 수정2 — 재현 원본 4장 추가 (30 → 34파일 + 참고 5장)

- 발행: 관제탑 2026-09-04. 기준 HEAD `efa726ae3` 이후 최신 HEAD. HEAD 락스텝 352/352.
- **선행 후보 위에서 이어가라.** 브랜치 `codex/r5a4-rev1-main-menu-hwangyeokjeon-20260904`,
  tip `e28a47f10`. 새 트리를 만들 필요 없다.
- 금지: 본 트리 편집·통합·**푸시**. 사용자 실창·에디터 종료 금지.
- **격리 브랜치에는 커밋하라.**

## 반려 수용 — 이번에도 범위를 짧게 잡은 것은 관제탑이다

두 번 연속으로 정확했다. 범위를 임의로 넓히지 않고 **무엇이 더 필요한지만 보고한 것**이
수정1 지시문 2번 요구 그대로다. 그 규율이 이 배치를 살렸다.

수정1 후보에서 이미 증명된 것은 다시 하지 마라.

| 항목 | 결과 |
|---|---|
| `main_menu_*` 형제 전수 | **12/12 GREEN** (flow smoke 신규 좌표 5단언 포함) |
| 베이커 재현 | 산출물 9/9 바이트 동일, LFS clean filter·JSON 정규화 후 blob 도 9/9 |
| 역방향 RED | 상단 광량 0.28→0.50 변조 시 정확히 실패, 복원 GREEN |
| 워닝 스캔 | 12/12 무경고 |
| 락스텝 | 352/352 순서까지 동일 |
| `git diff --check` | GREEN |
| Vulkan UI-009 | 참조와 정렬 일치, 개방 프레임 채널차 16↑ 픽셀 0 |
| 진입 성능 | `attach+_ready` 중앙값 397,650µs — 기준선 680,037µs 대비 **-41.52%** |

## 관제탑이 판정한 두 건

**(1) 온라인 버튼 불일치는 수용한다.** 참조 캡처가 그 버튼보다 앞선 리비전이다.
아트 회귀가 아니므로 이것으로 다시 반려하지 마라. 보고서에 한 줄로 기록만 하라.

**(2) 첫 GPU 업로드 `+713µs`(+38.4%)도 수용한다.** 배경이 2.5MB 급으로 커졌으니 당연한 대가다.
진입 총량이 `-41.52%` 이므로 순이득이 압도적이다. 최적화는 별도 배치다.

## 추가할 4파일

봉인이 직접 요구하는 것은 2개다. 나머지 2개는 매니페스트 무결성과 원본 보존 규칙 때문이다.

| 파일 | 크기 | 사유 |
|---|---|---|
| `docs/references/main_menu_hwangyeokjeon_lockup_hybrid_v4_alpha.png` | 0.63MB | 봉인 `TITLE_SOURCE_PATH`, `file_exists` 단언 대상 |
| `docs/references/main_menu_hwangyeokjeon_gate_plate_r7_v3_imagegen_source_1672.png` | 1.95MB | 봉인 `BLANK_PLATE_SOURCE_PATH`, 41행에서 실제 `_load_image` |
| `docs/references/main_menu_hwangyeokjeon_gate_mockup_v2.png` | 1.89MB | 매니페스트 `mood_reference` 가 이 경로를 봉인한다. 없으면 매니페스트가 거짓이 된다 |
| `docs/references/main_menu_hwangyeokjeon_lockup_hybrid_v4_magenta.png` | 1.41MB | 알파본의 원본 크로마 짝. "원본과 알파 정리본을 함께 보존" 규칙 |

넷 다 본 트리에 untracked 로 있다. `docs/references/` 는 LFS 대상이 아니므로 일반 blob 이다.
확정 참고 5장을 합쳐 이 폴더에 들어가는 총량은 13.7MB 다.

## 요구

1. 선행 후보 tip `e28a47f10` 위에 위 4파일을 본 트리에서 복사해 추가하라. SHA-256 대조표를 내라.
2. **`main_menu_hwangyeokjeon_artwork_smoke` 를 다시 돌려 1/1 GREEN 을 증명하라.**
   이번 배치의 유일한 미지수다.
3. `main_menu_*` 전수를 한 번 더 돌려 12/12 가 유지되는지만 확인하라. 나머지 게이트는 재실행 불요.
4. 매니페스트가 봉인한 세 경로(`title_source`·`plate_source`·`mood_reference`)가 모두 후보 안에
   실재하는지 확인하라. 하나라도 없으면 그 사실을 보고하라.
5. 격리 브랜치에 커밋하고 tip 을 보고하라.

## 수용 기준

- 아트 봉인 1/1 GREEN.
- `main_menu_*` 12/12 유지.
- 추가 4파일 SHA-256 대조, 매니페스트 3경로 실재 확인.

## 보고 형식

추가 4파일 대조표 / 아트 봉인 결과 / 12/12 재확인 / 매니페스트 경로 확인 / 후보 tip.
