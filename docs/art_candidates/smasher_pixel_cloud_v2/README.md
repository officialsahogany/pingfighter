# 한미량 구름 v2 · NR-ART-1 rev4 검토 후보

**56프레임 후보 씰 GREEN · review_pending.** rev3에서 **기존 1px 외곽선의 색만** 바꿨다.
본 트리·런타임 경로·인셋·manifest는 편집하지 않았다. 관제탑이 아트 승인과 착지를 담당한다.

- 브랜치: `codex/smasher-pixel-cloud-fuller-20260914`
- 격리 트리: `C:/codex_gate_trees/mt_d_8b29f013_20260910`
- 비교 기준 rev3: `cfc3fa7d4d07f88e9c8003184978a8e94cc9d19f`
- 지시문: `fc286c685` NR-ART-1 및 관제탑의 rev4 외곽선 색상 한정 정정.

## 먼저 볼 이미지

- [v1 / rev3 / rev4 첫 idle 프레임, NEAREST 4배](qa/idle_v1_rev3_rev4_first_frame_4x.png)
- [5개 모션 첫 프레임, 4배](qa/first_frames_v1_rev3_rev4_overview_4x.png)
- [밝은 배경에서 외곽선 비교, 8배](qa/outline_color_v1_rev3_rev4_light_8x.png)
- [rev4 구름 레이어, 8배](qa/cloud_master_rev4_8x.png)

| 모션 | 후보 | 명시 (cols, rows, frames) | 전체 v1/rev3/rev4 4배 대조 | rev3→rev4 첫 프레임 diff |
| --- | --- | --- | --- | --- |
| idle | [PNG](hanmiryang_pixel_idle_v2_4x2_160.png) | (4,2,8) | [대조](qa/idle_v1_rev3_rev4_compare_4x.png) | [마스크](qa/idle_rev3_rev4_diff_mask_4x.png) |
| left | [PNG](hanmiryang_pixel_left_v2_4x2_160.png) | (4,2,8) | [대조](qa/left_v1_rev3_rev4_compare_4x.png) | [마스크](qa/left_rev3_rev4_diff_mask_4x.png) |
| right | [PNG](hanmiryang_pixel_right_v2_4x2_160.png) | (4,2,8) | [대조](qa/right_v1_rev3_rev4_compare_4x.png) | [마스크](qa/right_rev3_rev4_diff_mask_4x.png) |
| attack_left | [PNG](hanmiryang_pixel_attack_left_cloud_v2_4x4_160.png) | (4,4,16) | [대조](qa/attack_left_v1_rev3_rev4_compare_4x.png) | [마스크](qa/attack_left_rev3_rev4_diff_mask_4x.png) |
| attack_right | [PNG](hanmiryang_pixel_attack_right_cloud_v2_4x4_160.png) | (4,4,16) | [대조](qa/attack_right_v1_rev3_rev4_compare_4x.png) | [마스크](qa/attack_right_rev3_rev4_diff_mask_4x.png) |

셀은 160×160, row-major이며 그리드는 이미지 크기로 추론하지 않는다.
비교의 v1은 승인 구름 기준선을 뜻한다. 실제 승인 공격 원본은 attack_left v2 / attack_right v3다.
파일명 `_v2`는 구름 후보 버전, rev4는 검토 차수다.

## 외곽선 색과 원인 확인

v1에는 여러 외곽선색이 있다. 이번에는 **v1 구름 상단 (54,100)과 캐릭터 외곽선 (70,28)에
공통으로 있는 RGBA (17,10,18,255), #110A12**를 직접 채취해 고정했다.

픽셀 조사에서는 rev3의 선이 합성에서 삭제되거나 황갈색으로 바뀌는 현상이 재현되지 않았다.
preflight와 rev3 마스터의 경계, 최종 PNG의 노출된 구름 경계는 모두 `#1B1E3E`였다.
rev3의 네 색 스냅 허용 집합에는 이 남색만 외곽선 역할로 등록되어 있었고, 더 짙은 원본 상단선
`#110A12`는 빠져 있었다. 어두운 비교 배경 `#232733`과 기존 남색 선의 낮은 대비는
선이 약하게 읽힌 이유일 수 있지만, 이를 합성 누락의 증거로 기록하지 않았다.

