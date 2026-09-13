# FB25 E1 rev1 QA / 관제탑 인계

상태: `review_pending`. 최종 기준 `7d0da3637806afa6cb440cb4fb7f8930fc6b6fb4`.
착수·검증 기준은 `479f9fe18b400608c7bd9c50c62e0d72e46c91ff`였고,
커밋 전 관제탑의 문서·QA 전용 커밋으로 격리 브랜치 기준을 fast-forward했다.
두 기준 간 `git diff -- godot`는 비어 있어 동일 런타임의 검증을 재사용했다.
브랜치 `claude/fb25-e1-rev1-flight-scale-20260913`, 재사용 트리
`C:/codex_gate_trees/fb25_e3_fx_20260913`. 착지·통합·푸시는 관제탑 소유다.

## 구현 범위

런타임 수정은 `godot/scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd` 한 파일이다.
나머지는 기존 E1 씰, E1 QA 도구, 이 QA 증거다. B 파일, 드로어, 공유 모델,
아키텍처/원장, 본 트리는 편집하지 않았다. 캐시 추가 복사와 헤드리스 import도 없다.

- 비행 스케일은 `1.5 × (1.2 → 1.6 → 0.9)`다. 베지어 진행도 0 / 0.85 / 1에서
  실제 배율 1.8 / 2.4 / 1.35를 갖고 마지막 15%에서 슬롯으로 수축한다.
  기존 B 도착 에지가 비행체를 닫고 헤일로를 시작한다. 확대에 맞춰 베지어
  제어점의 상단 여백도 늘렸다.
- 청백 꼬리는 30 → 60 Hz, 풀 192 → 384, 수명 0.30 → 0.42초다.
  LOD는 방출률 절반이며 지연 프레임의 누적 방출은 1/30초로 제한한다.
- LEAD 0.30초 동안 배지 아래 기존 halo 조각 한 개가 팽창·소거된다.
  기존 텍스처/재질을 공유하고 부트 프리웜에서 Sprite2D 한 개만 추가한다.
- active count 0 모델은 빈 targets/arrival_times를 인덱싱하지 않는다.
  배지 리프트와 배지 중심 접선 방향 스파크만 0.5초 재생한 뒤 모든 겹을 숨긴다.
  모델의 active와 requested/clamped는 수정하지 않는다. 만석 모델 종료·스킵·clear,
  기존 비행 종료·스킵·씬 suspend·드로어 소멸 정리를 씰로 확인했다.

생산 경로는 기존 `battle_scene_drawer.draw → 후행 상단 띠 패스 →
_sync_floor_ember_charge_fx → host.sync`를 유지한다. 부트 6단계의 기존
오프스크린 ADD 프리웜과 독립 표시 RNG를 재사용한다.

## 검증

모든 Godot 검증은 저장소 래퍼의 `-AllowDuringPlay`, 고유 엔진 로그,
BelowNormal 우선순위 및 finally 복구 경로로 수행했다.

| 검증 | 터미널 결과 | 래퍼 exit |
| --- | --- | --- |
| E1 | `FB25_E1_CHECKS checks=102 failures=[]`, `fb25_e1_floor_ember_charge_fx_smoke: ok` | 0 |
| B | `FB25_B_CHECKS checks=57 failures=[]`, `fb25_b_floor_ember_charge_smoke: ok` | 0 |
| F2 | `ember_top_bar_noncombat_surfaces_smoke: ok failures=0` | 0 |
| 집중 묶음 | `Smoke summary: PASS=3 FAIL=0 TOTAL=3` | 0 |
| 역방향 arrival / boundary / scale | 각 `fb25_e1_floor_ember_charge_fx_smoke: FAILED`, `Smoke summary: PASS=0 FAIL=1 TOTAL=1` | 각 1, 의도 RED |
| 역방향 총괄 | `3 intentional REDs; production hashes unchanged.` | 0 |
| touched .gd 3개 경고 검사 | `Godot warning scan passed with no GDScript warnings.` | 0 |
| headless load | graceful shutdown marker + `Godot headless load check passed.` | 0 |
| Vulkan | `fb25_e1_floor_ember_visual_qa: ok captures=4 failures=[]` | 0 |
| bbox/픽셀 비교 | `FB25_E1_REV1_CAPTURE_COMPARE ok` | 0 |
| diff check | 공백 오류 없음 | 0 |

크기 상수 1.0 사본은 곡선의 3점뿐 아니라 실제 Sprite2D 크기 소비 단언 3점에서도
실패한다. 모든 역방향은 `.godot` 안 사본에만 결함을 넣고 생산 소스 해시를 대조했다.
새 출발 시각 단언은 PackedFloat32 arrival_times의 실제 출발값을 사용한다.

집중 fixture에는 기존 `[Stage1BossSkillHud] prewarmed module unavailable during draw`
경고가 있다. untouched F2 fixture에도 같은 경고가 있고, touched GDScript 경고와
headless load에는 오류가 없다. full warning scan, nightly 전체, 전체 boot smoke,
실사용 세이브를 이용한 자동 만석 진입은 이번 검증 범위가 아니다.

## 실제 픽셀

원본 Vulkan framebuffer는 2020×1246이며 아래 PNG는 저장소용 50% 사본이다.
원본 경로는 after/capture_receipts.json의 raw_path에 기록했다.
기준선 원본은 `godot/.godot/fb25_e1_visual_47108_20260913123323124/`에 보존했다.

- [이전 비행](before/2020x1246_charge_middle.png) / [rev1 비행](after/2020x1246_charge_middle.png)
- [출발 글로우](after/2020x1246_charge_lift.png) / [만석](after/2020x1246_charge_full.png)
- [종료](after/2020x1246_charge_end.png)

동일 모델 시각 0.78초, 동일 origin/targets, 동일 애니메이션 프레임에서 비교했다.

| 비행체 | sprite bbox 폭 | 배율 | 청색 픽셀 폭 | 배율 |
| --- | --- | --- | --- | --- |
| FlyingEmber1 | 25 → 56 px | 2.24 | 20 → 43 px | 2.15 |
| FlyingEmber2 | 29 → 50 px | 1.724 | 18 → 30 px | 1.667 |

두 측정 모두 요구치 1.4배 이상이다. 픽셀 마스크는 실제 원본 캡처의 sprite bbox 안
`B > 100, B-R > 35, B-G > 5`다. 비행체 1은 상단 슬롯/헤일로와 겹치므로
분리된 배경 위의 비행체 2가 더 엄격한 픽셀 비교다. 수치는 width_comparison.json과
`godot/tools/verify_fb25_e1_rev1_capture.py`로 재현한다.

만석 캡처는 실제 B preview/grant 경계와 드로어를 실행한 다음 B rev2의
`active=true, count=0, requested=3, clamped=true, 빈 배열` 계약을 QA에서 공급했다.
기준선 B는 만석 세그먼트를 아직 열지 않는다. 따라서 이것은 E1의 생산 드로어 소비
검증이며 B rev2의 자동 재생·줄 발광 검증이 아니다. B rev2 착지 이후 통합 확인은
관제탑 소유다. B의 시계/지급/표시 홀드는 이 후보에서 변경하지 않았다.
