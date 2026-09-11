# 피드백24 D 승인 3종 배선 / 소켓 2종 실크기 선보고

이 문서는 `cb45a9e68` 시점 이력이다. 소켓 승인 후 배선·버튼 반송 수정은
[rev1/REPORT.md](rev1/REPORT.md)를 참조한다.

2026-09-11. 브랜치 `codex/fb24-d-ui-chrome-20260911`, 후보 부모
`101aebba0e554c167687009bc1415822b309a2c6`, 최초 기준선
`ed6d56923ef14b10ce2b26196c000889fa803a12`.
격리 트리 `C:/codex_gate_trees/fb24_d_ui_chrome_20260911`에서만 작업했다.
본 트리 편집·통합·푸시·헤드리스 import 없음. 이 문서를 포함한 후속 커밋이 배선 tip이다.

## 소켓 선보고 및 승인 경계

- [실크기 2/6](wiring_captures/sockets_aligned_2_of_6.png),
  [실크기 0/6](wiring_captures/sockets_aligned_0_of_6.png): 2020×1246 Vulkan.
- D1: 원본 `[188,188,1066,1066]`을 잘라 안쪽 링과 코너만 보존.
  85×85 셀에서 빈 링과 아이콘 채운 링을 비교했다. 하단 발판은 제거했다.
- D3: 좌우 날개를 마스크로 제거하고 링·작은 상하 장식·하단 명판을 보존.
  실제 레이아웃 소유자의 6칸 `96×119.04`, 피치 130px을 사용했다.
  아이콘 지름은 기존 계산 그대로이며 새 링 중앙으로 옮기는 배치 제안이다.
- 두 소켓의 정리본과 manifest는 준비되어 있지만 `capture_review_pending`이다.
  `runtime_perk_hud_strip_renderer.gd` 및 보상 슬롯에는 **아직 배선하지 않았다**.
  지시문의 “실제 셀 크기 캡처를 먼저 보고하고 배선 확정”에 따라 선보고했다.
  기존 슬롯 형태·아이콘은 승인될 때까지 유지한다.

## 승인 3종 배선

| 항목 | 런타임 변경 | 보존한 경계 |
|---|---|---|
| D1 트레이 | 공통 `boss_skill_card_tray_drawer.gd`, 9개 렌더러 호출, 카드 스택에서 높이 파생, 고정 상하 캡과 중앙 레일 분리 | Stage 2 제외, Stage 8 빈 카드 유지, 회피 계산에 장식 외곽 포함 |
| D2 확인 패널 | 템플릿 StyleBoxTexture + 5열×3행 분할 어댑터, 고정 코너/중앙 장식, VBox 중앙 정렬, 내용 최소 크기에 맞춘 PanelContainer | 기존 문구·입력 소유자, primary/secondary 6종 텍스처와 focus=hover |
| D3 강화 패널 | 상태 패널에 고정 좌우 명판 + 중앙 신축, 측정 title/info 앵커, 계속하기 통일 버튼 | 제목 상위 위치 함수, 슬롯 히트 rect, 승인 모달·화살표·체크 위치 유지 |

리소스는 기존 prewarm 경로에서 준비한다. D3 전통 보상 진입의 prewarm에도 패널과
통일 버튼을 넣어 첫 draw에서 procedural fallback으로 남는 문제를 막았다.
draw/process에서 이미지 스캔·슬라이싱·파일 로드 없음.

정리본 5개와 각 `_manifest.json`은 `godot/assets/ui/hud/fb24_d/`에 있다.
원본 PNG는 수정하지 않았다. 공통 alpha>=240 → 255, alpha<32 제거,
최대 연결 성분 보존, 투명 RGB 0 및 bbox 바깥 8px 여백을 적용했다.
재현 스크립트는 `prepare_approved_assets.py`, 측정은 `asset_measurements.json`이다.
소스 좌표·분할 구간·원본/정리본 SHA256은 각 manifest에 기록했다.

## 실행 증거

