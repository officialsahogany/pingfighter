# D1 rev6 — 실로드아웃 진단 및 정적 키 경계

후보 기준은 rev5 `b56a7b58b74135661356cd041b218327599c0f5e`다.
브랜치는 `codex/d1-pillar-retained-rev3-20260912`, 작업 트리는
`E:/codex_tmp/bosspong_d1_pillar_20260912`다. 본 트리를 편집하거나 착지하지 않았다.

**시간 목표 미달. 기본값은 OFF이며 `PILLAR_HUD_RETAINED_ENABLE=1`이 필요하다.
rev7 기본 활성화 후보를 만들지 않는다.** 기능/픽셀 통과와 성능 수락을 구분한다.

## 변경과 계수 해석

- 보스 카드의 정렬 순번을 레이어 정체성으로 사용하던 것을 스킬 ID로 고정했다.
  수호령 1레이어/보스 2레이어가 순서를 바꿀 때 콜백과 키 스키마가 뒤섞이지 않는다.
  실제 순서는 CanvasItem draw index로 갱신한다. 여러 스테이지를 거치며 풀을
  소진하지 않도록 완전히 숨겨진 카드만 재사용한다.
- 9개 스테이지/보스 HUD renderer의 카드 좌표를 로컬 좌표로 바꿨다.
  큐 이동은 Node2D 위치만 바꾸며 정적 크롬 키의 `rect`를 뒤집지 않는다.
- 게이지 프레임 회전은 CanvasItem transform으로 옮겼다. 고정 옥 장식은 별도
  레이어이며 프레임 뒤/flash 앞 순서를 유지한다. 변환은
  `draw.pillar.retained.transform.gauge.frame`으로 계수한다.
- 게이지 숫자·대시 개수·상단 HP는 이미 분리된 숫자/HP 레이어에서만 갱신한다.
  이를 동적 readout으로 분류해 `static_redraw_frames`에서 제외한다.
  해당 레이어의 `key_changed`와 `rebuild`는 계속 공개한다. 숫자 변화 비용을
  없앴다고 주장하지 않는다.
- 실제 명령이 없는 액티브 상태/획득 비행, 대시 HALF/blocked 레이어 제출을
  생략한다. 액티브 상태 레이어에는 사용하지 않는 아이템 dictionary를 복사하지
  않는다. 통화 레이아웃은 크기·금액·배치·font 키가 같을 때 결과를 재사용한다.
- 서로 다른 타입으로 바뀐 키 필드의 diff가 bool/Object 연산 오류를 내지 않게 했다.
  중첩 top-mini submit 구간은 한 번만 합산한다. 이는 계측 중복 수정이며 CPU
  최적화 효과로 간주하지 않는다. `submit.producer`는 여전히 전체 producer
  구간에서 key/snapshot/layer/canvas/diagnostics 시간을 뺀 값이다.

`pillar_scene` 안에도 submit 일부가 포함된다. 요청한 보수적인
`pillar_scene + retained.total + submit` 합을 그대로 판정에 사용한다.
희소 필드 라벨의 n을 redraw 비율 분모로 쓰지 않는다. 같은 프레임의 0/1
`static_redraw_frames`와 일치하는 샘플 수를 사용한다.

## 하네스 조건과 수락 범위

원본 로그, receipts, 캡처, 모든 실패 레그는
`E:/codex_tmp/d1_rev6_evidence_20260912`에 보관한다.

- S1 포도대장, smasher/viper, 캐릭터별 120초 측정 구간.
  실제 main.tscn, 기존 M7 입력 드라이버, 자연 공/전투 경로를 사용한다.
  서브/점수판/모달 프레임은 기록한 뒤 전투 집계에서 제외한다.
  표의 전투 시간은 그 120초 중 유효 프레임 시간이며 120초 연속 전투가 아니다.
- run12 기록에서 Orosha 수호령을 복원하고 production grant/activate를 거친다.
  `megingjord`, `hermes_shoes`, `sacred_laurel`을 장착하고 액티브 3개를 지급한다.
  전체 과거 인벤토리를 동일 복제한 것은 아니다. `loadout.json`에 출처와
  원본 row hash를 보관한다. 종료 시에도 수호령·신화 장착을 재확인한다.
- 연속 관찰을 위한 명시적 fixture: 수호령 vitality +200 및 기존 F의 점수
  rearm을 durable checkpoint가 해제된 서브 대기에서만 적용한다. 공 위치나
  전투 이동을 직접 바꾸지 않는다. 수호령 실제 호출은 BattlePerf content로 검증한다.
- Forward+, Vulkan, 실제 2020×1246 창, VSync OFF, 72 FPS/physics.
  저장 경로는 레그별 APPDATA다. 실행 파일/래퍼는 BelowNormal, 로그는 고유 경로다.
- 다른 실판/에디터가 활성 상태여서 모두 `-DiagnosticDuringPlay`로 실행했다.
  `performance_admitted=false`이며 독점 실판 성능 수락으로 사용하지 않는다.
  새 하네스의 기본 독점 모드는 companion 0과 외부 I/O 검사를 요구한다.
  외부 LANE_BUSY.flag는 제거하지 않는다.

분석기는 샘플이 정확히 한 번 있는 연속 전투 프레임만 집계한다. 실제
BattlePerf window ID와 연결하고 전체 창/부분 창/제외 프레임을 모두 남긴다.
순수 전투 창별 상한도 따로 평가한다. 전투 일부만 있는 창의 필드 계수를
순수 전투 원인 계수에 섞지 않는다.

## 최종 결과