rev4의 역할별 스냅 허용 집합은 크림 3톤 + 원본 `#110A12`다.
기존 1px 경계만 이 색으로 매핑하며 내부 크림은 다시 양자화하지 않는다.
원화 생성·리사이즈·형태 보정은 수행하지 않았다.
원본 좌표·허용 팔레트·preflight/최종 경계 실측·추정과 사실의 구분은
[rev4_provenance.json](rev4_provenance.json)에 기록했다.

## 씰

| 항목 | 결과 |
| --- | --- |
| 외곽선 픽셀 색 == 채취한 v1 외곽선 색 | **불일치 0** |
| rev3 대비 외곽선 밖 RGBA / 알파 diff | **0 / 0** |
| 실제 변경 | 노출된 외곽선 **11,219픽셀의 RGB만** |
| 캐릭터·발 RGBA / 보호 마스크 diff | **0 / 0** |
| 구름 bbox | **88×34**, rev3 동일 |
| 중앙 윗면·발바닥 접점·하단 y | 원본 및 rev3 동일 |
| 합성 전 / 최종 가림 인지 외곽선 성분 | **1 / 1** |
| 1px 경계 밖 선 / 2×2 외곽선 블록 | **0 / 0** |
| 3톤 띠·고립 그늘·소용돌이 | rev3 픽셀 그대로, 고립 그늘 **0**, v1 소용돌이 **92픽셀 diff 0** |
| 실루엣·그리드·프레임 이동 | rev3 동일, 마스터 언덕 4·밑동 3, 5장 56프레임 |
| 팔레트 / 최소 셀 여백 | 승인 원본의 부분집합 / **18px** |
| 반증 | **18개** 모두 의도한 RED, 실제 자식 exit 2 |

마스크도 rev3 커밋에서 읽어 고정했다. 캐릭터에 가려진 구름 선은 원본 RGBA가 그대로인
캐릭터 픽셀 아래에서만 연결한다. 캐릭터 바깥의 끊김은 복구하지 않는다.
기존 기하·발·프레임 씰을 재사용하고 색 일치·색상 한정 diff 레그를 추가했다.
잘못된 황갈색, 옛 남색, 레이어 색 오류, 내부 크림 변경을 각각 주입한 반증도 포함했다.

- [전체 씰](qa/rev4_seal_report.json) · [사전 검사](qa/rev4_preflight.json)
- [18개 반증 및 실제 종료코드](qa/rev4_negative_suite.json)
- [본 트리·승인 원본·마스크 불변 확인](qa/rev4_scope_receipt.json)
- [현재 후보 계약·해시](candidate_contract.json)

5장 전 셀의 2배 보기, 4배 첫 프레임 대조, 밝은 배경 8배 외곽선 대조를 검토했다.
이 GREEN은 오프라인 후보 아트 씰이다. 승인 전 런타임 승격과 Godot 실행·재임포트는 하지 않았다.
원본 5장과 이전 원화·마스터·비교 자료는 보존했다.

## 재현

이 폴더에서 Python 3 + Pillow + NumPy로 실행한다.

```powershell
py -3 build_rev4.py
py -3 seal_rev4.py --preflight
py -3 seal_rev4.py
py -3 seal_rev4.py --negative-suite
py -3 audit_rev4.py
git diff --check
```

현재 진입점은 위 rev4 도구다. 이전 `build_candidates.py` / `audit_rev3.py`는 rev3 재현용으로 남겨 두었으며
현재 후보 위에 실행하지 않는다. 기존 `qa/seal_report.json`, `qa/*rev3*`의 과거 판정은
rev3 커밋의 기록이고, 현재 판정은 `qa/rev4_*`를 따른다.
