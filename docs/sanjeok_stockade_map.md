# 산적 전용 산채 전장

산적 조우의 배경을 산채의 널판 훈련장, 소나무 숲과 목책, 통나무·밧줄 테두리로 구성했다.
2026-09-13 요청에 따라 중앙 플레이필드는 이미지 생성 없이 Godot 도형으로 직접
그린다. 3층의 체스무늬처럼 고유한 반복무늬를 요청받아, 따뜻한 갈색 세 톤의
엇갈린 널판과 옅은 나뭇결을 넣었다. 중앙에는 교차한 방망이 낙인, 가장자리에는
찍힌 자국 네 군데를 그린다. 옅은 경기선과 원, 작은 돌 15개 및 외곽 소나무
숲·목책·통나무 테두리를 유지한다. 공을 가리는 움직임이나 밝은 장식은 추가하지 않는다.

## 원화와 배치

- 중앙 바닥: `tower_sanjeok_map_art.gd::draw_floor()`. 전체 760×750 플레이필드에
  사각형·직선·원호·작은 원으로 15줄의 엇갈린 널판, 방망이 낙인과 찍힌 자국을
  직접 그린다. 고정 배치이며 RNG나 이미지 캐시를 쓰지 않는다.
- `godot/assets/sprites/tower/combat/sanjeok/map/sanjeok_stockade_floor_v1.png`:
  이전 바닥의 보존 원본. 현재 텍스처 명세에서 제외되어 로드하거나 그리지 않는다.
- `sanjeok_stockade_outer_v1.png`: 1024×1536 외곽. 왼쪽/오른쪽 절반을 각각
  대응하는 화면 여백에 비율을 유지해 배치한다. 상하 여백도 같은 산채 원화로 채운다.
- `sanjeok_stockade_border_v1.png`: 1254×1254 투명 테두리. 실제 나무에 닿는
  기준 개구부는 `Rect2(114,110,1030,1008)`이다. 좌·우·상·하 원본 영역을
  각각 플레이필드 바깥으로만 매핑하여 나무와 바닥 사이의 틈 및 안쪽 침범을 막는다.
  이전 `Rect2(150,150,954,954)`는 완전히 투명한 영역을 기준으로 잡아 나무와
  경계 사이에 원본 최대 약 39px의 여백을 남겼으므로 배치 기준으로 사용하지 않는다.

이전 v1의 세 원화는 내장 `image_gen`으로 생성했다. 당시 프롬프트는
[prompts.json](art_candidates/sanjeok_stockade_map_v1/prompts.json)에 보존한다.
바닥 크기 준비는 [전용 도구](../tools/prepare_sanjeok_stockade_floor.ps1)로 재현한다.
소스 원화는 변경하지 않는다. 추가 절차적 VFX는 만들지 않았다.

현재 로드하는 외곽과 테두리의 RGBA 환산 상한은 12 MiB 미만이다. 이 두 장에 한해
lossless import를 유지한다. 게임 중 이미지 크롭·리사이즈·알파 스캔·파일 로드를
수행하지 않으며 기존 스테이지 진입 로더에서 두 텍스처를 미리 준비한다.

## 런타임 소유권

`tower_sanjeok_map_art.gd`가 직접 그리는 바닥, 경로, 준비 상태, 배경 선택과 비트맵
배치를 소유한다. `battle_resources.gd`의 포도대장 진입 프리웜에 두 원화를 추가하고 퇴장 시 캐시
별칭을 제거한다. 기존 stage 1 / variant `podo` 저장 식별자는 유지한다.

실제 산적 조우일 때만 actor context가 널판 바닥을 선택하고 pillar drawer가 외곽과
테두리를 그린다. 이때 기존 궁궐 바닥 보정·전기선·단청 테두리는 건너뛰며 벽 타격
피드백은 유지한다. 기본 포도대장과 다른 조우의 맵은 기존 경로를 사용한다.
외곽 또는 테두리가 준비되지 않았으면 바닥·외곽 모두 기존 맵으로 복귀한다.
재사용하는 배경 패스는 후속 background overlay를 생략하므로, 게임 영역 밖에만
있는 통나무 테두리도 해당 배경 패스에서 그린다. HUD는 그 위에 유지한다.

## 나무 액자 밀착 수정 검증 (2026-09-13 후속)