`final_smasher02`와 `final_viper02` 모두 wrapper/engine exit 0, classified error 0,
시작/종료 장착 확인 및 순수 전투 창 수호령 호출 검증을 통과했다.
수집 중 runtime source hash 변경도 0건이다.

| 캐릭터 | 유효 전투 프레임 / 시간 | static redraw | producer 평균 | 요청 합산 평균 / 최대 |
|---|---:|---:|---:|---:|
| smasher | 5,786 / 104.537초 | 1.555% | 0.701ms | 2.735 / 9.230ms |
| viper | 5,196 / 81.790초 | 1.193% | 0.709ms | 2.492 / 6.359ms |

smasher의 평균 세 항은 pillar_scene 1.420 + retained.total 0.530 + submit
0.785ms다. 순수 전투 36창에서 최악의 창 평균은 producer 0.898ms,
합산 3.631ms이며, 정적 redraw 최악 창은 4.762%다. 시간 목표는 미달이다.
viper의 평균은 1.409 + 0.287 + 0.796ms다. 순수 전투 9창의 최악 창 평균은
producer 0.878ms, 합산 3.081ms, 정적 redraw 1.905%다. 다른 창도 삭제하지
않고 부분/혼합 창으로 보존했다. 두 캐릭터의 유효 전투 inline_frames는 모두 0이다.
따라서 이 하네스에서는 높은 인라인 비율이 시간 목표 미달의 원인이 아니다.

그 36창의 3,794프레임에서 CanvasItem API 5.069μs, snapshot 13.676μs,
key_compare 37.098μs, layer_update 30.468μs, diagnostics 0.315μs,
clear 0μs였다. submit/queue_redraw 각 44,033회(프레임당 11.606회),
reuse 121,046회(31.905회), clear 0회다. 남은 약 0.7ms를 CanvasItem
clear 비용으로 설명할 수 없다. producer 준비 비용이 여전히 지배적이다.

초기 viper 진단의 원인 계수에서 보스 카드 rect 변경 83/60/50회와 게이지
frame_spin_angle 75회가 관찰됐다. 최종 smasher의 순수 전투 창에서는 두
원인이 모두 0회다. 남은 주요 정적 키는 top-mini gold 43회 및 보스 ready/
active/marker 상태 전환이다. gauge_value 5회는 얇은 readout 레이어에만
남고 `rebuild.gauge.value`로 계속 계수된다. 서로 다른 무효/유효 레그의 시간
차이를 통제된 개선율로 주장하지 않는다.

viper 순수 전투 창에서도 rect/frame-spin 키 변경 0회이며, gold 7회와 보스
marker/ready/active 전환이 남았다. 수호령 관찰 1,302회 모두 소환/표시 중이고
다른 수호령 호출은 0회였다. 정적 redraw 기준은 두 하네스 관찰에서 통과했지만,
producer ≤0.2ms와 요청 합산 ≤1.0ms는 둘 다 실패했다. 독점 성능 수락도
아직 없으므로 rev6는 미수락 후보이며 기본 OFF를 유지한다.

재현 명령(격리 Godot 디렉터리에서 실행):

```powershell
./tools/run_d1_pillar_live_probe.ps1 -Character smasher -Seconds 120 `
  -OutputRoot E:/codex_tmp/d1_rev6_NEW_smasher `
  -LoadoutPath E:/codex_tmp/d1_rev6_evidence_20260912/loadout.json -DiagnosticDuringPlay
py tools/analyze_d1_pillar_live.py E:/codex_tmp/d1_rev6_NEW_smasher
```

viper는 Character와 고유 OutputRoot를 바꾼다. 독점 측정은
DiagnosticDuringPlay를 생략하며, 기존 출력 경로를 재사용하지 않는다.

## 기능 검증

- `smoke01.txt`: 핵심 retained/reverse 및 boss gauge cover, PASS 2 / FAIL 0,
  wrapper exit 0. `smoke02.txt`: 관련 기존 HUD 소비자 PASS 13 / FAIL 0, exit 0.
- `warning02.txt`: 변경 GDScript 24개 경고 0, exit 0.
  최종 하네스 추가 변경은 `warning03.txt` 1개 경고 0, exit 0.
- `load01.txt`: graceful headless shutdown 및 wrapper exit 0.
- `visual02`: Vulkan wrapper/engine exit 0. 기존 4상태·값 변화 끝점·툴팁·
  오버레이·Stage4 gauge helper 6종 픽셀 차이 0.
  회전 프레임/옥 장식 포함 N=60 정적 크롬 생성·draw 0.
  N=60 이동/순서 교환하는 겹친 포도대장 카드도 정적 생성 0, 픽셀 차이 0.
- `foreground01`: 보상/강화/정보창/지도/점수판 첫 렌더 픽셀 차이 0,
  wrapper/engine exit 0. `static_reverse01`: 강제 매 프레임 invalidation으로
  정적 생성/draw 씰 2건만 의도한 RED, wrapper/engine exit 1.
  `foreground_reverse01`도 정책을 끄면 같은 5화면이 모두 의도한 RED,
  wrapper/engine exit 1이다.
- 사용자 지정 baseline RED 4건, 본 트리 active-item tooltip/hover WIP는 손대지
  않았다. draw_slots 지역 변수와 기존 WIP 호출 위치 주석도 유지한다.
  HUD 43종 전체/CI/pre-push/nightly 완료를 주장하지 않는다.

초기 before/after 레그의 cache-missing 및 키 diff 오류, 첫 visual의 구식
frame-spin 계수 씰 실패도 원본 그대로 남겼다. import를 실행하지 않고 소스 hash와
.import 설정이 일치하는 기존 캐시만 격리 트리에 복사했다.
