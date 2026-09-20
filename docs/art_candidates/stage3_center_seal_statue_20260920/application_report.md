# 3층 중앙 봉인 석상 적용 보고 (Claude 세션, 2026-09-20)

사용자 결정: 3층 가운데 원 안의 쿠로미(산리오 실루엣) 마스코트를 환격전에 맞게 재디자인한다("재디자인").
분업: 아트 디렉션·앵커·절차 오버레이·배선·검증 = Claude, 비트맵 생성·알파 QA·측정 = Codex built-in image_gen
(`codex_task.md`, `README.md`, `prompts.md`, `measurements.json`, `qa/`).

## 채택본

- `stage3_center_seal_statue_sealed_imagegen_v1.png` (봉인, A) / `stage3_center_seal_statue_awakened_imagegen_v1.png` (각성, B).
  Codex 최종 고정 캔버스 1024x1024 짝. SHA-256 앞 16자리: A `cbd8371af8252dae`, B `01cf978935a0b461`.
- 아트 판정(Claude): **부합.** 고양이 영물 봉인 석상 정체성, 겹 치환표(귀·옥 봉인패·황동 엽전 원판·주홍 코/볼·수염·목줄 방울·부적 띠, B 는 찢어진 부적·빈 호박빛 안구·꼬리 없음), 수채/과슈 큰 색면. 첫 짝(1254px)은 매듭 끈이 캔버스 위에서 잘려 Codex 가 고정 캔버스 짝으로 재생성했고, 최종 짝은 끈이 매듭으로 끝난다.
- Codex `measurements.json` 의 눈·입 y 값은 코 높이를 잡은 오측이라 채택하지 않았다. 런타임 앵커는 아래 표(Claude 그리드 판독, 소스 1024px)를 쓴다.

| 앵커 | 소스 px | 비율 상수 |
|---|---|---|
| 머리 중심 / 반지름 | (512, 507) / 230 | `STATUE_HEAD_CENTER_FRAC` (0.5, 0.495), `STATUE_HEAD_RADIUS_FRAC` 0.2246 |
| 눈 중심 (좌/우) / 크기 | (410, 476) (610, 476) / 110x52 | `STATUE_EYE_OFFSET_FRAC` (±0.0977, -0.0303), `STATUE_EYE_SIZE_FRAC` (0.107, 0.051) |
| 코 / 입 | (510, 522) / (512, 556) | `STATUE_MOUTH_OFFSET_FRAC` 0.0479 |
| 정수리 원판 중심 / 반지름 | (512, 240) / 60 | `STATUE_SEAL_DISC_OFFSET_FRAC` -0.2607, `STATUE_SEAL_DISC_RADIUS_FRAC` 0.0586 |
| 각성 꼬리 밑동 | 몸 아래 옆(공 반대편) | `STATUE_TAIL_BASE_FRAC` (0.20, 0.33) |

머리 반지름 = size 60 x 0.667 = 40 게임단위. 석상 전체는 링 중심 기준 세로 약 -75 ~ +75, 가로 -42 ~ +56 (돌 꼬리 포함)으로 반지름 120 원 안에 든다.

## 런타임

- 런타임 PNG: `godot/assets/sprites/stage3/stage3_center_seal_statue_{sealed,awakened}_imagegen_v1.png`. 채택본에서 알파 251~254 를 255 로 정규화(생성기 잔여 반투명)한 것 외 동일. 임포트 사이드카는 3층 원화와 같은 VRAM 압축·high quality·mipmaps, size_limit 1024. 에디터 포커스 재임포트로 실체화(headless --import 없음).
- `stage3_playfield_renderer.gd`: 2층 악어 엠블럼과 같은 구조. 진입 프리웜에서 베이스 2장을 로드하고, `_draw_petrified_kuromi` / `_draw_awake_kuromi` 앞머리에서 원판이 있으면 비트맵 경로로 분기한다. 원판이 없으면 기존 절차 마스코트가 그대로 대체 경로다(지연 로드 없음). 함수명·심각 LOD 분기·`kuromi` 식별자는 유지.
  - 봉인: 그림자 + sealed 원판. 정적 붉은 균열 선은 제거(부적 띠가 봉인 표식). 3점 각성 3초 동안만 진행도 균열·링 오버레이와 흔들림.
  - 각성: 그림자 + 절차 꼬리(몸 뒤, 공 반대편, 끝 황동 방울) + 원판 후광(맥동) + awakened 원판 + 고양이 세로 동공(공 추적, 감정 단계별 슬릿 폭·눈물) + 기존 입/혀/먹기/뱉기 오버레이(입 앵커 재배치) + 반짝이. 꼬리채찍 활성 중 절차 꼬리는 숨긴다.