| 검사 | 결과 |
|---|---|
| 엄격 PNG 검사 | `PASS=5 FAIL=0`, exit 0 |
| 최종 Vulkan owner-path 검사 | `FB24_D_CHROME PASS=131 FAIL=0`, wrapper/engine exit 0 |
| focused smoke 2개 | `PASS=2 FAIL=0 TOTAL=2`, wrapper exit 0 |
| 접촉 .gd 경고 검사 | 본 변경 18경로 + 추가 수정 테스트/소켓 도구 각각 PASS, exit 0 |
| headless load | `Godot headless load check passed`, exit 0; import 명령 사용 안 함 |
| 네이티브 에디터 재import | `UID_IMPORT_SEED_OK exit=0 serious_errors=0 priority=BelowNormal` |
| import 실체 | 5개 source MD5와 캐시 md5 일치, ctex 실체 SHA256 기록 |
| 정/역 | 트레이 고정 높이 사본 RED, VBox 상단 정렬 복귀 RED, 버튼 경로 오타 사본 procedural_fallback RED |

7개 지원 로케일에서 두 대화상자 중심 편차 최댓값은 0.5px(기준 6px)이다.
게임패드 방향 입력은 실제 run-controls 입력 경로로 소비되고 primary로 포커스가 이동한다.
D1 정적/고주사율 LOD 및 좁은 해상도와 확장 트레이의 firearm 회피를 검사했다.
기존 카드 스모크의 예전 함수명 전용 소스 검사는 새 공통 tray 함수로 갱신했다.
기존 실제 Stage 6 충돌·이동·무관 패널 역검사는 유지하고 통과했다.

초기 에디터 전체 스캔은 기존 테스트 3개의 파싱 오류 10줄로 wrapper exit 1이었다
(`ember_run_life_rules`, `lingpet_mokrin_transform_registration`, `smasher_void_phantom`).
해당 소스는 이번 diff에 없으며 전체 nightly 통과를 주장하지 않는다.
후속 네이티브 재import는 exit 0. Vulkan 중 일부 수호령 텍스처 prewarm 지연 경고가
있어 성능/독점 레인 증거로 사용하지 않는다. 사용자의 게임·에디터 프로세스는 건드리지 않았다.

Harness 전체 검사는 mirror 생성 후에도 기존 storage lifecycle owner 부재
(`tools/remove_completed_agent_worktree.ps1`, HEAD에도 없음) 및 연결 정책 2건으로 exit 1이다.
범위 밖 파일을 임의 복구하지 않았다. CI/pre-push 새 smoke 등록은 동일하게 추가했다.
최종 immutable tree inventory 및 LFS 검증 결과는 `verification.json`을 참조한다.

## 캡처 목록과 한계

- D1: `d1_before_0/1`, `d1_after_0/1` = 3/5장;
  `d1_after_2/3` = static/high-refresh; `d1_after_4` = 1456×1086.
  실제 Stage 3 카드 draw 소유자를 사용한 단색 배경 fixture이다.
  전체 전투 장면 및 소켓 배선 후 무공 0/1/2칸 결합 캡처는 아직 아니다.
- D2: `d2_QuitConfirmOverlay_ko`, `d2_NewJourneyConfirmOverlay_ko`,
  `d2_new_journey_ru`, `d2_gamepad_focus`. 실제 템플릿과 복제 소유자를 사용하며
  메뉴 배경을 제외한 창 fixture다. 종료 460×220, 새 여정 800×220.
- D3: `d3_before_2_of_6`, `d3_after_2_of_6`, `d3_after_0_of_6`,
  `d3_continue_hover`. 실제 RewardState 진입과 전체 보상 draw 경로를 사용한다.
  소켓 미배선 상태이므로 기존 사각 슬롯이 보이는 것이 의도된 현재 상태다.

모든 PNG는 [wiring_captures](wiring_captures/)에 보존했다. before는 부모 커밋의
소유자 소스를 task-local ignored fixture로 읽었다. 운영 게임 수동 playthrough,
전체 스테이지별 시각 승인, nightly 및 성능 검사는 수행하지 않았다.

대용량 cache receipt는 추적에서 제거하고
`D:/codex_tmp/fb24_d_evidence_20260911/cache_seed_receipt.json`에 보존했다.
명령 로그·초기 실패 로그도 같은 외부 폴더에 있다. 에디터가 만든 범위 밖 UID/import
산출물은 커밋에서 제외하고, 변경된 기존 UID 2개는 원래 값으로 되돌렸다.
