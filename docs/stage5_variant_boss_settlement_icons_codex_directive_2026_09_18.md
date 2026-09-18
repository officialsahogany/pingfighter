# 묵현·단홍 타워 정착(settlement) 보스 아이콘 2종 (코덱스 비트맵 지시)

발행: 2026-09-18 관제탑. 변형 보스 묵현·단홍 레인이 착지(`2a5d475cc`)했는데, 타워 지도의 정착 화면이 쓰는
`res://assets/sprites/tower/map_icons/boss_<id>_imagegen_v1.png` 가 두 보스만 없다
(`tower_ascent_settlement_renderer` → "Settlement texture missing" WARNING 폴백). 홍련은
`boss_hongryun_imagegen_v1.png` 이 있다. 이번 지시는 **이 2종만** 만든다.

## 무엇을 그리나

- 대상: 5층 변형 보스 두 명의 정착 아이콘(지도 노드/정착 화면에서 보스를 대표하는 원형 초상 아이콘).
  - `mukhyeon` 흑경술사 묵현: 검은 거울(흑경)을 다루는 술사. 참고 초상 `assets/sprites/stage5/mukhyeon/mukhyeon_portrait_autosprite_v1.png`,
    시트 `mukhyeon_idle_autosprite_v1.png`. 보라·먹빛 팔레트, 손거울/거울 파편 모티프.
  - `danhong` 잿불무녀 단홍: 잿불과 부적을 쓰는 무녀. 참고 초상 `assets/sprites/stage5/danhong/danhong_portrait_autosprite_v1.png`,
    시트 `danhong_idle_autosprite_v1.png`. 주홍·재 팔레트, 부적/잿불 모티프.
- 계열: 기존 `boss_hongryun_imagegen_v1.png`·`boss_dalji_imagegen_v1.png` 등 `map_icons/boss_*` 와 같은 문법
  (256×256 RGBA, 원형 실루엣, 투명 바깥, 정면 상반신 초상, 같은 테두리 두께·톤). 3장을 나란히 두면 같은 세트로 읽혀야 한다.
- 정체성 유지: 착지된 초상/시트의 얼굴·머리·의상 실루엣과 팔레트를 그대로 따른다(재해석 금지).

## 계약

- 생산 크기 256×256 RGBA, 투명 코너, 알파>0 외곽 접촉 0픽셀. 기존 boss_* 아이콘의 원 지름·테두리를 픽셀로 재서 맞출 것.
  import 는 형제(`boss_hongryun_imagegen_v1.png.import`)와 동일 설정.
- 파일명·경로: `godot/assets/sprites/tower/map_icons/boss_mukhyeon_imagegen_v1.png`, `godot/assets/sprites/tower/map_icons/boss_danhong_imagegen_v1.png` (+ `.png.import`).
  경로 규약은 `tower_ascent_map_iconography.BOSS_ICON_PATH_FORMAT` 이 이미 가리키므로 **런타임 배선 변경 없음**.
- 산출 폴더: `docs/art_candidates/stage5_settlement_icons/`(candidates/·source/·qa/·README.md). 검토판: 홍련·묵현·단홍 3종 나란히 + 24/32/64px 어두운·밝은 배경.
- 생성기: Codex 내장 imagegen. 프롬프트 전체 기록. 그림 재작성 없이 크기·여백 정규화만.
- 검증: 격리 트리 task-local editor import → imported load → `tower_ascent_settlement_renderer` 경로로 두 보스 정착 화면 Vulkan 캡처(WARNING "Settlement texture missing" 0건) → 집중 warning scan.

## 프롬프트 뼈대(imagegen)

"circular boss portrait icon for a tower map, 256px, front-facing upper body, painterly Korean mythic-wuxia style
matching the existing set, transparent background outside the circle, thin dark ring border; (mukhyeon) a dark mirror
sorcerer in ink-black and violet robes holding a black hand mirror, calm cold expression, mirror-shard motifs;
(danhong) an ember shaman girl in vermilion and ash-grey shaman robes with paper talismans and drifting embers, fierce
expression; no text".

## 보고

`docs/art_candidates/stage5_settlement_icons/README.md` 에 브랜치·base·커밋 SHA·검토판 경로를 보고한다. 착지·본 트리 편집·푸시는 하지 않는다.

## 추가(2026-09-18 착지 후): 4층 우레·비연도 같은 세트로

4층 변형 보스 레인(`f9255d5bc`) 착지로 `boss_biyeon_imagegen_v1.png`·`boss_ure_imagegen_v1.png` 도 같은 경고 폴백 상태다.
`tower_ascent_settlement_renderer_smoke` 는 "all fourteen shipped boss icons prewarmed" 로 14종 전부를 요구하므로 **이번 지시는 4종**으로 늘린다.
- `biyeon` 청풍검객 비연: 참고 초상 `assets/sprites/stage4/biyeon/biyeon_portrait_autosprite_v1.png`. 청록·은백 팔레트, 검 모티프.
- `ure` 뇌고장군 우레: 참고 초상 `assets/sprites/stage4/ure/ure_portrait_autosprite_v1.png`. 황토·금동·번개빛 팔레트, 북 모티프.
- 파일명: `godot/assets/sprites/tower/map_icons/boss_biyeon_imagegen_v1.png`, `boss_ure_imagegen_v1.png` (+ `.png.import`). 계약·검증은 위와 동일.
