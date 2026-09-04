# Feedback22 EC5 rev2 수호령 알 부화 UI 아트 보고

작업 브랜치: `codex/feedback22-ec-guardian-egg-20260904`

rev2 부모 tip: `8293f58692703e5d1a610e4bf6b18bc5fd792660`

코드 기준 HEAD: `8c47a4eee` — EC1~4는 이미 착지했으며, 이번 변경도 bitmap
후보·검토 산출물·문서에만 한정했다. `godot/assets/` 승격과 런타임 배선은 없다.

## 판정 대응

1. **독립 제목 띠**: 알과 모든 넝쿨·보석·테두리·기둥을 위로 분리했다.
   자산 원본의 UI-009 안전 창은 `(165,220,1507,390)`, 760x750 프리뷰 안전
   창은 `(112,279,648,345)`다.
2. **제목/부제 수용**: 제목 bbox `(118,282,270,309)`, 부제 bbox
   `(118,317,268,335)`가 모두 전용 띠 안에 있다. 알 배제영역
   `(328,190,432,278)`과의 교차도 모두 false다.
3. **가독성 복구**: BEFORE와 rev2 모두 grayscale luminance `>150`인 실제
   가시 글리프 bbox 높이로 비교했다. rev2는 모든 행에서 BEFORE 이상이다.
4. **밀도 유지**: 프레임은 rev1보다 `305→327px`(`+7.21%`)만 늘렸다. c01의
   410px보다는 83px(`-20.24%`) 짧으며, 증가분은 제목 띠와 콘텐츠에 사용했다.
5. **폭·ESC 정리**: 좌우 장식 배제영역 바깥에 제목·카드·버튼을 두었고,
   `ESC: 흡수` bbox `(610,503,650,515)`는 프레임 `(45,190,715,517)` 안이다.

## 글자 높이 실측표

| 요소 | BEFORE 높이 | rev2 높이 | 증감 |
| --- | ---: | ---: | ---: |
| 수호령 이름 `라호세트` | 21px | 22px | +4.76% |
| 버튼 라벨 `교체` | 21px | 22px | +4.76% |
| 버튼 라벨 `흡수` | 21px | 22px | +4.76% |
| 버튼 설명 `현재 수호령과 교체` | 13px | 14px | +7.69% |
| 버튼 설명 `수호령강화 최대 5회` | 13px | 14px | +7.69% |
| 스킬명 행 `마리보` | 12px | 13px | +8.33% |

BEFORE는 production Vulkan 캡처의 좁은 행별 crop을 측정했다. rev2는 같은
NanumSquareB 렌더 설정의 각 글리프를 분리 렌더한 뒤 동일한 luminance 임계값을
적용했다. crop, bbox, 폰트 크기와 판정값은 `qa/qa_report_rev2.json`에 기록했다.

## 실제 문자열 QA

- 일반: `라호세트 / 황사진옥 / 마리보`
- 장문: `네쿠링 / 백골궁수진 / 파루키라스`
- 공통: `새 수호령 부화`, `동행 방식을 선택하세요`, `현재 수호령과 교체`,
  `수호령강화 최대 5회`, `ESC: 흡수`

두 760x750 케이스의 모든 글자 bbox가 선언된 target rect에 들어간다. UI-007
버튼은 원본 idle PNG를 같은 `y=438`에 두었고 중앙 술과 교차하지 않는다.

## 자산·QA

- 선택 후보: `docs/art_candidates/feedback22_guardian_hatch_ui/candidate/guardian_hatch_modal_chrome_imagegen_c03_rev2.png`
- source/alpha/final: `1774x887 RGB source → 1672x815 RGBA`
- alpha bbox: `(10,10,1662,805)`; 네 모서리 alpha `0`; 가시 마젠타 `0px`
- 표준 chroma 후 남은 반투명 마젠타 6px은 재현 가능한 cleanup script로
  투명화했고 raw `_alpha.png`는 보존했다.
- UI-007 해시:
  - primary `7effd7cf4a5b2e2a55a60837c34ada451af254350aedb6120e1e1721ecb7a811`
  - secondary `46c1fc4fdf7461183f41a731377a155ed6b47d0c3fdfee280d5e965489e2a44b`

비교판:
`docs/art_candidates/feedback22_guardian_hatch_ui/qa/guardian_hatch_modal_before_vs_candidate_rev2_1520x750.png`

장문 비교판:
`docs/art_candidates/feedback22_guardian_hatch_ui/qa/guardian_hatch_modal_before_vs_candidate_rev2_long_strings_1520x750.png`

기계 판정:
`docs/art_candidates/feedback22_guardian_hatch_ui/qa/qa_report_rev2.json`

## 승인 경계

상태는 `approval_pending`, `runtime_wiring=false`다. 승인 전 현재 procedural
fallback, 입력/히트 계약, EC3/EC4 동작과 문구는 변경하지 않는다. 승인 후 별도
배선 패스에서 PNG/.import/ctex, 실측 runtime anchors, 7로케일 fit, UI-007
hover/press/focus, 표준 스모크·경고·load 및 실창 Vulkan을 검증한다.