- `tests/stage3_playfield_floor_seam_smoke.gd`: 바닥 텍스처 계수에서 석상 원판을 제외(2 헝크).
- 새 스모크 `tests/stage3_center_seal_statue_smoke.gd`: 콜드 null → 프리웜 로드(CompressedTexture2D 1024), 봉인 원판 1회·중심 정렬·링 내부·소스 영역, 폴리곤 없음, 각성 링 오버레이, 각성 원판 1회·눈동자 3+ 원·공 추적 방향·입 앵커·후광·꼬리·채찍 억제·먹기 오버레이, 원판 누락 시 절차 폴백·지연 로드 없음·복구. CI/pre-push 목록에 락스텝 추가.

## 검증

- 집중 스모크: `stage3_center_seal_statue_smoke`, `stage3_playfield_floor_seam_smoke`, `stage3_kuromi_severe_lod_smoke`, `stage3_kuromi_fracture_particles_smoke`, `stage3_wide_geometry_smoke` 통과(wrapper `All Godot smoke tests passed.`).
- 반증: `STAGE3_STATUE_REVERSE_FIXTURE=1` 로 원판 선택을 제거하면 6개 단언 RED, wrapper exit 1. 환경 변수 제거 후 GREEN 복귀.
- 기준선 RED(이번 범위 밖, 다른 세션의 미커밋 WIP): `stage3_menhera_effect_render_budget_smoke` 프리웜 단계 2건(`stage3_menhera_skill_effect_renderer.gd` 더티), `stage3_playfield_texture_cache_smoke` 팔레트 2건(8/19 미착지 팔레트 WIP). 둘 다 플레이필드 렌더러 석상 경로를 참조하지 않는다.
- 경고 스캔(변경 .gd 2개): `Godot warning scan passed with no GDScript warnings.` 헤드리스 로드: `Godot headless load check passed.` `git diff --check` 통과.
- 실창 Vulkan 1920x1080 / 1334폭: `run_stage3_watercolor_arena_qa.ps1` (실제 F5 진입 프리웜 경로) 세 보스 failures=0, `stage3_watercolor_arena_vulkan_qa: ok`. 연묘 serve 에서 봉인 석상, gimmick(`force_kuromi_awake` + 꼬리채찍)에서 각성 석상·동공·후광·반짝이를 확인했다. 캡처: `godot/.godot/pw9_stage3/captures/shrine_2156_20260920063649859_yeonmyo_stage3_1920x1080_{serve,rally,gimmick}.png`.

## 제한

- 각성 상태의 절차 꼬리(꼬리채찍 비활성 시)와 먹기/뱉기 연출은 스모크와 코드 경로로만 검증했고 실창 캡처는 꼬리채찍 활성 상태라 절차 꼬리가 숨겨져 있다. 실플레이 확인이 필요하다.
- 760폭(모바일) 은 같은 비트맵 경로를 쓰며 스모크 폴백 단언만 있다. 모바일 HUD 배치 승인 증거는 아니다.
- `tools/stage3_hwangyeokjeon_visual_qa_capture.gd` 는 부트 프리웜을 건너뛰어 원화·석상 모두 절차 폴백으로 찍힌다(F5 픽커에서 고친 것과 같은 계열, 이번 범위 밖).
- 8/19 팔레트 WIP(`stage3_playfield_texture_cache.gd`)는 여전히 미착지이며 짝 스모크 갱신이 필요하다. 이번 석상 경로는 그 WIP 없이도 동작한다(하드코딩 없음, 팔레트 상수는 후광·꼬리 색에만 사용).

