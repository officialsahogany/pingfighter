# 등정 종료 대시보드 rev3 후보

- 기준선: `7772d9f779e0ca56bd27624c276caeffb3406910` (`31d53bbf4` 이후 작업 시작 시 최신 HEAD).
- 브랜치: `codex/tower-settlement-dashboard-rev3-20260912`.
- 격리 트리: `E:/codex_tmp/tower_settlement_dashboard_v2_20260912`. 본 트리 편집·통합·푸시 없음. 착지는 관제탑.

| 항목 | 변경값 |
| --- | --- |
| Q1 기록 값 | 실제 캐시 26px, 값 rect 높이 37px |
| 기록 보조줄 / 아이콘 시작 | 셀 상대 y=64 / y=84 |
| 하단 두 셀 높이 | 170px |
| Q2 훈장 | 7개 로케일 `medal_badge`, 12px, 텍스트 폭+20px 붓 배지 |
| 도감 신규 등록 | 셀 내부 하단 12px 한 줄; 아이콘 두 행은 하단 4px로 부족하여 생략 |
| Q3 툴팁 | 12px 알파 페이드, `f7ead0` 90%, 아래 금선 1px, 먹색 글자 14px |
| Q4 아이콘 | 한 행은 남은 영역 중앙, 두 행은 상단 정렬; `build_layout` 단일 소유 |

26px 글꼴의 엔진 실측 높이는 CJK 37px, 나머지 로케일 36px이다. 인수안의 34px rect는 캐시가 23/24px로 축소되어, 높이를 37px로 조정하고 보조줄·아이콘·셀 높이를 함께 확장했다. 데이터·입력 계약은 유지한다.

검증: 집중 스모크 3/3 (렌더러 3,994 checks), 수정 4개 GDScript 경고 검사, headless 로드, 760×750 Vulkan 캡처 10장 모두 종료 0. 캐시 글꼴을 18px로 훼손한 역검증은 Q1 단언으로 종료 1, 정상 재실행은 종료 0. `git diff --check` 통과. 기존 `smasher_void_phantom_writhe` 미등록 preset 경고는 별도이며, 전체 nightly·성능 검증은 실행하지 않았다.

캡처: `godot/.godot/codex_captures/tower_ascent_phase_d/rev3_after01/`의 `04_defeat_settlement.png`, `06_true_ending_settlement.png`, `07_zero_settlement.png`, `09_record_hover.png`를 직접 확인했다. 같은 폴더 JSON에 글꼴 크기·도감 생략 여부·PNG 해시를 기록했다. 게이트 로그는 `godot/.godot/dashboard_rev3_evidence/`에 보존한다.
