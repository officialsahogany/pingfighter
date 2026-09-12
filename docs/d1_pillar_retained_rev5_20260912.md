# D1 rev5 — revision 원인 계수와 기본 opt-in

기준은 rev4 `611208e6e0ad688774a225314245d5080c81e3ec`,
브랜치는 `codex/d1-pillar-retained-rev3-20260912`다.
본 트리는 편집하지 않았다. 실판 전투 창
`pillar_scene + retained.total + submit <= 1.0ms`는 아직 수락하지 않는다.
`PILLAR_HUD_RETAINED_ENABLE=1`인 새 프로세스에서만 리테인드를 준비한다.
미설정/0은 즉시 경로이며 256개 필러 레이어와 미니판 호스트를 만들지 않는다.
`PILLAR_HUD_RETAINED_REVERSE=1`은 enable보다 우선해 즉시 경로를 강제한다.

## 원인과 경계

기존 `static_redraws`는 프레임 수가 아니라 여러 레이어의 실제 draw 이벤트
합이다. 따라서 이를 전체 프레임으로 나눈 19~31%만으로 키가 매 3프레임마다
바뀐다고 확정할 수 없다. 새 `static_redraw_frames`는 프레임당 0/1이며,
필드 변경·명령 재생성·실제 draw를 각각 따로 기록한다.

소스에서 확인한 불필요한 invalidation과 비용:

| 소유자 | 이전 키/동작 | rev5 |
|---|---|---|
| 스킬 크롬 | 전체 context 투영에 duration/조건 상태가 섞임 | 크롬이 읽는 12개 배치/텍스처 필드만 선택 |
| 게이지 | 유리와 회전 프레임이 같은 명령 | 배경·유리·회전 프레임·정수 값 각각 분리 |
| 대시 | 토큰·회복·부스트 등의 상태가 유리/숫자 키에도 포함 | atlas 셀, 유리, 토큰 숫자, 차단 표시의 실제 입력별 키 |
| 액티브 아이콘 | 전체 item dictionary가 정적 키 | 실제 해석된 텍스처/색상·배치·빈 슬롯 여부만 사용 |
| 상단 미니판 | HP 변경/HP 애니메이션이 전체 미니판 재생성 | 크롬 → HP 행 → 점수의 3개 순서 보존 레이어 |
| 폴백 | 진입마다 256개 clear, 복귀 시 전부 재생성 | 사용한 레이어만 즉시 hide, 불변 명령은 보관 |
| 즉시 경로 | 보스 카드/크롬에서도 retained 키·콜백 준비 | 준비를 건너뛰고 원래 draw 함수 직접 호출 |

회전·숫자·선택/ready tint는 실제 픽셀이 변하면 갱신한다. 쿨다운/충전 진행,
HP 애니메이션 등 시간 의존 부분은 해당 얇은 레이어만 갱신한다.
이 변경은 GRT-043의 상시 HUD 표시나 rev4 전면 오버레이 순서를 약화하지 않는다.
전면 phase 배열과 정책의 13쌍/4개 컷인 목록도 const로 옮겼다.

## 새 BattlePerf 라벨

모두 `draw.pillar.retained.` 접두사다. 시간은 기존 logger 형식인 μs,
계수는 단위 없는 `sum/max/n`이다.

| 라벨 | 의미 |
|---|---|
| `key_changed.<layer>.<field>` | 이전 불변 key와 달라진 필드별 횟수. Dictionary는 하위 필드까지 구분 |
| `rebuild.<layer>.initial/callback/key_changed` | 정적 명령을 새로 만든 이유 |
| `static_redraws.<layer>` | 엔진이 실제 호출한 정적 레이어 draw 수 |
| `static_redraw_frames` | 그 프레임에 정적 draw가 하나라도 있었는지 0/1 |
| `reuse_calls/submit_calls/queue_redraw_calls/visibility_calls` | 키 조회, 명령 제출, CanvasItem redraw/visibility 호출 수 |
| `clear_calls/suspend_calls` | 스냅샷 폐기와 보관 상태 hide를 구분 |
| `submit.key_compare/snapshot/layer_update/canvas/diagnostics` | 키 비교, 불변 복사, 레이어 갱신, CanvasItem 호출, 원인 계수 시간 |
| `submit.producer` | 위 5개 자식을 뺀 상위 context/key/인자 준비 등 |
| `clear/suspend/visibility` | clear/hide/외부 visibility 관찰 비용. 부모 시간과 별도 합산 금지 |

5개 submit 자식과 producer는 같은 submit 구간의 내역이다.
원래 `submit`은 UI/보스/액티브 생산자 전체를 감싼 시간이어서
`pillar_scene`에도 포함된다. rev5는 누락됐던 통화/상단 미니판 생산자도 감싼다.
사용자가 지정한 보수적인 3항 상한은 유지하며, 라벨을 옮겼다는 이유로
실판 성능 개선을 주장하지 않는다.

필드 라벨은 변경 때만 만들며 BattlePerf 비활성 시 diff 계수를 수행하지 않는다.
희소 필드 라벨의 `n`은 전체 프레임 수가 아니다. 비율 계산의 분모는 같은 창의
`inline_frames.n` 또는 `static_redraw_frames.n`을 사용한다.
정적은 기존 계수 호환상 revision 갱신 숫자/프레임도 포함한다. 실제 크롬만의
결과는 layer 라벨을 사용한다.