원인은 실제 나무보다 작은 완전 투명 사각형을 배치 기준으로 사용한 것이다.
원본의 불투명 경계에 맞춰 개구부를 넓히고 네 외곽 영역만 그린다. 플레이필드의
760×750 좌표·크기는 그대로다. 이전 검사는 액자가 보이는지만 확인하여 틈을
검출하지 못했으므로, 이번에는 경계 바로 바깥과 안쪽 픽셀을 따로 검사했다.

기록: `docs/qa/sanjeok_frame_fit_20260913/`.

- `smokes.log`: exit 0, PASS=2. 산적 맵 53개 assertion 및 일반 1층 맵 통과.
  원본 네 변의 인접 픽셀이 불투명하고, 네 종류 화면 비율에서 배치 영역이
  플레이필드 내부와 겹치지 않는지 검사했다.
- `reverse.log`: 의도적 exit 1. 기존 개구부를 넣으면 투명 틈 검사가 실패한다.
- `warnings.log`: exit 0, 변경 GDScript 3개 경고 없음.
- `headless.log`: exit 0, graceful shutdown 및 load passed.
- `vulkan.log`, `vulkan_engine.log`: exit 0. 1440×900과 2020×1246 실제 렌더 확인.
  액자를 제거한 화면과 비교한 좌/우/상/하 접촉 샘플은 각각 100/97/90/98개,
  100/99/94/98개(변마다 100개 샘플)다. 두 해상도 모두 안쪽 경계 변화는 0개다.
  `frame_contact_edges=4 interior_clear=1 sizes=2`, BelowNormal 검증 318회.
- 이전 널판 캡처와 해당 액자 제거 캡처에 동일한 2020×1246 접촉 검사를 적용하면
  0/0/0/0개로 새 검사에 불합격한다. 액자 존재만 확인하던 이전 검사와 구분된다.
- 작업 범위 `git diff --check`: exit 0. 기존 RGB8 변환·ObjectDB 종료 경고는
  남아 있으나 SCRIPT ERROR / ERROR는 없다. 독점 성능 측정은 아니다.

[1440×900 액자 밀착](qa/sanjeok_frame_fit_20260913/sanjeok_map_1440x900.png),
[2020×1246 액자 밀착](qa/sanjeok_frame_fit_20260913/sanjeok_map_2020x1246.png).

## 널판 무늬와 산적 문양 검증 (2026-09-13 후속)

기록: `docs/qa/sanjeok_plank_floor_20260913/`.

- `smokes.log`: exit 0, PASS=2. 산적 맵 선택·외곽 누락 시 복귀·퇴장 정리와
  일반 1층 맵 검사를 통과했다.
- `warnings.log`, `warnings_final.log`: exit 0, 변경 GDScript 경고 없음.
- `headless.log`: exit 0, graceful shutdown 및 load passed.
- `vulkan.log`, `vulkan_engine.log`: exit 0. 실제 조우 전환·복원 후 1440×900과
  2020×1246에서 널판, 방망이 낙인, 찍힌 자국 및 공 가독성을 눈으로 확인했다.
  밝은/어두운 널판 샘플은 각각 10,186/11,120개와 19,703/21,690개다.
  외곽 누락 반증 32,398개, 테두리 제거 반증 2,854개 픽셀 샘플 차이를 확인했다.
- `previous_plain_reverse.log`: 이전 단색 바닥 캡처의 밝은/어두운 샘플은
  66/3,965개로, 새 무늬 검사(각각 5,000개 이상)를 통과하지 못함을 확인했다.
- 마지막 낙인 방향 벡터의 상수 이동은 동일한 두 방향과 도형을 유지하며,
  최종 경고 검사로 확인했다. 캡처의 그리기 명령·좌표·색상은 동일하다.
- 작업 범위 `git diff --check`: exit 0. 앞선 검사와 같은 비차단 RGB8 변환·
  ObjectDB 종료 경고가 있으며 SCRIPT ERROR / ERROR는 없다. 독점 성능 측정은 아니다.

[1440×900 널판 훈련장](qa/sanjeok_plank_floor_20260913/sanjeok_map_1440x900.png),
[2020×1246 널판 훈련장](qa/sanjeok_plank_floor_20260913/sanjeok_map_2020x1246.png).

## 단색으로 직접 그린 바닥 검증 (2026-09-13 최초)

기록: `docs/qa/sanjeok_direct_floor_20260913/`. 아래 검사는 편집기와 플레이 중인
세션을 유지한 채 저장소 래퍼의 `-AllowDuringPlay` 및 BelowNormal로 실행했다.

