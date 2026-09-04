# 지시문 EI-2 rev1 — 활주구슬 액체 채움이 아틀라스 고리를 덮는 결함 (Codex, 긴급)

발행: 관제탑 2026-09-05. 사용자 실플레이 보고(4K 캡처 + 확대). 격리 워크트리 신규
`codex/backlog-ei2-rev1-dash-orb-fill-20260905`. **금지**: 본 트리 편집·통합·푸시.
자기 브랜치에 커밋 후 보고. 기준은 착수 시점 최신 HEAD. 완전 체크아웃 + 임포트 캐시 씨딩.

## 증상 (사용자 보고, 관제탑 확인)

- 플레이어 활주구슬(우측 필러 하단, 빨강 2/2)과 보스 활주구슬(우측 필러 상단, 보라 1/1)
  모두 **액체 채움이 내부 유리창 안이 아니라 오브 전체 반경에 그려져** 아틀라스의
  금색 고리·발광 링 위를 평면 원판처럼 덮는다. 1/2 상태에서는 오른쪽 절반이 평면
  빨강으로 고리를 가리고 왼쪽 절반만 아틀라스가 보인다(확대 캡처 그대로).
- 오브가 **이전보다 작아 보인다**.

## 원인 (관제탑이 코드에서 확인, `81b6faad4` EI-2 착지분)

`godot/scripts/hud/pillar_dash_orb_renderer.gd`

1. `get_orb_content_radius(orb_radius, frame_texture, state_atlas_active)` 가
   `state_atlas_active` 이면 **`radius` 를 그대로 반환**한다(`:179-186`). 옛 경로는
   `radius * TEXTURED_FRAME_CONTENT_RADIUS_RATIO` 로 프레임 안쪽 창만 썼다.
   그 결과 `inner_radius = content_radius * TOKEN_INNER_RADIUS_RATIO` 가 커져
   `token_renderer.draw_tokens`(액체 채움·분할선)와 `draw_pillar_orb_glass` 가 고리 위에
   그려진다.
2. 옛 경로는 채움 **뒤에** `draw_rotating_orb_frame_texture` 로 프레임을 한 번 더 그려
   고리를 살렸지만, 아틀라스 경로는 `should_draw_legacy_frame` 이 false 라 그 단계가 없다.
   아틀라스 셀은 `body_renderer.draw` 에서 **먼저** 그려지고 그 위에 채움이 얹힌다.
3. 크기: 아틀라스 셀은 정확히 지름 `2*radius` 로 그리는데 셀 자체에 약 10% 투명 여백이
   있고(alpha bbox 217×220/240), 옛 프레임 텍스처는 `draw_rotating_orb_frame_texture` 의
   오버행으로 더 크게 그려졌다. 시각 지름이 줄었다.
4. EI-2 씰(`backlog_ei2_dash_orb_state_atlas_smoke`)은 반경 55·아틀라스 720×480·프레임 6만
   봉인하고 **채움이 고리 안에 있는지·그리기 순서는 봉인하지 않았다.** UI-009 위반
   (페인티드 크롬은 실측 내부 창 rect 가 정본이다).

## 지시

1. **아틀라스 셀의 내부 유리창 반경을 실측해 상수로 선언하라.** 셀 중심 행의 휘도/알파
   프로파일에서 금색 고리 안쪽 경계를 찾아 `STATE_ATLAS_INNER_WINDOW_RATIO`(내부 창 반경 /
   셀 반경)를 `pillar_dash_orb_body_renderer.gd` 에 두고, 승격 매니페스트
   (`docs/art_candidates/backlog_ei2_dash_orb_promotion/README.md`)에도 수치를 적어라.
   6셀(플레이어/보스 × ready/exhausted/blocked)이 같은 창인지 확인하고, 다르면 행별로.
2. `get_orb_content_radius` 는 아틀라스 활성 시 `radius * STATE_ATLAS_INNER_WINDOW_RATIO` 를
   반환한다. 채움·분할선·유리·벨 오버레이가 전부 그 창 안에 들어간다. **고리 위에
   아무것도 그리지 않는다.**
3. **그리기 순서를 옛 계약과 같게** 만들어라: 아틀라스 셀의 고리가 채움보다 위에 보여야
   한다. 아틀라스 셀은 불투명 원판이라 통째로 위에 얹을 수 없으니, 채움을 내부 창에 가두는
   2번으로 해결하고, 그래도 겹치는 픽셀이 있으면 셀을 "바닥(내부)"과 "고리" 두 레이어로
   나누는 대신 **내부 창 반경을 줄여** 해결하라. 셀을 다시 굽지 마라(승인본 SHA 고정).
4. **크기 복원**: 아틀라스 셀의 그리기 지름을 옛 프레임의 시각 지름과 맞춰라.
   `draw_rotating_orb_frame_texture` 의 오버행 배율을 읽어 같은 배율을 아틀라스 셀에 적용하고,
   셀 투명 여백 10% 를 보정한다. 필러 레이아웃의 다른 오브(게이지 오브)와 시각 지름이
   같아야 한다 — 착지 전 캡처와 픽셀로 대조하라. 반경 상수 55 는 바꾸지 마라.
5. 플레이어·보스 **양쪽** 모두 고친다(같은 함수지만 컨텍스트가 다르다). 1/2 부분 채움,
   0/2 소진, 대쉬 차단(blocked) 상태 각각 확인.
6. **씰 보강** (`backlog_ei2_dash_orb_state_atlas_smoke`):
   - 채움/분할선/유리가 쓰는 반경 ≤ `radius * STATE_ATLAS_INNER_WINDOW_RATIO` 단언.
   - 비헤드리스 픽셀 씰: 1/2 상태에서 고리 반경 띠(내부 창 밖, 셀 alpha 안)의 픽셀이
     0/2·2/2 상태와 **동일**해야 한다(채움이 고리를 덮으면 달라진다). 플레이어·보스 각 1레그.
   - 시각 지름 단언: 아틀라스 셀의 불투명 지름이 옛 프레임 시각 지름과 ±2px.
   - 역방향: `get_orb_content_radius` 를 `radius` 반환으로 되돌리면 픽셀 씰 RED.
7. 게이트 표준 전체 + 실창 Vulkan 캡처: 플레이어 2/2·1/2·0/2, 보스 1/1·0/1, 차단 상태.
   각각 착지 전(`81b6faad4^`) 캡처와 나란히.

## 범위 밖
아틀라스 아트 재생성, 반경 55 변경, 벨/분할선 디자인 변경. 옛 프레임 텍스처(v3) 경로는
아틀라스 부재 폴백으로 그대로 둔다.

## 보고
내부 창 비율 실측표(6셀), 수정 diff 요지, 씰 라인(정/역), 캡처 6장 + before 대조.