## 검증 증거

모든 원본은 `E:/codex_tmp/d1_rev5_evidence_20260912`에 보관한다.
캡처는 2020×1246, Vulkan Mobile, 실제 창에 표시한 production-renderer
fixture다. 실제 실판 세션의 FPS/전투 성능 수락 증거와 구분한다.

- 기본 상태 4종, 툴팁, 값 변경 endpoint, 게이지 공용 helper 6종: 픽셀 차이 0.
- 정지 N=60: 정적 명령 생성 0, 정적 draw 0, 동적 draw 1020.
- 값 변경 N=60: 스킬 크롬·게이지 배경/유리·대시 atlas/유리·액티브 패널/아이콘/
  테두리·상단 크롬 10개 검사에서 각 생성 0, draw 0.
- 같은 N=60에서 gauge value 60, frame spin 60, top-mini HP 60으로 계수했다.
  토큰 숫자·ready 상태는 실제 변경 횟수대로 계수한다. 정적 크롬과 구별된다.
- `default_off01`: 실제 no-host 즉시 경로 4종이 강제 즉시 기준과 픽셀 차이 0.
- `foreground01`: 보상/강화/정보창/지도/점수판 첫 렌더 차이 모두 0,
  wrapper/engine exit 0. `foreground_reverse01`은 같은 5종 의도한 RED,
  wrapper/engine exit 1.
- `static_reverse01`: 정적 invalidation 강제 시 N=60 생성/draw 1860,
  해당 검사 2개만 의도한 RED, wrapper/engine exit 1.

최종 정상 캡처는 `visual03`이며 wrapper/engine exit 0이다.
`smoke07.txt`: PASS 15 / FAIL 0 / TOTAL 15, wrapper exit 0.
`warning03.txt`: 변경 GDScript 33개, 경고 0, wrapper exit 0.
`load02.txt`: graceful headless shutdown, wrapper exit 0.
`git diff --check`도 통과했다. HUD 43종 전체/CI/pre-push/nightly를
실행했다고 주장하지 않는다. 최종 정상 캡처는 다른 검증 프로세스가 끝난 뒤
실행했지만 실판 성능용 companion-0 측정으로 수락하지 않는다.

## 최종 submit 비용 관찰 — 실판 수락 아님

`visual03/diagnostic_cost.json`의 OFF1 → ON1 → ON2 → OFF2를 모두 보존했다.
정지 ON 두 레그 각 120프레임의 합산 평균은 다음과 같다.

| 항목 | 평균 μs/frame |
|---|---:|
| submit 전체 | 735.142 |
| producer | 638.562 |
| key_compare | 41.479 |
| layer_update | 38.083 |
| snapshot | 10.738 |
| canvas | 6.279 |
| diagnostics | 0 |
| clear | 0 |
| retained.total | 545.417 |

이 fixture에서 submit의 약 86.9%는 상위 context/key/인자 준비 등 producer에
남아 있다. CanvasItem API 시간은 약 0.85%이며, 매 프레임 submit/queue_redraw
각 17회, reuse 35회, clear/visibility 0회다. 따라서 이 측정의 0.7ms를
CanvasItem clear 비용으로 설명할 수 없다. 값 변경 60프레임에서는 submit
990.0μs 중 producer 801.7, 원인 계수 43.5, canvas 11.3, clear 0이었다.
발생 원인 계수 자체의 비용도 숨기지 않았다.

ON1/ON2의 submit+retained.total만 각각 1.268/1.293ms다. 여기에 사용자의
pillar_scene 항을 더하는 상한은 달성하지 못한 상태이며 opt-in을 유지한다.
이 숫자는 기존 실판의 0.7ms를 분해한 값이 아니라 새 계측으로 얻은 fixture
관찰이다. 실제 프레임 성능·stage별 전투 창의 최종 판정은 새 실판 로그가 필요하다.

## 이전 실판 로그의 한계

`run13_0912_godot2026-09-12T09.12.38.log`,
`run13_0919_godot2026-09-12T09.19.34.log`, `run13_0929_godot.log`를 바이너리
혼재를 허용해 읽었다. 전체 1180개 sample 창과 제외 이유를
`live_windows.json`에 보존했다. 보조 집계는 pillar가 있으며 paddle contact
또는 boss cast가 있었던 창만 사용했다. 창 안에 전환 프레임이 섞일 수 있으므로
순수 전투 프레임이라고 부르지 않는다. 사용자의 이전 집계와 동일한 admission을
재현했다고 주장하지 않는다.

이 로그에는 필드별 원인과 CanvasItem 비용 하위 라벨이 없어, 실판의 0.7ms를
그 항목들로 역산할 수 없다. 새 라벨을 켠 실판 전투 창 측정이 다음 수락 조건이다.
현재 후보의 기능/픽셀 GREEN은 그 성능 수락을 대체하지 않는다.

초기 실패도 삭제하지 않았다: `smoke02`는 테스트가 logger의 시간 필드명을
잘못 읽은 오류, `smoke03`은 존재하지 않는 active HUD 테스트명,
`smoke04/05`는 미니판 분리/opt-in에 따른 호환 누락을 찾았다. 같은 키 직접
update, split/full 복귀, null renderer, opt-in fixture를 수리하고 재검증했다.
사용자가 지정한 기존 baseline RED 4건과 본 트리의 툴팁/hover WIP는 수정하지 않았다.
