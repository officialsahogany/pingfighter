# PW9 Stage 5 — 홍련 및 공통 경로 후보

## 상태와 범위

- 상태: **review_pending / 부분 구현**. 스테이지 5 세 변형 전체 완료가 아니다.
- 기준: `03d3ff86069aed7ea6f3a85ed6c412b57f3e985d`.
- 트리: `C:/codex_gate_trees/d0_render_timing_20260912`.
- 브랜치: `codex/stage5-wide-20260916`. 착지와 푸시는 관제탑 소관.
- 단홍·묵현 및 `stage5_boss_state.gd`는 이 기준 커밋의 Git tree에 없다.
  본 트리의 `stage5_danhong_*`, `stage5_mukhyeon_*`, `stage5_boss_state.gd`는
  미추적 WIP임을 읽기 전용으로 확인했다. 이 후보에 편입하지 않았다.
  두 변형의 기믹·가드율·캡처 수용은 선행 구현 편입 후 남아 있다.
- 본 트리 편집·통합·푸시 없음. 자산 변경 없음. 스파스 S 7504 유지.
  기존 ` M godot/assets/**`는 손대지 않고 스테이징/커밋에서 제외한다.

## 구현 및 생산 경로

1. `battle_effects_update_controller` → `stage5_hongryun_state.update` →
   `_update_fireball_projectiles`: 760+100 밖의 홍련탄이 확장 전장 내부에서도
   삭제되던 생존 범위를 현재 컨텍스트 폭+100으로 변경했다.
2. 같은 effects 경로의 `stage5_hongryun_fire_machine_event`: 단일/격노 2개
   표적을 기존 50/350/410/710 위치의 폭 분수로 늘린다. 와이드 바닥 화염은
   실제 플레이어 열(688)을 사용한다. 화염 영역 80×32, 반경·넉백·난수 호출
   개수는 유지한다.
3. `battle_draw_actor_stage_context` → `stage5_hongryun_actor_renderer` →
   playfield renderer → charge/trail/burst host: 정책 크기·오프셋·스케일로
   클립 rect를 전달한다. 새 공통 부모 `stage5_inferno_playfield_clip.gd`는
   Control 경계 및 세 레이어의 fragment clip을 적용하고 GRT-046의
   canvas→framebuffer 변환을 수행한다. 차징 X 제한도 게임 단위에서 계산한다.
   지연 add_child 전후에 파티클 재질 인스턴스가 바뀌지 않도록 함께 봉인했다.
4. 배경은 공용 `wide_floor_extension.draw_in_rect`를 유지한다. 와이드에서는
   원본에 그려진 지붕·기둥·하단 틀을 제외한 바닥을 소스로 사용한다.
   base의 정규화 소스 rect는 `(0.22,0.19,0.56,0.57)`, inferno는
   `(0.20,0.14,0.60,0.70)`이다. 픽셀 생성/자산 교체는 없다.
5. 층 스크립트의 폭·중앙·열 폴백은 정책 값/현재 폭으로 연결했다.
   남은 25는 몸체 내부 중심 오프셋, 넉백, windup 시간, 진동 주파수다.
   0.25/1.25 등의 색상·가속·회전 계수도 좌표 폭 상수가 아니므로 유지한다.
6. 공유 AI의 ×1334/760 이동 배율과 속도 프로필, 로프 클램프 및 오브 반사는
   변경하지 않았다. Stage 1 가드 하네스에는 기본 동작을 유지하는 선택적
   stage 인자를 추가했다. 기존 Stage 1 가드/로프 씰도 통과했다.

## GREEN

| 검증 | 결과 |
| --- | --- |
| 홍련 wide runtime | 44 단언, wrapper exit 0 |
| 홍련 wide guard | 200랠리/고정 seed 20260915, 81.5%, timeout 0 |
| 기능 씰 | 고유 16개 통과; 목록은 evidence receipt |
| 지옥불 기존 shader 씰 | 104 단언 통과 |
| headless load | graceful shutdown terminal, wrapper exit 0 |
| touched warning scan | 19 GDScript, 경고 0, wrapper exit 0 |
| diff check | 통과 |
| CI/pre-push inventory | 아래 최종 기록 참조 |
| 홍련 Vulkan 생산 화면 | 1920×1080 / 3838×2157, 각 8장, 양쪽 wrapper exit 0 |
| clip 픽셀 | charge/trail/burst × 좌우 × 두 해상도 = 12건; ON 외부 0, OFF 외부 양수 |
| 760 RNG | 기준선과 600틱의 탄/표적/phase/난수 상태 SHA-256 동일 |
| 760 픽셀 | 바닥 및 charge/trail/burst 고정 시점 각각 변경 0픽셀 |

760 RNG trace SHA-256:
`af54c47c158f2d130576c38ccdd60450909bc422dfaf04e8342ac445b0752e3e`.
760 픽셀 비교는 시간에 따라 움직이는 파티클을 껐으며, 모바일 기기 실측은 아니다.
파티클을 포함한 실제 FX 클립은 별도의 Vulkan ON/OFF 검사에서 측정했다.
픽셀 검사는 2.0 및 `(2.0,2.000928)`의 비단위 stretch 배율을 사용했다.

### 가드율

| 변형 | 760 | 1334 | 1334 이동 배율 OFF | 비고 |
| --- | ---: | ---: | ---: | --- |
| 홍련 | 177/200 = 88.5% | 163/200 = 81.5% | 125/200 = 62.5% | 목표 84%±5pp 통과 |
| 단홍 | 미실행 | 미실행 | 미실행 | 지정 기준선에 런타임 없음 |
| 묵현 | 미실행 | 미실행 | 미실행 | 지정 기준선에 런타임 없음 |

