# 무공 강화 성공 화염: AutoSprite 모션 플립북

상태: **retired_runtime (2026-09-25)**. 사용자 피드백 "솔직히 지금은 그냥 카드위에 불 애니메이션 그림이 얹혀진 허접한느낌"에 따라, 카드 위에 그림을 얹는 방식 대신 카드 자체를 화면 읽기 셰이더로 태우는 절차 연출(`procedural_card_forge_v1`, `godot/shaders/tower_reward_upgrade_success_flame.gdshader`)로 교체했다. 이 시트는 런타임에서 참조하지 않으며 출처 보존용으로 남긴다.

이전 상태: accepted_runtime / 본 트리 배선. 사용자 지시(2026-09-22~23):
"이전의 스타일에서 좀더 애니메이션틱하게만 업그레이드 autosprite", "원화 구도 유지 + 모션만 입히기", 금빛 강도 0.60 유지, "진행하자".

## 결과

- 승인된 3조각 원화 중 `lower_crescent`(아래 불그릇)와 `flame_crown`(위 화관)을 **런타임 배치 기하 그대로** 한 장으로 합성하고, 그 구도를 유지한 채 AutoSprite 로 모션만 입혔다.
- 런타임 시트: `godot/assets/ui/runtime_perk/tower_reward_upgrade_success_flame_motion_24f_autosprite_v1.png`
  3864x3184, 6x4 격자, 셀 644x796, 24프레임, 24fps 루프(원본 영상의 2배속, 유효 fps 24).
- 점화 컷의 "초승달만 먼저" 인상은 셰이더 `rise_reveal`(밝은 심지가 먼저 붙는 아래→위 노출)로 옮겼다. 두 스프라이트가 따로 노는 문제는 한 장이 되면서 사라진다.
- 폭발 컷은 모션 불꽃이 `burst_fade` 로 걷히는 동안 기존 `circular_impact` 가 그 위에서 퍼진다.
- 셀 경계 알파 0, 하드 경계 0%, 루프 이음매 = 평균 인접 스텝의 1.21배(최대 스텝의 0.55배).

## 제작·후처리

1. `prep/build_composite_source.py`: 원화 두 조각을 한 번의 스트레이트 알파 합성으로 겹치고(왕관이 위) `#ff00ff` 평면 배경에 굽는다. 반투명 픽셀이 `색×알파` 모델에 MAD 0.0018 로 맞는지 단언한다.
2. AutoSprite `animate_asset`(turbo, loop): 에셋 `cmudqemef0006zltyowygyz9e`, 잡 `wf_284a7668-2fd9-4b33-8277-3cbc2f4ef54e`. removeBg 시트는 쓰지 않고 원본 영상(640x640, 24fps, 49프레임)을 키잉했다(checklists.md 0.4c).
3. 영상 디코드는 **색차 보간**으로 한다: `ffmpeg -i <영상> -vsync 0 -sws_flags spline+accurate_rnd+full_chroma_int+full_chroma_inp -pix_fmt rgb24 native/f%02d.png`.
4. `prep/prepare_upgrade_flame_motion_sheet.py`: 네이티브 1,3,..,47 프레임 선택 → 마젠타 물리 언믹스(불꽃색의 음의 dom 편향 1.10 보정) → 원화 몸통 통계로 고정 Reinhard 색 전이(전 프레임 동일) → Real-ESRGAN x2(`realesr-animevideov3`) → 원화 기하에서 정한 **단일 고정 크롭** → 크롭 창 기준 안쪽 페더(smootherstep 20px@640) → 프리멀티플라이 Lanczos 축소 → 6x4 격자.
5. 게이트(프레임 0 = 정답 합성 대비): 반투명 대역 알파 비율 1.033/1.058/1.065(허용 0.85~1.15), 어두운 불투명 붓질의 반투명화 0.011%(≤0.5%), 테두리 밝기 0.918(≥0.90), 작은 닫힌 구멍 5개(원화 7개 이하), 알파 IoU 0.976, 카드 위 평균 오차 0.047.
6. 격리 게이트: 모든 네이티브 프레임의 불투명 면적이 프레임 0 대비 15% 이내, 원화 경계+24px 밖 알파 질량 1% 이하. 아래 기각 테이크 둘을 실제로 거부하는 것을 확인했다.
7. 색차 블록 게이트: 2x2 격자에 맞춘 블록과 한 픽셀 어긋난 블록의 키 신호 균일 비율 차가 0.10 이상이면 스크립트가 멈춘다. 기본 디코드는 0.33으로 거부되고, 보간 디코드는 0.03으로 통과한다.

