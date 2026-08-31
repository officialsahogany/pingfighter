# Feedback16 Q3 환격전 통일 버튼 후보

## 상태와 사용 경계

- 관제탑 승인: **대기 중**
- 런타임 승격: 승인 전 금지. 이 폴더의 파일을 `godot/assets/`로 복사하거나
  합일 화면 및 공용 버튼 production 경로에 연결하지 않는다.
- 폴백: 현재 production의 절차식 버튼 드로어와 기존 텍스처 경로를 유지한다.
- 임베디드 텍스트: 없음. 버튼 라벨은 런타임 폰트와 로케일이 그린다.
- `*_source_magenta.png`는 저장소의 source-image ignore 정책에 따라 이
  격리 워크트리에만 보존한다. 후보 커밋에는 README와 `*_alpha_atlas.png`만
  넣는다.

## 생성 의도와 레퍼런스 역할

프롬프트 의도는 먹색 패널, 낡은 황동/금속 테두리, 옥색 또는 주홍색 상태
강조를 사용하는 한국 판타지 무공 UI의 빈 버튼 프레임 여섯 개를 한
아틀라스에 만드는 것이었다. secondary와 primary가 같은 골격을 공유하면서
idle, hover, pressed 상태가 밝기·테두리·압입감으로 구분되고, 중앙에는
한글 라벨을 런타임에서 올릴 넓고 조용한 영역을 남기도록 했다. 생성 원본은
hard-edge 배경 제거를 위한 단색 마젠타 배경이며 이미지 자체에는 텍스트가
없다.

`D:\tmp\fb16_ref\image7.png`와 `image8.png`는 합일 선택/확인 화면에서
버튼의 배치, 두 버튼의 역할, 주변 명암과 라벨 길이를 파악하기 위한 **문맥
전용** 레퍼런스다. 프레임 미술의 정본, 픽셀 치수 정본, 잘라 쓸 소스가
아니다.

## 후보와 상태 순서

- 후보 A (`candidate_a_*`): 각진 황동 기하 장식과 옥색/주홍 상태선을 가진
  비교적 기계적인 프레임.
- 후보 B (`candidate_b_*`): 양 끝 매듭 장식과 얇은 금색/옥색 상태선을 가진
  비교적 전통적인 프레임.

두 후보 아틀라스의 의미상 배치는 동일하다.

| 행 | 열 0 | 열 1 | 열 2 |
|---|---|---|---|
| 위 행 | secondary idle | secondary hover | secondary pressed |
| 아래 행 | primary idle | primary hover | primary pressed |

이 표는 생성 의도와 상태 순서만 봉인한다. 현재 크롭 파일을 곧바로 균등
분할해 production에 사용하는 계약은 아니다.

## 직접 재검증한 파일 정보

검증 시점: 2026-08-31. SHA-256은 이 워크트리의 현재 파일 바이트에서 직접
계산했다. 알파 bbox는 `(x0, y0, x1, y1)`이며 `x1`, `y1`은 제외 경계다.

| 파일 | 픽셀 크기 | 모드 | 바이트 | SHA-256 | non-zero alpha bbox |
|---|---:|---|---:|---|---|
| `candidate_a_source_magenta.png` | 1536x1024 | RGB | 1,521,938 | `f8e7ca7be8630e30c4da8bbb5d5c8d9a721b9edb7a6f38e519757bc2818a37d0` | 해당 없음 (알파 채널 없음) |
| `candidate_a_alpha_atlas.png` | 1500x501 | RGBA | 840,450 | `4562e2da67b7169960c65a35927dbef43c04ff129a7253bb5d7317a3ebb40f1d` | `(10, 10, 1490, 491)` |
| `candidate_b_source_magenta.png` | 1536x1024 | RGB | 1,627,313 | `c2252dd1dfe54262ac60e55811d5c0b6209febada71c05246259ad5850c07336` | 해당 없음 (알파 채널 없음) |
| `candidate_b_alpha_atlas.png` | 1515x503 | RGBA | 968,916 | `ec27f92061b620d5f25b0908a69f5b69ce1c48042f8d7123c73052fdfd877bdf` | `(10, 10, 1505, 493)` |

두 RGBA 파일의 네 모서리 알파는 모두 0이다. 알파 값은 0 또는 255만
존재하며 반투명 픽셀은 없다. 후보 A의 1500x501과 후보 B의 1515x503은
승인 검토용 크롭 치수이며, 특히 높이가 2로 정확히 나뉘지 않으므로
normalized 3x2 런타임 아틀라스가 아니다.

## 거부 이력과 승인 후 필수 재측정

첫 생성 시도의 불투명 checkerboard 산출물은 reject했으며 repo에 보관하지
않았다. 위 표의 파일과 SHA-256에는 그 산출물이 포함되지 않는다.

관제탑이 A 또는 B를 명시적으로 승인한 뒤 다음을 새 산출물에서 다시
측정하고 봉인한다.

1. 여섯 셀의 픽셀 크기가 완전히 같은 exact normalized 3x2 아틀라스로
   정규화하고, 각 셀의 픽셀 rect와 normalized UV rect를 기록한다.
2. 장식, 외곽선, 눌림 변형을 침범하지 않는 9-patch 여백
   `(left, top, right, bottom)`을 상태별로 재측정한다.
3. 가장자리 장식과 glow를 제외한 label safe-center rect를 재측정하고,
   실제 한국어 라벨의 중앙 정렬과 여백을 확인한다.
4. idle/hover/pressed의 동일 골격, static LOD 가독성, production 입력 경로와
   픽셀 캡처를 검증한 뒤에만 공용 버튼 드로어 승격을 검토한다.

그 전까지는 현재 절차식 폴백과 기존 production 버튼 경로가 정본이다.