가드율은 production AI/ball collision과 로프 클램프를 사용한 첫 접근 실험이다.
기존 하네스와 같이 HUD obstacle 반사와 보스 스킬은 분리한다. 실전 전체 승률이 아니다.

### Vulkan 기하

두 해상도 모두 폭 1334, 보스 열 49, 플레이어 열 688, HUD obstacle 13,
상단 띠와 보스 hitbox 가림 면적 0px², 정책 세로 예약 여백 0.
1334:750과 요청 해상도의 미세한 종횡비 차이는 각각 y 0.269836px,
x 0.708008px의 중앙 정렬 여백으로 기록했다.
서브/랠리/화염기관/차징/오른쪽 trail/오른쪽 burst/폭발 peak/reset을 캡처했다.
메인 씬과 생산 renderer를 사용하되 부트 이후 물리 틱을 멈추고 테스트 상태를
주입하는 재현 캡처다. 각 단계의 연속 실플레이나 성능 인과 실험은 아니다.

## 의도적 RED

1. 홍련탄 생존 범위를 다시 `FIELD_WIDTH + 100`으로 바꾸면 오른쪽 확장 영역의
   탄 유지 단언 실패. wrapper exit 1, PASS=0 FAIL=1. 인플레이스 원복 후 GREEN.
2. 화염기관 position scale을 1로 바꾸면 1334 표적 분포 단언 3건 실패.
   wrapper exit 1, PASS=0 FAIL=1. 인플레이스 원복 후 GREEN.
3. 추가 대조: 실제 Vulkan 클립 OFF에서 외부 픽셀 검출, ON은 12건 모두 0.
   가드율 이동 배율 OFF도 62.5%로 19pp 손실을 재현한다.

## 기준선·환경 RED 및 미실행

- 수정 전 `stage5_hongryun_mvp_runtime_smoke`가 전투 음악 풀 24개 단언으로
  이미 실패했다. baseline wrapper exit 1. 이번 코드에서 음악은 변경하지 않았다.
- `stage5_hongryun_visual_shell_smoke`는 S로 빠진 자산 때문에 실패했다.
  HEAD LFS hash를 대조한 8개 텍스처를 테스트 캐시에 제공하면 기능 단언은
  `stage5_hongryun_visual_shell_smoke: ok`까지 통과하지만, 종료 시 RID/resource
  누수와 access violation(-1073741819)이 남아 **wrapper RED**다.
  따라서 이 검사를 GREEN으로 계산하지 않았다. 본격적인 종료 크래시 원인 분석은 미실행.
- `verify_agent_harness.ps1`는 이 스파스 트리에 `.claude/skills`가 없어 실패했다.
  스파스 계약을 바꾸거나 skills를 실체화하지 않았다.
- 첫 묶음에 존재하지 않는 `hud_rope_boss_clamp_smoke`를 잘못 지정했다.
  올바른 `boss_rope_bounce_smoke`를 별도로 실행해 wrapper exit 0으로 대체했다.
- 전체 nightly/full warning scan, 실제 모바일 기기, 콜드 진입 성능 인과,
  단홍·묵현 runtime/캡처/가드율은 미실행이다. 기존 shader preset 경고 및
  누락 BGM 경고, Vulkan 종료 ObjectDB WARNING도 원본 로그에 남아 있다.

## 재현과 증거

작업 트리의 `godot/`에서 실행한다. 모든 Godot wrapper는 AllowDuringPlay,
BelowNormal 확인, PID/timestamp 고유 로그 및 finally 우선순위 복원을 사용한다.
원본/editor 종료, headless import, read-tree/checkout/reapply는 실행하지 않았다.

```powershell
py -X utf8 tools/prepare_stage5_wide_qa.py --baseline 03d3ff860 --donor D:/main/bosspong
./tools/run_smoke_tests.ps1 -Tests @('res://tests/stage5_wide_runtime_smoke.gd','res://tests/stage5_wide_guard_rate_smoke.gd')
./tools/run_stage5_wide_vulkan_qa.ps1
./tools/run_stage5_wide_vulkan_qa.ps1 -Script res://tests/stage5_wide_clip_pixel_smoke.gd
./tools/run_stage5_wide_vulkan_qa.ps1 -Script res://tests/stage5_wide_mobile_parity_qa.gd -Resolutions @('760x750')
```

donor는 읽기 전용이다. 복사는 `.godot/pw9_stage5/verified_sources`에만 쓰고
생산 resource cache에 원래 res:// 경로로 주입한다. LFS SHA-256 불일치면 실패한다.
미실체화 자산으로 인한 사각형 fallback 캡처는 수용하지 않는다.

- 영구 영수증: `docs/qa_evidence/stage5_wide_pw9_20260916/receipt.json`.
- 이미지/기하: `godot/.godot/pw9_stage5/captures/`.
- ON/OFF 이미지 및 기하: `godot/.godot/pw9_stage5/clip/`.
- 모바일 비교: `godot/.godot/pw9_stage5/baseline/`.
- 로그: `godot/.godot/pw9_stage5_*.log` 및 `pw9_stage5/run_<PID>_<timestamp>/`.
  캐시와 원본 캡처는 커밋하지 않으므로 관제탑이 트리 회수 전에 확보해야 한다.

최종 inventory: `tests=587 missing=5 allowed=5 new=0 stale=0 errors=0`, exit 0.
기존 allowlist 5건은 유지했으며 이번 씰 3개는 CI/pre-push 양쪽에 추가했다.
