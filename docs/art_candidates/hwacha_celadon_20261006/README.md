# 벼리 화차 고려청자 리디자인 (2026-10-06)

벼리 건설 초식 "화차"(1차 `3070d4cd4`)의 원본 로봇 포탑 그림을 고려청자 재질의 조선 화차로 바꾼 기록이다.
런타임 소유자는 `godot/scripts/characters/blacksmith_turret_renderer.gd`, 텍스처는
`godot/assets/sprites/characters/blacksmith/hwacha/` 에 있다.

## 사용자 결정

1. "화차를 고려청자 빛나는 고려청자 재료로 만든 화려한 화차스타일로 리디자인하고싶네"
2. 게이트 A 1차(매병 수레·신기전 상자·연꽃 받침 포탑, `gate_a_board.png` 는 D:/tmp 보관)에 대한 답:
   "지금 너무 도자기를 갖다붙인느낌. 내가말한건 좀더 화차스럽되 외관이 고려청자의 재질이나 재료를 갖다쓴느낌으로"
3. 크기: "지금 크기 유지" (판정 44x51, 청사진 46x26 그대로)
4. 게이트 A 2차(화차 구조 + 청자 재질 두 갈래): **"가 청자 총통 다발"** (권장안). 금띠로 묶은 청자 화살통 다발이
   상감 학 띠를 두른 청자 수레 뒤에서 보스 쪽으로 돈다. 불꽃은 시안에만 있고 실제로는 발사 순간 연출로 넣는다.

## 생성 (AutoSprite)

`generate_asset_preview`(category prop, style painted, turbo 4장) 로 부품을 따로 뽑았다. 문구:

- 수레(채택 `cart_t2_07`): "Back view, symmetric: squat Joseon war cart chassis twice as wide as tall, jade celadon
  crackle glaze, white cloud-crane inlay band, gold fittings, two big wheels, ink outline, painted prop"
  (첫 수레 `cart_t1_02` 는 상자가 높아 판정 크기에서 다발이 가려져 버림)
- 총통 다발(채택 `launcher_t1_06`): "Upright bundle of seven fire-arrow launch tubes tied with gilt bands, jade celadon
  glaze with crackle and white cloud inlay, arrow tips poking out top, bold ink outline, painted game prop"
- 신기전(채택 `arrow_t1_11`): "Side view Joseon singijeon fire arrow pointing right: jade celadon rocket tube tied
  behind iron arrowhead, gilt bands, white fletching, bold ink outline, painted game prop"

저장 에셋(배경 제거 `remove_asset_background`): 수레 `cmuvn3ja00001tupkyqjird5u`, 다발 `cmuvn3kpe0003tupkmvp71y0c`,
신기전 `cmuvn3m0v0005tupksqpq0awg`. 크레딧: 미리보기 16회 + 배경 제거 3회 = 19.

원본 시안·배경 제거본·정리본은 `D:/tmp/hwacha_celadon_20261006/` (`gate_a/raw`, `parts/raw`, `parts/nobg`,
`parts/clean`) 에 있다. 저장소에는 런타임 텍스처와 이 기록, 굽기 스크립트만 넣는다.

## 정리와 굽기

- `clean_parts.py`: 배경 제거가 먹선 안의 흰 깃까지 지운 구멍(테두리에 닿지 않은 투명 영역)을 원본 픽셀로 되메운다
  (신기전 깃 19,939px, 다발 깃 1,789px, 수레 0px). 매트의 254 알파 띠는 255 로 붙인다.
- `bake_runtime.py`: 3px = 1유닛(3840x2160 에서 1:1)으로 줄이고(premultiplied LANCZOS + 약한 언샤프),
  청록 유약(색상 90-200도)만 채도 x1.22·명도 x0.95, 바깥 먹선 2px(신기전 1px)을 두른다. 수레·다발·신기전,
  조립 그림(다발을 세운 화차: 건설 형상과 HUD 아이콘), 광택 띠 12칸(수레·다발, 유약 밝기만 따라 흰 띠가 왼쪽 위에서
  오른쪽 아래로)을 내고 `layout.json` 에 기준점을 적는다.
- 배치(유닛, 화차 아래 가운데 기준): 수레 43.3x37.7, 다발 15.7x39.3 의 피벗은 다발 높이 75% 지점이고 화차 바닥 위
  31(수레 뒤판 윗변 37 보다 아래라 밑동이 가린다), 총구 거리 24. 다발 끝은 바닥 위 약 59.5.

## 런타임 연출

- 다발은 Godot 회전 = 조준각 + 90도로 화살 끝이 보스를 향한다(원본 로봇 머리는 rotozoom(-각도 + 90) 로 포신 그림이
  반대쪽을 향했다). 반동은 원본 그대로 다발이 피벗 축을 따라 뒤판 안으로 물러난다.
- 빛: 옥빛 기운 두 겹(150프레임 맥동), 광택 띠(180프레임마다 수레 36프레임, 12프레임 뒤 다발), 반짝임 셋(96프레임에
  번갈아). 시계는 화차 상태의 `_glow_clock`(원본 60fps 프레임) 이라 일시정지에 멈춘다.
- 피격은 두 부품을 밝게(modulate 2.6) 한 번 더 그린다. 발사 순간 총구 불꽃 원판 셋, 신기전 뒤에 불꽃 두 겹과 옥빛 연기 셋.
- 건설은 벼리 앞에서 조립 그림을 밝힌 반투명 옥빛 형상(알파 0.30) 위로 실제 그림이 아래부터 채워지고(알파 0.82),
  채움 가장자리에 불티가 튄다. 먼지도 그 가장자리에서 오른다. 완공·파괴 파편은 청자색과 금색.
- 건설 HUD 아이콘은 조립 그림을 높이 40 으로 줄여 쓴다. 초식 툴팁 미리보기 함수 이름·인자는 그대로다.

## 검증

- 수락 보드 `hwacha_celadon_review_board.png`: 실창 Vulkan(제품 부트, 실제 입력 ↓ 홀드·키 1·망치질), 1920x1080 과
  3840x2160. 건설 30%·75%, 완공, 광택 띠, 발사 불꽃, 신기전, 건설 HUD, 초식 툴팁.
- 씰 `blacksmith_turret_build_smoke` 그림 묶음(텍스처·다발 조준 축·피벗 가림·광택 칸·번쩍임·총구 불꽃·신기전·건설 채움
  방향과 투명도·HUD 아이콘·연출 시계)과 반증 13종 RED.
- 진입 로딩(벼리 read-set 한 회차): 순수 HEAD 1818MiB 대 이 변경 1786MiB(소음 범위), 새 텍스처 6장이 부트 예열에서 읽힌다.

## 한계

- 수레와 다발을 따로 생성해 화풍을 보정으로 맞췄다. 회전은 2D 평면 회전이라 다발이 옆으로 누울 때 원근은 없다.
- 1080p 에서 상감 학 무늬는 형태만 읽히고 세부는 4K 에서 보인다.
