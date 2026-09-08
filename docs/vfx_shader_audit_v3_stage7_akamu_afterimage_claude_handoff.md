# 배치 V3 — stage7 아카무 잔상·홀로그램·초고속 (Claude 레인)

조사 원문: `docs/vfx_shader_audit_20260908_report.md` F4.

## 배경 (근거)

stage7은 fx_host 0개, 전용 셰이더 0개입니다.

`scripts/stages/stage7/stage7_akamu_playfield_renderer.gd`는 1413줄인데 드로우가
전부 절차 프리미티브입니다. `draw_rect` 17회, `draw_circle` 17회, `draw_arc`
10회, `draw_line` 8회.

파일 상단 주석이 스스로 성격을 밝힙니다.

> Stage 7 Akamu Rigo code-native playfield placeholder. Slice 1 keeps their draw
> contract cheap and texture-free; accepted art can replace individual channels
> later.

즉 임시 계약으로 설계된 것이 그대로 남아 있습니다. 문제는 대상이 분신, 홀로그램,
초고속 잔상, 대쉬 웨이크라는 점입니다. 셰이더 정석 소재를 원으로 그리고
있습니다.

플레이어 쪽에는 이미 `scripts/effects/paddle_hologram_glitch_renderer.gd`가
있습니다. 보스 홀로그램이 플레이어 홀로그램보다 못한 상태입니다.

## 범위

포함 (채널 3개로 한정)

1. 홀로그램 / 탈출 실루엣 (`_draw_hologram:1292`, `_draw_escape_silhouette`).
   글리치 스캔라인, 색분리, 붕괴가 보여야 한다.
2. 초고속 잔상과 대쉬 웨이크 (`_draw_superspeed_silhouette`,
   `_draw_superspeed_dash_wake:1176`, `_draw_afterimage`). 잔상은 시간축으로
   흐려지는 스트리크여야 한다. 반투명 원 복사가 아니다.
3. 분신 (`_draw_clone`, `_draw_golden_clone_underlay`, `_draw_clone_sprite`).
   본체와 분신이 한눈에 구분돼야 한다.

제외

- 수리검, 구름, 바람 오라, 별점, 각성 시네마틱. 같은 파일이지만 이번 범위 밖이다.
- `stage7_akamu_boss_actor_renderer.gd`. 배치 V1이 그쪽을 만진다.
- stage7 게임플레이 상태 소유자 전부. 판정과 타이밍은 그대로 둔다.
- 아카무 비트맵 시트 생성. 그건 imagegen 레인이고 이 배치는 절차 FX다.

## 소유자 파일

새로 만드는 것

- `godot/shaders/stage7_akamu_afterimage.gdshader`
- `godot/shaders/stage7_akamu_hologram_glitch.gdshader` (합칠 수 있으면 합치고
  근거를 적는다)
- `godot/scripts/stages/stage7/stage7_akamu_afterimage_fx_host.gd`

접촉하는 것

- `godot/scripts/stages/stage7/stage7_akamu_playfield_renderer.gd`
- `godot/scripts/stages/stage7/stage7_akamu_vfx_texture_cache.gd`
- `godot/scripts/core/battle_pso_prewarmer.gd` — 표 + 프리웜 함수

stage7 디렉터리는 본 트리에서 클린합니다. HEAD 기준으로 시작해도 됩니다.

## 구현 요구

- 리디자인은 겹 단위 치환이다. 단순화가 아니다. 원본의 겹 수, 밀도, 발광을
  줄이지 않는다.
- 이펙트는 선이 아니라 빛으로 만든다. 절차 닫힌 둘레 스트로크는 싸구려다.
  채움 다겹, 광대, 빛점으로 간다.
- 잔상의 시드는 셰이크 위치가 아니라 안정된 원점에서 뽑는다. 안 그러면 화면이
  흔들릴 때 잔상이 같이 튄다.
- 절차 베이크 조각 + `.gdshader` + `GPUParticles2D` + `Tween` 조합을 쓴다.
  베이크는 부트 스텝 선두에서 돈다.
- `_draw`, `_process`, `_physics_process`, 첫 가시 전투 프레임에서 할당하거나
  리소스를 동기 로드하지 않는다.
- 4점 텍스처 쿼드는 `draw_primitive`를 쓴다. `draw_colored_polygon`은 호출마다
  삼각분할 비용이 든다.
- `draw_polygon` UV는 정규화한다(GRT-033).
- `blend_add`에 rgb×alpha를 넣으면 alpha 제곱으로 죽는다(GRT-065).
- 희소 파티클에 라이브 배열 인덱스 stride를 LOD로 쓰지 않는다. 안정 ID나 안정
  연속 창을 쓴다. 잔상이 깜빡이면 그 병이다.
- 플레이필드는 760x750 풀 캔버스다. 80px 인셋을 적용하지 않는다.
- 게임 좌표 오버레이는 플레이필드 크기 클리핑 호스트를 쓴다(GRT-045).
- 물리 경로에서는 `request_battle_redraw()`를 부른다.
- 연출 랜덤은 독립 `RandomNumberGenerator`를 쓴다.
- 분리형 FX 호스트는 득점, 서브, 라운드 재시작, 리셋, 취소에서 명시적으로
  정리한다.
- 프리웜 표 편집 규칙(GRT-035 회피). 자기 키 1줄만 정렬 위치에 삽입한다.

## 검증 게이트

1. 포커스 스모크. 홀로그램 생성·붕괴, 초고속 진입·이탈, 분신 생성·소멸을 덮는다.
2. 역레그 필수. 각 채널을 비활성으로 두면 단언이 RED가 되는지 보인다.
3. 생명주기 씰. 득점·서브·리셋·취소 후 잔상과 분신이 남지 않는지 확인한다.
   초고속 도중 라운드가 끝나는 경로를 반드시 넣는다.
4. `godot/tools/run_headless_load_check.ps1`
5. `godot/tools/run_warning_scan.ps1 -Paths`
6. `git diff --check`
7. 실창(Vulkan) 픽셀 확인. 760x750에서 세 채널을 각각 캡처한다.
8. 냉간 진입 프레임 비용과 정상 상태를 둘 다 잰다. 1프레임 표본은 콜드
   아티팩트다. 최소 100프레임 창의 평균과 최대를 적는다.

## 진행 규칙

- 격리 후보 트리에서 작업하고 본 트리를 편집하지 않는다.
- 반송이어도 후보 브랜치에 커밋한다. 워크트리를 지우기 전에 커밋한다.
- 착지는 하지 않는다. 관제탑이 통합한다.
- 측정 레인 플래그가 점유 중이면 배타 측정만 미룬다.
- 커밋은 항상 백그라운드로 돌린다.
- 새 워크트리는 `.godot/imported` 캐시를 형제 트리에서 시딩한다. 트리당 Godot
  프로세스는 1개다.
- 기획에 없는 서사나 대사, 세계관을 추가하지 않는다.

## 완료 보고

- 채널 3개 각각의 겹 구성표.
- 실창 캡처 전후 비교.
- 냉간 진입과 정상 상태 프레임 비용.
- 초고속 도중 라운드 종료 시 잔여 검사 결과.
- 역레그 RED 출력.
- 수리·유예·차단·미검증 구분.
