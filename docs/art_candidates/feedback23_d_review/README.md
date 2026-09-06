# FB23-D c01 — 관제탑 아트 판정용

현재 상태: 관제탑 `6f3bdc6ac`에서 D2/D3를 승인했다. 아래는 승인 전 후보 기록이며,
승격 결과는 [런타임 검증 보고](../../qa_evidence/feedback23_d/README.md)를 본다.

2026-09-07 사용자 지시 `imagegen으로 변경`으로 내장 imagegen 생성 완료.
기준 `b13911a97fb20f962f0ef096c914c9474fbeb0ef`, 격리 브랜치
`codex/fb23-d-bitmap-chrome-20260906`. 이 묶음은 **후보만**이며 런타임 승격 전이다.

## 먼저 볼 시안

- [D2 초식 교체 — 3·5·6칸](c01_swap_review.png)
- [D3 층 명판 — 한/러 문구, 밝은/어두운 배경](c01_floor_review.png)
- [9종 부품 어두운 배경](c01_contact_dark.png) / [밝은 배경](c01_contact_light.png)

위 시안은 Pillow 오프라인 조합이며 Godot/Vulkan 캡처가 아니다.
D2는 기존 초식 orb 6개와 `viper_skill_config.gd`의 실제 이름을 사용한다.
두 번째 카드가 선택 상태다. 제목/이름/안내/층 표기는 조합 시 폰트로 그렸고,
소스·알파·후보 비트맵에는 문자가 없다. 레퍼런스의 별도 고정 인장은 넣지 않았다.
D3는 기존 카탈로그의 2층·9층 한국어 및 더 긴 11층 러시아어를 사용한다.
명판과 인장, 구름 3종을 합쳐 비트맵 5개다. 원호·광선·모션은 배치 E 소유다.

## 검수 및 재현

`source/`는 생성 원본과 원본 좌표계의 알파 이미지, `candidate/`는 투명 여백 16px를
더한 크롭이다. 카드와 선택 오버레이는 동일한 source 크기/크롭 원점을 유지했다.
소켓은 모델이 실제 RGBA를 반환하여 원본 알파를 보존했다.
`d2_socket_chroma_review_derivative.png`는 명시적인 후처리 파생본이며 생성 원본이 아니다.

`prepare_candidates.py`는 저장소 표준 크로마 제거기를 사용하고, 장식 내부에 닫힌
마젠타 잔여와 소켓의 24px 미만 분리 잡점을 제거한다. 허용 팔레트에 없는 마젠타만
제거하며 각 원본 SHA-256, 크기, 크롭, 제거 개수를 `alpha_qa.json`에 기록한다.
두 배경 접촉 시트를 눈으로 확인했고 눈에 띄는 마젠타 프린지는 발견하지 못했다.

```
py -3 docs/art_candidates/feedback23_d_review/prepare_candidates.py
FB23_ART_ALPHA_QA_OK assets=9 corners=0 edge=0 magenta=0 card_registration=matched
py -3 docs/art_candidates/feedback23_d_review/compose_previews.py
FB23_OFFLINE_COMPOSITION_OK swap=3,5,6 floor=ko2,ko9,ru11 themes=dark,light runtime_promoted=0
```

의존성: Pillow, NumPy, SciPy. 오프라인 실행은 BelowNormal 프로세스에서 수행했다.
`candidate_anchors.json`의 원본 픽셀 좌표는 시각 검토로 정한 보수적인 안전 영역 제안이다.
소켓 중앙 수평/수직 알파 구멍을 추가 실측했다. D2 카드 rect는 이 content 영역에서
파생한 조합 시안 좌표다. D3는 끝 장식을 고정하고 가운데만 가로 확장한다.
이는 아직 승인된 런타임 히트/레이아웃 정본이 아니다.

## 남은 판정과 실행

1. D1 현행 v1 실제 Vulkan 캡처 → 관제탑 v1 유지/v2 판정. 현재
   `D:/tmp/stutter_audit_0902/LANE_BUSY.flag`가 있어 **WAIT**다. 실패로 기록하지 않으며
   플래그가 사라진 뒤 재시도한다. 초안 캡처 도구는 실행 미검증으로 이 후보 커밋에서 제외했다.
2. 관제탑 D2/D3 c01 승인 또는 수정 지시.
3. 승인 후 공용 게이지 17경로, 교체 모달, 층 명판 런타임 배선·프리웜·콜드 진입 측정,
   정/역 receipt·기존 씰·warning/load/diff·760×750/2020×1246 Vulkan·7로케일 검증.

후보 파일 외 Godot 생산 경로는 변경하지 않았다. 7로케일 런타임 글리프 fallback,
성능, 입력/히트, 전체 게임 동작은 이 오프라인 시안으로 검증되지 않는다.
후보 PNG는 범위를 한정한 `.gitattributes` 규칙으로 Git LFS에 보존한다.
통합/푸시는 하지 않으며 착지는 관제탑이다.