## 2차 결정 (2026-09-20, 같은 날): 비트맵 원판 대신 기존 쿠로미식 절차 드로우

사용자 피드백: "스테이지2 스타일(비트맵 원판)말고 기존의 쿠로미 스타일을 차용하면 좋겠다 (공 움직임에 따라 꼬리 움직이기)".

- 런타임에서 비트맵 원판 경로를 제거했다: `STATUE_*_ART_PATH`·텍스처 필드·프리웜 로드·`godot/assets/sprites/stage3/stage3_center_seal_statue_*` PNG/사이드카 삭제.
  이 폴더의 후보 2장은 디자인 레퍼런스(팔레트·겹 구성)로만 남는다.
- 기존 절차 마스코트(`_draw_petrified_kuromi` / `_draw_awake_kuromi`)를 겹 단위로 치환했다: 광대모자 뿔귀 → 고양이 귀(겹 셰이딩·각성 시 흔들림),
  이마 해골 → 붉은 매듭 끈의 황동 엽전 원판(각성 시 후광), 하트 코 → 주홍 점 코, 볼터치 → 볼 주홍 안료(각성 시 맥동), 꼬리 끝 하트 → 황동 방울,
  신규 옥 봉인패·붉은 매듭 목줄+방울·한지 부적 띠(각성 시 찢어진 조각)·몸통 일부. 동공은 고양이 세로 동공으로 공을 추적한다.
- **꼬리는 원본 쿠로미 수식 그대로**(공 반대편 궤도에서 나와 파도치며 공을 따라 옮겨감), 색만 먹보라→옅은 먹보라, 끝은 방울. 몸 뒤에 깔린다.
- 팔레트는 `STATUE_*` 상수로 렌더러에 고정해 8/19 팔레트 WIP(`PASTEL_PINK` 등) 착지 여부와 무관하다.
- 씰 `stage3_center_seal_statue_smoke` 는 절차 계약으로 다시 썼다(원판 없음·봉인 겹·공 추적 동공·공 반대편 꼬리와 추종·채찍 억제·찢어진 부적·눈물·먹기).
  바닥 이음새 씰의 원판 제외 헝크는 되돌렸다.

## 3차 결정 (2026-09-20): 사용자 레퍼런스 비트맵 파츠 리그 + 쿠로미식 움직임

사용자 피드백: "레퍼런스 그림이랑 많이 다른데" → 선택지 중 "비트맵 파츠 리그(권장)"를 고르고 원본 2장(`user_reference/`)을 제공.

- 새 모듈 `godot/scripts/stages/stage3/stage3_center_seal_rig.gd` 가 원판 4장(봉인 판·각성 몸통·각성 오라·꼬리 방울)을 진입 프리웜에서 가져오고
  `is_ready()` 일 때 렌더러가 절차 석상 대신 리그를 그린다. 원판이 없으면 2차의 절차 석상이 그대로 대체 경로.
- 각성 몸통 판은 원본에서 불꽃·꼬리를 기하 마스크로 분리하고 눈을 빈 호박면으로 채운 것. 오라 판은 불꽃만. 분리 방법·앵커는 `user_reference/README.md`.
- 움직임: 꼬리(원본 쿠로미 수식, 굵은 먹 외곽선, 끝 방울 조각), 세로 동공 공 추적, 오라 숨쉬기, 엽전·옥 후광, 도깨비불 2개, 기존 입/혀/먹기/뱉기·각성 균열·파편·반짝이 유지. 귀 흔들림은 없음(베이크).
- 씰 `stage3_center_seal_statue_smoke` 를 리그 계약으로 재작성. 바닥 이음새 씰은 400px 미만 텍스처 호출(석상 원판)을 바닥 계수에서 제외.
- 검증: 집중 스모크 GREEN, 반증 fixture(STAGE3_STATUE_REVERSE_FIXTURE=1) 15건 RED, 경고 스캔·헤드리스 로드·diff --check 통과,
  Vulkan 1920x1080 arena QA 세 보스 failures=0(연묘 serve=봉인 판, gimmick=각성 판+동공+오라), 윈도우 캡처로 절차 꼬리+방울 조각 확인.
