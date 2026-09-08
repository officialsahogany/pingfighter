# 배치 V2 — stage6 테트리서 레이저·크리스탈 실드 (Claude 레인)

조사 원문: `docs/vfx_shader_audit_20260908_report.md` F3.

## 배경 (근거)

stage6은 fx_host 0개, 전용 셰이더 0개입니다. 보스 필살기 연출이 이렇습니다.

`scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd:83-87`

```
"charging":
    canvas.draw_line(origin, target, Color(1.0, 0.4, 0.2, ...), 1.0 + 3.0 * progress, true)
"firing":
    canvas.draw_line(origin, target, Color(1.0, 0.5, 0.2, 0.6 * fade), 14.0, true)
    canvas.draw_line(origin, target, Color(1.0, 0.95, 0.7, 0.9 * fade), 5.0, true)
```

크리스탈 실드 블록은 같은 파일 `:362-374`에서 `draw_rect` 네 개입니다. 글로우
사각형 하나, 본체 하나, 안쪽 하이라이트 하나, 테두리 선 하나.

사용자 확정 규칙 "이펙트는 선 금지, 빛으로"의 정면 위반입니다. 절차 닫힌 둘레
스트로크는 싸구려로 읽힙니다. 채움 다겹, 광대, 빛점으로 갑니다.

## 범위

포함

1. 레이저를 재작성한다. 충전 예고, 발사, 잔광의 3단계를 각각 다른 겹으로
   만든다. 코어, 헤일로, 지면 반사, 발사점 폭발, 착탄점 산란이 서로 다른
   레이어여야 한다.
2. 크리스탈 실드를 재작성한다. 결정 굴절과 내부 반사가 보여야 한다. 사각형
   네 개가 아니다.
3. 두 채널을 위한 fx_host를 신설한다. stage6 최초의 fx_host다.
4. 기존 `draw_rect` / `draw_line` 경로는 폴백으로 남길지 제거할지 판정하고 근거를
   적는다.

제외

- 테트로미노, 가드 바, 큐브, EMP, 벽 셀, 파편. 같은 파일이지만 이번 범위 밖이다.
  손대면 리뷰 범위가 흐려진다.
- 보스 액터 렌더러. 배치 V1이 그쪽을 만진다.
- stage6 게임플레이 규칙. 판정 타이밍과 히트박스는 그대로 둔다.

## 소유자 파일

새로 만드는 것

- `godot/shaders/stage6_tetriser_beam.gdshader`
- `godot/shaders/stage6_tetriser_crystal.gdshader` (한 셰이더로 합칠 수 있으면
  합치고 근거를 적는다)
- `godot/scripts/stages/stage6/stage6_tetriser_beam_fx_host.gd`
- 크리스탈용 호스트 또는 텍스처 캐시

접촉하는 것

- `godot/scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd` (본 트리
  더티)
- `godot/scripts/core/battle_pso_prewarmer.gd` — 표 + 프리웜 함수

주의. `stage6_tetriser_playfield_renderer.gd`와
`stage6_tetriser_crystal_shield_state.gd`가 본 트리에서 더티다. 기준은 HEAD가
아니라 본 트리 워킹 사본이다. 후보 트리에 HEAD 드리프트를 오버레이해서 시작한다.

## 구현 요구

- 리디자인은 겹 단위 치환이다. 단순화가 아니다. 원본의 겹 수, 밀도, 발광을
  줄이지 않는다. 100px 크기에서의 복잡도도 검토한다.
- 절차 베이크 조각(`ImageTexture`) + `.gdshader` + `GPUParticles2D` + `Tween`
  조합을 쓴다. 베이크는 부트 스텝 선두에서 돈다.
- `_draw`, `_process`, `_physics_process`, 첫 가시 전투 프레임에서 할당하거나
  이미지를 스캔하거나 아틀라스를 자르거나 리소스를 동기 로드하지 않는다.
- 4점 텍스처 쿼드는 `draw_primitive`를 쓴다. `draw_colored_polygon`은 호출마다
  삼각분할 비용이 든다(볼록 쿼드도 예외 없음).
- `draw_polygon` UV는 정규화한다(GRT-033). 안 그러면 쿼드가 통째로 안 보인다.
- `blend_add`에 rgb×alpha를 넣으면 alpha 제곱으로 죽는다(GRT-065).
- 플레이필드는 760x750 풀 캔버스다. 레거시 파이썬 80px 인셋을 적용하지 않는다.
- 게임 좌표 오버레이는 플레이필드 크기 클리핑 호스트를 쓴다. 구조 GREEN이
  픽셀 클립을 보장하지 않는다(GRT-045).
- 물리 경로에서는 `request_battle_redraw()`를 부른다.
- 연출 랜덤은 독립 `RandomNumberGenerator`를 쓴다.
- 분리형 FX 호스트는 득점, 서브, 라운드 재시작, 리셋, 취소에서 명시적으로
  정리한다. 논리적 가시성이 false가 되는 것만으로는 부족하다.
- 루프 오디오를 붙인다면 `gameplay_loop_audio_cleanup.gd`에 정지 메서드를
  등록한다.
- 프리웜 표 편집 규칙(GRT-035 회피). 자기 키 1줄만 정렬 위치에 삽입한다.

## 검증 게이트

1. 포커스 스모크. 레이저 충전·발사·잔광 각 단계와 크리스탈 실드 생성·피격·소멸을
   덮는다.
2. 역레그 필수. 호스트를 비활성으로 두면 단언이 RED가 되는지 보인다.
3. 생명주기 씰. 득점·서브·리셋·취소 후 호스트가 남지 않는지 확인한다.
4. `godot/tools/run_headless_load_check.ps1`
5. `godot/tools/run_warning_scan.ps1 -Paths`
6. `git diff --check`
7. 실창(Vulkan) 픽셀 확인. 760x750에서 레이저 3단계와 크리스탈을 각각 캡처한다.
   구조 GREEN은 픽셀 증거가 아니다.
8. 냉간 진입 프레임 비용을 잰다. 정상 상태만 재지 않는다.

## 진행 규칙

- 격리 후보 트리에서 작업하고 본 트리를 편집하지 않는다.
- 반송이어도 후보 브랜치에 커밋한다. 워크트리를 지우기 전에 커밋한다. 이미지
  후보와 프롬프트, 스크립트도 함께 보존한다.
- 착지는 하지 않는다. 관제탑이 통합한다.
- 측정 레인 플래그가 점유 중이면 배타 측정만 미룬다.
- 커밋은 항상 백그라운드로 돌린다.
- 새 워크트리는 `.godot/imported` 캐시를 형제 트리에서 시딩한다. 빈 트리는
  폰트 preload 환경에서 RED가 난다. 트리당 Godot 프로세스는 1개다.
- 기획에 없는 서사나 대사, 세계관을 추가하지 않는다.

## 완료 보고

- 레이저 3단계, 크리스탈 실드 각각의 겹 구성표(레이어 이름과 역할).
- 실창 캡처 전후 비교.
- 냉간 진입과 정상 상태 프레임 비용.
- 폴백 경로 처분과 근거.
- 역레그 RED 출력.
- 수리·유예·차단·미검증 구분.
