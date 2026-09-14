# NR-ART-1 rev3 — 과거 사전 검사 기록 (401a091)

> 이 문서는 **보호 조건 정정 전 401a091의 과거 RED 기록**이다. 관제탑의 최신 허용으로
> 마스크를 재분류하고 1px 외곽선을 완성했다. 현재 후보·GREEN 씰·v1/rev3 비교는
> [README.md](README.md)를 따른다. 아래의 대기/미완성 문구는 당시 상태를 보존한 것이다.

**rev3 완성 후보가 아니다.** 기존 5장과 `candidate_contract.json`은 반려된
`920a704da58846a39fb5e923ae97fc94d38d7506`의 rev2 그대로다. 이 변경은 새 원화,
품질 씰, 첫 프레임 비교와 조건 충돌 증거만 추가한다. 본 트리·런타임·인셋·manifest 변경은 없다.

- [v1 / 반려 rev2 / rev3 사전 합성 4배 비교](qa/v1_rev2_rev3_preflight_compare_4x.png)
- [새 구름만 8배 보기](qa/cloud_rev3b_snap_preview_8x.png)
- [보호된 중앙 접점 20배](qa/rev3_protected_center_contact_20x.png)
- [실측과 충돌 좌표](qa/rev3_preflight_report.json)
- [원화 4안의 품질 검사](qa/rev3_source_assessments.json)

## 새 원화와 확인된 결과

v1 첫 idle 프레임을 실제 이미지 레퍼런스로 AutoSprite에 업로드한 뒤
`generate_pose`로 구름만 2안 생성했다(총 6 credits). 이후 사용자 요청의 imagegen
대체 경로로 2안을 더 만들었다. 제공된 원화에 수평 워프나 봉우리 위치 재배치를 하지 않았다.
후처리는 배경 제거, NEAREST 88×34 정렬, 원본 4색 팔레트 스냅뿐이다.
imagegen 두 출력은 실제 투명 알파 대신 불투명 체크무늬를 반환해 검토용으로만 정리했다.
도구·원화 ID·전체 프롬프트는 [provenance](rev3_generation_provenance.json)에 기록했다.

비교에 사용한 AutoSprite 두 번째 원화는 다음 상태다.

| 항목 | 결과 |
| --- | --- |
| 구름 레이어 외곽선 8-연결 성분 | **1개** |
| 외곽선 색이 없는 알파 경계 픽셀 | **0** |
| 고립 그늘 픽셀 | **0** |
| 엄격한 native 1px 경계 밖 외곽선 픽셀 | **97 — RED**, 일부 두께가 2px |
| v1 소용돌이 복사 | 원본 (74,112)-(88,122)의 본체/그늘 무늬 92픽셀, diff **0** |
| 첫 프레임 캐릭터 마스크 diff | **0** |
| 첫 프레임 발 보호 띠 diff | **0** |
| 기존 보호 마스크 적용 후 새 구름 외곽선 8-연결 성분 | **13개 — RED** |

1px 두께는 native 출력 알파의 4-이웃 내부 경계로 엄격하게 측정했다. 이 결과를
최종 품질 GREEN으로 표시하거나 56프레임 완성 후보로 확대하지 않았다.
넓은 최종 crop의 단순 색 카운트에는 캐릭터 발 픽셀도 들어가므로, 그 18개 값은
구름 씰에 사용하지 않는다. 13개는 원화의 예정 외곽선 위치 중 출력에서도 navy이며
기존 캐릭터/테두리 픽셀과 겹치지 않는 새 구름 픽셀만 센 값이다.

## 보호 조건의 충돌

이전 구현의 보호 마스크가 **실제 캐릭터 외에 옛 구름 테두리도 보호**한다.
예를 들어 v1의 (54,100)은 옛 구름의 검은 윗테두리 `(17,10,18,255)`지만,
기존 4색 구름 팔레트 밖이라 요청 캐릭터 마스크에 포함돼 있다.
또한 추가 보호 마스크는 연결된 크림 영역 밖의 모든 불투명 픽셀을 고정한다.
이 때문에 새 원화의 깨끗한 윤곽 위에 옛 구름 조각이 다시 남는다.

중앙 윗면에도 별도 충돌이 있다. (80,106)은 원본 크림색 `(253,246,218,255)`,
바로 위 (80,105)는 투명이며 **둘 다 발 보호 띠 안**이다.
이 두 픽셀을 고정하면서 최종 PNG의 이 노출 경계에 새로운 navy 외곽선을 넣을 수 없다.

진행에 필요한 해석을 사용자에게 질문한 상태이며, 답변을 승인으로 간주하거나 마스크를
임의로 약화하지 않았다.

1. 연속 외곽선은 캐릭터 합성 전 구름 레이어에서 검사하고 최종 캐릭터·발 diff 0을 유지할지,
   최종 PNG 자체의 연속성을 요구하고 충돌 부위를 먼저 정정할지.
2. 실제 캐릭터와 발 보호는 그대로 두고, 옛 구름 테두리의 잘못된 보호 분류를 수정할지.

## 재현 및 반증

```powershell
py -3 prepare_rev3_sources.py
py -3 prepare_rev3_review.py
py -3 style_seals.py source/cloud_rev3b_with_v1_spiral_preflight.png --report qa/rev3_master_style_report.json
py -3 style_seals.py source/cloud_rev3b_with_v1_spiral_preflight.png --counterproof outline
py -3 style_seals.py source/cloud_rev3b_with_v1_spiral_preflight.png --counterproof shadow
```

품질 검사는 현재 **exit 2 / NR_ART_1_REV3_STYLE: RED**다. 외곽선 끊김과 고립 그늘
주입 반증은 각각 해당 레그 실패와 실제 자식 프로세스 exit 2를 확인했다:
[반증 기록](qa/rev3_style_negative_suite.json).

보호 해석 확인 후에도 native 1px 두께와 최종 밴딩/실루엣 검증을 완료해야 한다.
그 뒤에만 5장·56프레임을 합성하고 전체 씰, 정식 4배 비교, diff 마스크를 갱신한다.
이전 rev2의 56프레임 GREEN 기록은 rev3의 증거로 재사용하지 않는다.
런타임 승격과 실제 Godot 검증은 관제탑 아트 승인 후 별도 단계이며, 착지는 관제탑 소유다.