### 디코드 개정(2026-09-23, 착지 전)

첫 시트(`B6A3B906…`)는 `-pix_fmt rgb24` 기본 디코드로 만들었다. 기본 디코드는 4:2:0 색차 샘플 하나를 2x2 픽셀에 그대로 복제한다. 키 신호 `min(R,B)-G` 는 식을 풀면 휘도가 상쇄되는 순수 색차 신호라서, 알파가 그 2x2 계단을 그대로 물려받았다. 2020x1246 Vulkan 캡처에서 불꽃 사이로 밝은 카드가 비치는 구멍 가장자리가 4~5px 계단으로 보였다. 같은 테이크·프레임·기하·금빛 보정으로 다시 디코드하자 가장자리 축 정렬 기울기 비율이 0.337에서 0.213으로 내려갔다. 셀 크기·카드 중심·배율이 그대로라 호스트 상수는 바뀌지 않았다.

## 기각한 테이크

| 에셋 | 사유 |
|---|---|
| `cmucq9ejn00066vi74dneetsg` | 텍스트 프롬프트로 만든 불꽃 고리. 승인 구도가 아니다. |
| `cmucr47jo000ubal96nk5nj7l` | 합성 소스에 알파가 세 번 곱해졌고(색×알파³) 초승달이 왕관 위에 있었다. 흑배경 밝기 키는 어두운 붓질을 반투명하게 만들었다. |
| `cmudq69xb00011z4yrps46zm0` | 에셋 설명에 조각 이름("crescent", "crown")을 적었더니 영상이 **실제 달과 금관**을 그려 넣었다(13프레임부터, 면적 27%→35%). [사진](qa/rejected_take_moon_and_crown.png) |
| `cmudqemef0006zltyowygyz9e` 1차(`wf_9572d92b…`) | 실사풍 불기둥이 화면 위로 솟았다(면적 27%→41%). [사진](qa/rejected_take_photoreal_columns.png) |

교훈: 영상 모델은 에셋 설명을 프롬프트처럼 읽는다. 설명에 형태를 가리키는 단어를 쓰지 말고, 애니메이션 프롬프트에는 "실루엣·크기·중심·구도 유지"를 넣는다.

## 파일

- `source/composite_source_v2_magenta_1024.png`: AutoSprite 업로드 원본(스크립트로 바이트 단위 재현됨).
- `autosprite/animate_asset_turbo_loop_magenta_640.mp4`: 채택 원본 영상. `autosprite/autosprite_provenance.json`: ID·프롬프트·기각 사유.
- `prep/`: 합성·시트 준비·비교 렌더 스크립트 3개와 `prep_qa.json`(디코드·게이트·변환·QA 수치).
- `qa/runtime_scale_vs_static_2020x1246.png`: 2020x1246 런타임 배율에서 정적 원화(첫 칸)와 모션 프레임 0/6/12/18 비교(`prep/render_runtime_scale_comparison.py`, 0.75배 축소).
- `qa/vulkan_2020x1246_wreath.png`, `qa/vulkan_2020x1246_burst.png`: 개정 시트의 실창 Vulkan 캡처(`tools/run_feedback13_v4_upgrade_success_flame_vulkan_qa.ps1`, 화관 프레임 22·폭발 프레임 13, BPTC 임포트 경로).

## 레인 메모

CLAUDE.md 기본 분담은 비트맵/AutoSprite 임포트를 Codex 레인에 둔다. 이 에셋은 사용자가 이 Claude 세션에 AutoSprite 생성·키잉·임포트·런타임 배선까지 직접 지시했다.
