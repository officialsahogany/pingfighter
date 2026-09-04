# Feedback22 EC5 rev1 수호령 알 부화 UI 아트 보고

작업 브랜치: `codex/feedback22-ec-guardian-egg-20260904`

rev1 부모 tip: `16c3b5b6b8482fb3891353ca2be7f187521e7360`

코드 기준 HEAD: `8c47a4eee` — EC1~4는 이미 착지했으므로 이 rev1은 bitmap
후보·검토 산출물·문서만 변경한다. `godot/assets/` 승격과 런타임 배선은 없다.

## 판정 대응

1. **제목/장식 분리**: `새 수호령 부화`와 실제 subtitle을 알 문장 아래의
   왼쪽 UI-009 암부 창에 배치했다. 제목 bbox `(112,274,247,298)`와 알 장식
   배제영역 `(340,205,421,299)`은 겹치지 않는다.
2. **버튼 정착**: UI-007 원본 primary/secondary를 `232x63`, 동일 `y=436`에
   대칭 배치했다. 중앙 술 배제영역 `(335,433,425,510)`과 두 버튼 rect의
   교차는 모두 0이다.
3. **누락 내용 복구**: 교체 설명 아래 실제 현재 수호령 행 `마리보`와 우하단
   `ESC: 흡수` 전용 rect를 복구했다. c01에서는 공간 부족이 아니라 preview
   작성 누락이었다. rev1은 배선 전에 두 자리를 명시적 계약으로 확보한다.
4. **하단 밀도**: 권고안 (a)를 선택했다. preview frame 높이를 `410 → 305px`
   (`25.61%` 감소)로 줄이고, 새 능력치나 신규 기능은 추가하지 않았다.

## 실제 문자열 QA

- 일반: `라호세트 / 황사진옥 / 마리보`
- 장문: `네쿠링 / 백골궁수진 / 파루키라스`
- 공통: `새 수호령 부화`, `동행 방식을 선택하세요`, `현재 수호령과 교체`,
  `수호령강화 최대 5회`, `ESC: 흡수`

두 760x750 케이스의 모든 글자 bbox가 실측 target rect 안에 들어오며, 자동 QA는
제목-알 장식, 버튼-중앙 술 충돌이 모두 false임을 확인한다.

## 자산·QA

- 선택 후보: `docs/art_candidates/feedback22_guardian_hatch_ui/candidate/guardian_hatch_modal_chrome_imagegen_c02_rev1.png`
- source/alpha/final: `1774x887 RGB source → 1676x762 RGBA`
- alpha bbox: `(10,10,1666,752)`; 네 모서리 alpha `0`; 가시 마젠타 `0px`
- 표준 chroma 후 남은 반투명 마젠타 26px은 재현 가능한 cleanup script로
  투명화했고 raw `_alpha.png`는 보존했다.
- UI-007 해시:
  - primary `7effd7cf4a5b2e2a55a60837c34ada451af254350aedb6120e1e1721ecb7a811`
  - secondary `46c1fc4fdf7461183f41a731377a155ed6b47d0c3fdfee280d5e965489e2a44b`

비교판:
`docs/art_candidates/feedback22_guardian_hatch_ui/qa/guardian_hatch_modal_before_vs_candidate_rev1_1520x750.png`

장문 비교판:
`docs/art_candidates/feedback22_guardian_hatch_ui/qa/guardian_hatch_modal_rev1_normal_vs_long_1520x750.png`

기계 판정:
`docs/art_candidates/feedback22_guardian_hatch_ui/qa/qa_report_rev1.json`

## 승인 경계

상태는 `approval_pending`, `runtime_wiring=false`다. 승인 전 현재 procedural
fallback, 입력/히트 계약, EC3/EC4 동작과 문구는 변경하지 않는다. 승인 후 별도
배선 패스에서 PNG/.import/ctex, 실측 runtime anchors, 7로케일 fit, UI-007
hover/press/focus, 표준 스모크·경고·load 및 실창 Vulkan을 검증한다.
