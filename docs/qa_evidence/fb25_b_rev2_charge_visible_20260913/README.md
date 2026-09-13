# Feedback25 B rev2 — 층 전환 충전 항상 표시

기준선 `479f9fe18b400608c7bd9c50c62e0d72e46c91ff`.
브랜치 `codex/fb25-b-rev2-charge-visible-20260913`.
워크트리 `E:/codex_tmp/bosspong_d2_rev3_1_20260912`.
관제탑 검토용 후보이며 본 트리 통합·푸시를 수행하지 않았다. D1 세션의 트리는 편집하거나 보존 커밋하지 않았다.

예고 지급이 있으면 만석·실지급 1개도 최소 1.20초의 충전 구간을 연다. 예고가 없는 일반 전환은 추가 지연이 없다.
모델은 `requested`·`clamped`를 발행하며, 만석 모델은 active 상태에서 비행/도착 배열이 비어 있다.
`floor_glow`는 LEAD 0.30초부터 종료까지 플레이어의 점등 슬롯에 RGB 1.35, 알파 0.90~1.00의 0.60초 맥동을 곱한다.
포락 Dictionary 및 기존 쿼드 버퍼를 재사용하므로 이 기능의 프레임별 컨테이너·텍스처 할당과 추가 draw 호출은 없다. 기존 도착 재점등은 동시에 유지한다.
자연 종료·스킵·페이즈 이탈·clear에서 발광을 즉시 해제한다.

스킵은 0.80초 이후 새 확인 press만 허용한다. 시작 전에 눌린 클릭·Enter·Space·패드 A·ui_accept는 해제될 때까지 무시한다.
E1 호스트는 변경하지 않았다. 기존 E1 production-input 씰의 입력 시각만 0.30→0.90초로 조정했다.
중앙 LED의 독립 스케일 인자는 현재 숫자 호출에 없어 핸드오프의 허용 조건에 따라 생략했다.
기존 숫자 값 변경과 슬롯 도착 펄스는 유지된다.

## 검증

| 검사 | 결과 |
|---|---|
| B / E1 / F2 / row / presentation | wrapper exit 0, `PASS=5 FAIL=0 TOTAL=5` |
| B | `FB25_B_CHECKS checks=108 failures=[]` |
| E1 | `FB25_E1_CHECKS checks=78 failures=[]` |
| F2 | `ember_top_bar_noncombat_surfaces_smoke: ok failures=0` |
| 기존 줄/포락 | row 933개, presentation 181개 검사 통과 |
| 역방향 | wrapper exit 0; formula·hold·MIN=0 사본 각각 smoke wrapper exit 1, 의도한 FAILED 도달 |
| MIN=0 production 사본 | `full row production segment lasts 1.20` 단언에서 RED |
| Vulkan | engine/wrapper exit 0; `fb25_b_rev2_charge_visible_qa: ok captures=3 failures=[]` |
| 최종 경고 | wrapper exit 0, 변경된 11개 GDScript 경고 0 |
| 최종 헤드리스 로드 | wrapper exit 0, graceful shutdown complete, load check passed |
| diff | `git diff --check` exit 0 |

역방향 실행 후 production 소스 해시 불변을 확인했다. 전체 nightly suite는 실행하지 않았다.
첫 실행의 누락된 import 캐시는 source SHA256·import sidecar·source MD5·artifact SHA256이 일치하는 donor만 읽어 보충했다.
캐시 150파일을 보충한 뒤 전체 캐시는 117,962,967 bytes. E: 잔여 74.21GiB에서 작업 캐시 최대 1GiB / 잔여 70GiB 한도로 수행했다.
헤드리스 import와 본 트리 캐시 편집은 수행하지 않았다. 초기 누락 캐시 및 테스트 입력 버퍼 실패는 최종 통과 결과와 구분한다.

## 실창 캡처

2020×1246, Mobile/Vulkan, 실제 battle drawer → fullscreen map → 후행 HUD 경로.
E1 호스트를 만들지 않은 fixture에서 줄 발광만 비교했다. 캡처 시각은 충전 시작 +0.60초이며 알파가 최저인 시점이다.
RGB 1.35는 셰이더 입력 배율이며 화면 전체 밝기가 35% 증가한다는 뜻이 아니다.
동일 장면에서 발광만 끈 대조와 비교해 변경된 슬롯 픽셀의 RGB 합이 다음과 같이 증가했다.

| 실지급 | 캡처 | 변경 픽셀 | ON/OFF RGB 합 |
|---|---|---:|---:|
| 0 (만석) | [만석](count0_middle_row_only_2020x1246.png) | 2636 | 1.0661 |
| 1 | [1개](count1_middle_row_only_2020x1246.png) | 2252 | 1.0662 |
| 3 | [3개](count3_middle_row_only_2020x1246.png) | 393 | 1.0657 |

상태·도착 배열·실제 HUD draw 리시트는 [capture_receipts.json](capture_receipts.json)에 있다.
각 이미지 원본과 발광 OFF 대조는 아래 ignored 경로에 보존된다. 새 텍스처/셰이더를 추가하지 않았다.

- `godot/.godot/fb25_b_rev2_visual_54640_20260913125319026/`
- `godot/.godot/fb25_b_rev2_final_smokes.log`
- `godot/.godot/fb25_b_rev2_reverse.log`
- `godot/.godot/fb25_b_reverse_37396_20260913125054924/`
- `godot/.godot/fb25_b_rev2_final_warnings.log`
- `godot/.godot/fb25_b_rev2_final_load.log`
