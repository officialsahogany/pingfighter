# 산적 전용 산채 전장

산적 조우의 배경을 흙마당, 소나무 숲과 목책, 통나무·밧줄 테두리로 구성했다.
기존 산적 캐릭터와 방망이강타가 잘 보이도록 중앙은 평평하고 낮은 대비로 유지했다.

## 원화와 배치

- `godot/assets/sprites/tower/combat/sanjeok/map/sanjeok_stockade_floor_v1.png`:
  전체 760×750 플레이필드. 생성 원본에서 비율을 유지해 중앙 크롭·축소했다.
- `sanjeok_stockade_outer_v1.png`: 1024×1536 외곽. 왼쪽/오른쪽 절반을 각각
  대응하는 화면 여백에 비율을 유지해 배치한다. 상하 여백도 같은 산채 원화로 채운다.
- `sanjeok_stockade_border_v1.png`: 1254×1254 투명 테두리. 측정한 중앙 개구부는
  `Rect2(150,150,954,954)`이며 그 영역의 알파 최댓값은 1/255이다.
  이 개구부를 전체 플레이필드에 맞춰 테두리가 이동 영역을 가리지 않게 한다.

세 장 모두 내장 `image_gen`으로 생성했다. 최종 프롬프트는
[prompts.json](art_candidates/sanjeok_stockade_map_v1/prompts.json)에 보존한다.
바닥 크기 준비는 [전용 도구](../tools/prepare_sanjeok_stockade_floor.ps1)로 재현한다.
소스 원화는 변경하지 않는다. 추가 절차적 VFX는 만들지 않았다.

원본 해상도의 RGBA 환산 상한은 14.18 MiB이다. 16 MiB 이하의 이 세 장에 한해
lossless import를 유지한다. 게임 중 이미지 크롭·리사이즈·알파 스캔·파일 로드를
수행하지 않으며 기존 스테이지 진입 로더에서 세 텍스처를 미리 준비한다.

## 런타임 소유권

`tower_sanjeok_map_art.gd`가 경로, 준비 상태, 배경 선택과 비트맵 배치를 소유한다.
`battle_resources.gd`의 포도대장 진입 프리웜에 세 원화를 추가하고 퇴장 시 캐시
별칭을 제거한다. 기존 stage 1 / variant `podo` 저장 식별자는 유지한다.

실제 산적 조우일 때만 actor context가 흙바닥을 선택하고 pillar drawer가 외곽과
테두리를 그린다. 이때 기존 궁궐 바닥 보정·전기선·단청 테두리는 건너뛰며 벽 타격
피드백은 유지한다. 기본 포도대장과 다른 조우의 맵은 기존 경로를 사용한다.
세 이미지 중 하나라도 준비되지 않았으면 바닥·외곽 모두 기존 맵으로 복귀한다.
재사용하는 배경 패스는 후속 background overlay를 생략하므로, 게임 영역 밖에만
있는 통나무 테두리도 해당 배경 패스에서 그린다. HUD는 그 위에 유지한다.

## 검증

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