- `smokes.log`: exit 0, PASS=3. 산적 맵 21개 assertion, 일반 1층 맵,
  방망이강타 70개 assertion 통과. 이전 생성 바닥이 로드되지 않음도 확인했다.
- `reverse.log`: 의도적 exit 1, 산적 식별자를 제거하면 전용 맵 선택 검사가 실패한다.
- `warnings.log`: exit 0, 변경 GDScript 4개 경고 없음.
- `headless.log`: exit 0, graceful shutdown 및 load passed.
- `vulkan.log` / `vulkan_engine.log`: exit 0, 실제 조우 전환과 저장 복원 후
  1440×900·2020×1246 화면 확인. 단순 바닥 63,141개 색상 샘플이 검출됐으며
  원화 누락으로 일반 맵에 복귀하면 980개로 줄었다. 맵 누락 반증은 32,462개,
  테두리 제거 반증은 2,865개 샘플 차이를 검출했다. BelowNormal 검증 983회.
  기존 v1 검사에서도 보인 RGB8 변환·종료 시 ObjectDB 경고는 남아 있으나,
  이번 검사에 SCRIPT ERROR / ERROR는 없었다.
- 작업 범위 `git diff --check`: exit 0. 기존 다른 작업은 보존했다.

[1440×900 직접 그린 바닥](qa/sanjeok_direct_floor_20260913/sanjeok_map_1440x900.png),
[2020×1246 직접 그린 바닥](qa/sanjeok_direct_floor_20260913/sanjeok_map_2020x1246.png).
기능과 실제 렌더 검증이며 독점 성능 측정은 아니다. 실행 중인 게임은 이미 로드한
이전 리소스를 사용하므로 새 플레이 세션에서 확인한다. 커밋·스테이징·푸시는 하지 않았다.

## v1 원화 통합 검증 (2026-09-12)

Godot 편집기를 닫지 않고 소유 편집기의 재임포트를 실행했으며, 세 PNG의 현재
MD5와 `.godot/imported` 영수증이 일치함을 확인했다. 검증 로그와 실제 캡처는
`docs/qa/sanjeok_stockade_map/`에 보존한다.

완료한 검증:

- `smokes.log`: wrapper exit 0, PASS=5. 새 맵 26개 assertion, 기존 산적 시트,
  일반 Stage 1 맵, 진입 프리웜, 방망이강타 회귀 검사 통과.
- `reverse.log`: 의도적 wrapper exit 1. 산적 식별자를 지우면 실제 actor context의
  전용 맵/바닥 선택 검사가 실패한다. 파일 변경 없이 fixture 환경변수만 사용했다.
- `warnings.log`, `warnings_final.log`: wrapper exit 0. 변경 GDScript 7개와
  마지막 테두리 경로/검증 도구 2개에서 경고 없음.
- `vulkan.log`: 초기 wrapper exit 0이었지만 픽셀 확인에서 테두리 누락을 발견했다.
  최종 수락 증거로 사용하지 않는다. 재사용 배경 패스에 테두리를 연결하고,
  테두리만 투명 텍스처로 치환하는 별도의 픽셀 반증 검사를 추가했다.

- `vulkan_final.log`: wrapper exit 0. 1440×900과 2020×1246에서 실제 조우 전환,
  저장 복원 후 배경 유지, 바닥·외곽·테두리 세 레이어를 확인했다.
  원화 누락 시 32,376개 샘플, 테두리만 제거하면 2,912개 샘플의 픽셀이 달라졌다.
  `border_pixels=1` 표식과 BelowNormal 우선순위 407회 검증을 확인했다.
  새 맵에서도 실제 공속 **20 → 30 → 플레이어 방어 후 20**을 재확인했다.
- `headless_final.log`: wrapper exit 0, graceful shutdown 및 load passed.
- 최종 작업 범위 `git diff --check`: exit 0.

[1440×900 실제 화면](qa/sanjeok_stockade_map/sanjeok_map_1440x900.png),
[2020×1246 실제 화면](qa/sanjeok_stockade_map/sanjeok_map_2020x1246.png),
[테두리 제거 반증](qa/sanjeok_stockade_map/sanjeok_map_border_removed_reverse.png).

기능/픽셀 검증이며 독점 성능 측정의 합격 증거는 아니다.
로컬 작업이며 커밋·스테이징·푸시는 하지 않는다.
