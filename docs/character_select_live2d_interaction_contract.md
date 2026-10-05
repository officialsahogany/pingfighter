# 캐릭터 선택 라투디 상호작용 제작 계약

이 문서는 캐릭터 선택 화면의 AutoSprite 기반 `일반 라투디(idle)`,
`클릭 라투디(click)`, `가슴 라투디(chest-click)`를 한 세트로 제작하고
런타임에 연결할 때의 정본 계약이다. 개별 production record는 캐릭터별
연기와 수치의 증거이며, 이 공통 상태 계약을 대신하지 않는다.

## 0. 공통 제작 표본 (2026-09-02 이후)

앞으로 제작하거나 재제작하는 모든 캐릭터 선택 Live2D 상태, 즉
`idle`, `click`, `chest-click`, `confirm/preview`는 세린 Max 클릭 라투디의
런타임 cadence와 page layout을 공통 표본으로 사용한다.

- 최종 런타임 프레임 수: 정확히 `97`
- 프레임 간격: 정확히 `0.021`초
- 체감 재생률: 약 `47.6 fps` (`1 / 0.021`)
- 프레임 타임라인: `2.037`초, 사용자 표기 기준 약 `2.04`초
- 페이지 구성: `5x5` 네 페이지, 프레임 수 `25 + 25 + 25 + 22`
- 네 페이지 모두 같은 cell size, fixed transform, trim, import/filter 정책을
  사용하고 production renderer에서 전부 prewarm한다.

이 규격은 캐릭터별 연기, 포즈, 소품, 원화 또는 누끼 정책을 통일한다는
뜻이 아니다. 최종 런타임 cadence와 paging 계약만 통일한다. AutoSprite가
97프레임이 아닌 결과를 반환하면 AutoSprite-derived 프레임만 사용해
결정론적으로 97프레임을 구성하거나 재생성하며, hold/repeat로 체감 FPS를
속이지 않는다. 이전 `49 x 0.042` 및 `64 x 0.042` 프로파일은 기존 자산의
역사적 기록일 뿐 새 제작 표본이 아니다. 이 규격의 변경은 사용자의 새
명시적 지시가 있을 때만 허용한다.

## 1. 기본 상태 계약

세 모션은 서로 다른 초상화가 아니라 하나의 캐릭터가 같은 자리에서
이어지는 상태다.

```text
idle neutral -> click reaction / speech -> idle neutral
idle neutral -> chest-cover reaction / speech -> idle neutral
```

- idle은 첫 프레임과 마지막 프레임이 자연스럽게 이어지는 무한 루프다.
- click과 chest-click은 모두 승인된 idle 중립 자세로 시작하고 같은 중립
  자세로 끝나는 one-shot이다.
- "처음과 끝이 같다"는 것은 동작 전체가 같다는 뜻이 아니라, 양 끝의
  자세·실루엣·표정·입 상태·카메라·크롭·크기·몸 중심축·하단 절단선이
  같은 승인 중립 상태라는 뜻이다.
- `idleLast -> clickFirst`, `clickLast -> idleFirst`,
  `idleLast -> chestFirst`, `chestLast -> idleFirst`를 각각 따로 측정하고
  실제 런타임에서 재생한다. 한 seam의 수치로 다른 seam을 대신하지 않는다.
- 크로스페이드는 미세한 질감 차이만 완화할 수 있다. 잘못된 자세, 크기,
  위치 또는 실루엣 복귀를 감추는 합격 수단이 아니다.

## 2. 공통 시각 잠금

- 세 모션은 같은 승인 원화와 AutoSprite identity/framing anchor에서 출발한다.
- 얼굴, 체형, 머리, 복장, 피부, 장식, 손, 무기, 방패와 손잡이 연결이
  같은 캐릭터로 유지돼야 한다.
- 모든 프레임에 한 개의 고정 crop/scale/placement transform을 사용한다.
  프레임별 재중앙 정렬이나 크기 정규화는 금지한다.
- 반응 전환 중 캐릭터가 작아지거나 멀어지거나 화면 하단에서 뜨면 실패다.
  승인 idle의 apparent scale, body anchor와 bottom cutline을 그대로 유지한다.
- 상반신의 정확한 등신과 절단 위치는 캐릭터별 승인 원화가 정본이다.
  한미량의 현재 잠금은 5등신, 충분히 큰 얼굴, 허벅지가 하단에 접촉,
  무릎 비노출이다. 이를 다른 캐릭터에 자동으로 일반화하지 않는다.
- 라켓·방패 등 단단한 소품은 휘거나 녹거나 복제·소멸하지 않는다. 승인된
  손과 carry mode를 유지하며, 다른 모션 때문에 등에 메거나 손을 바꾸지 않는다.
- 원화에 없던 브라끈, 속옷선, 피부선, 옷 주름, 장식 또는 노출을 새로
  만들면 실패다.
- 최종 동작 프레임은 AutoSprite에서 생성한다. idle 몸 위에 손만 따로
  미끄러뜨리는 합성이나 고정 몸체 위의 부분 레이어 이동을 최종 모션으로
  사용하지 않는다.

## 3. 일반 라투디(idle)

- 중립 표정과 닫힌 입이 기본이다.
- 호흡, 눈 깜박임, 머리카락, 소매, 옷자락과 작은 장식에서 절제됐지만
  실제 재생에서 식별 가능한 움직임이 있어야 한다.
- 몸과 소품이 사실상 정지한 채 몇 픽셀만 흔들리는 결과는 재생성한다.
- 반대로 전신이 계속 크게 흔들려 클릭 반응보다 시끄러운 idle도 실패다.
- 루프 seam은 일반 인접 프레임 수준이어야 하며, 마지막에서 처음으로
  순간이동하거나 기계적으로 역재생되는 느낌이 없어야 한다.

## 4. 일반 클릭 라투디(click)

- 가슴 전용 판정 밖의 캐릭터 클릭에서만 재생한다.
- idle보다 분명한 한 가지 peak action이 있어야 한다. 몸통·어깨·표정과
  캐릭터의 대표 소품이 함께 반응해야 하며, 입만 움직이는 idle 복제본은
  실패다.
- 큰 동작도 `중립 -> 준비 -> peak/발화 -> 머리·천·장식 후행 -> 회복 ->
  중립`의 한 round trip 안에서 끝낸다.
- 클릭 때문에 카메라가 줌·팬하거나 crop, apparent scale, 하단 절단선이
  달라지면 실패다.

## 5. 가슴 라투디(chest-click)

- 표시된 가슴 hit region 안의 클릭은 일반 click보다 우선한다. 가슴 밖은
  일반 click으로 가며, 두 모션이나 음성이 동시에 시작돼서는 안 된다.
- 손·팔·들고 있는 방패 등으로 실제 가슴 부위를 가린다. 쇄골, 목 또는
  어깨만 가리고 가슴이 그대로 노출된 동작은 실패다.
- 손만 아래에서 위로 이동시키지 않는다. 어깨, 팔, 몸통, 얼굴, 시선과
  머리·옷의 후행이 하나의 AutoSprite 전신 반응으로 연결돼야 한다.
- 장비를 버리거나 갑자기 사라지게 하지 않는다. 한미량은 라켓과 방패를
  계속 쥔 상태에서 팔을 모으거나 방패를 끌어올리는 방식으로 가린다.
- 선정적으로 새 노출을 만들지 않는다. 승인 원화보다 옷이 벌어지거나
  속옷·끈이 새로 생기는 결과는 즉시 반려한다.
- 캐릭터별 연기는 복사하지 않는다.
  - 한미량: 얼굴이 붉어지고 수줍게 시선을 피하며, 절제된 움직임으로
    가슴을 가린다.
  - 세린: 얼굴이 붉어지면서 약간 뾰로통하고 화난 표정으로 가리되,
    오도방정을 떨거나 과장된 난동처럼 보이지 않게 한다.
  - 다른 캐릭터: 승인된 성격과 production record를 따른다. 한미량이나
    세린의 표정을 기본값으로 복사하지 않는다.

## 6. 음성 및 입모양

- 음성은 해당 one-shot이 실제로 시작될 때 한 번만 재생한다. hover,
  실패한 hit test, 일반 click fallback 또는 중복 입력에서 겹쳐 재생하지 않는다.
- 발화 전에는 입이 안정돼 있고, 들리는 음절 동안 여러 단계의 자연스러운
  열림·닫힘이 있으며, 대사가 끝난 뒤 입을 닫고 중립 표정으로 복귀한다.
- 최종 음성이 아직 없으면 generic short-speech window라고 production
  record에 명시한다. 음원이 들어오면 실제 길이·runtime delay·volume에
  맞춰 재조정하고 실메뉴에서 다시 검증한다.
- 프레임 수를 단순 hold/repeat해 느리게 만들어 부드러움을 잃지 않는다.
  모든 최종 상태는 §0의 `97프레임 x 0.021초` 표본을 따른다. 원본 프레임
  수가 다르면 AutoSprite-derived 시간축을 결정론적으로 97프레임에 매핑하고
  source/final 프레임 수와 매핑 방식을 production record에 기록한다.

## 7. 입력, hit region 및 커서

- 실제 화면 transform을 적용한 좌표계에서 가슴 hit region을 정의한다.
  원본 이미지 좌표를 그대로 써서 표시 위치와 판정 위치가 어긋나면 실패다.
- 우선순위는 `chest-click hit -> 일반 character click -> 배경`이다.
- one-shot 재생 중 재진입과 중복 음성을 막는다. 종료 후 idle 첫 중립
  프레임으로 복귀한 다음 다시 입력을 받는다.
- 상호작용 가능한 모든 캐릭터 라투디에 같은 만지려는 손 모양 hover
  cursor를 적용한다. 특정 캐릭터에만 적용하지 않는다.

## 8. 누끼, cadence 및 import

- 외곽 자글거림의 원인 분리, alpha/RGB 복원, compression/sampling A/B와
  승격 게이트의 정본은
  `docs/character_select_live2d_edge_stabilization_contract.md`다.
- 원화·motion matte·upscale·edge 처리는
  `.claude/skills/sprite-generation/SKILL.md` §2.4~2.5와
  `checklists.md` §0.4~0.6을 그대로 따른다. 시간축 외곽 작업은 특히
  §0.4e를 추가로 통과해야 한다.
- 투명 모서리, 모든 cell edge alpha 0, 내부 구멍, dark/light composite,
  머리카락·옷·금속 소품의 시간축 외곽 안정성을 검사한다.
- 흰색·녹색·마젠타·갈색 rim, 부식처럼 보이는 색 블록, 일정 프레임마다
  갈변하는 옷자락, 외곽 shimmer는 실패다.
- import 방식은 측정 결과로 결정한다. 일반 원칙을 이유로 이미 검증된
  캐릭터별 예외를 덮지 않는다. 한미량 상반신은 BPTC가 색 블록 shimmer를
  더했고 Lossless A/B가 개선을 증명했으므로 `Lossless + Linear + fixed
  transform + no mipmaps + paging/prewarm` 계약을 유지한다.
- 정지 montage만으로 승인하지 않는다. 실제 1920x1080 캐릭터 선택
  renderer에서 idle, 일반 click, chest-click과 네 seam을 모두 재생한다.

## 9. 제작 및 승격 순서

1. 현재 production consumer, 캐릭터 ID, idle/click/chest asset key와
   hit-region owner를 먼저 추적한다.
2. 승인 idle 원화·크롭·scale·bottom cutline·소품 carry mode를 수치와
   대표 프레임으로 잠근다.
3. idle을 먼저 승인하고, 같은 anchor로 일반 click을 만든 뒤 두 seam을
   통과시킨다.
4. 같은 anchor로 chest-click을 만들고 동작·표정·소품·음성을 승인한 뒤
   두 chest seam을 통과시킨다.
5. 누끼·edge·프레임 cadence·dark/light composite를 검사한다.
6. 런타임 hit priority, hover cursor, 재진입 방지, 음성 1회 재생을 focused
   smoke로 봉인한다.
7. 실제 production renderer의 전체 round trip을 시각 승인한 뒤에만
   runtime catalog와 기존 에셋을 최종 승격한다.

다음 중 하나라도 남으면 최종 승격하지 않는다: seam pop, 크기·위치 변화,
하단 부유, 잘못된 가슴 판정, 쇄골 가리기, 손만 움직이는 합성, 소품 변형,
새 의상선, 입모양/음성 불일치, 외곽 자글거림, 실런타임 미검증.

## 10. production record 필수 항목

- character/runtime ID와 세 surface의 실제 asset path
- AutoSprite asset/workflow/spritesheet ID 및 source hash
- 원화 anchor, fixed transform, trim, apparent scale와 bottom cutline
- frame count, grid, cell size, interval, min duration와 구성 방식
- 네 seam의 수치·contact strip·실재생 판정
- hit region 좌표계, click 우선순위, cursor와 re-entry 정책
- 음성 path/hash, 길이, delay, volume와 mouth window
- matte/edge/import/filter/mipmap/paging/prewarm 설정 및 A/B 근거
- dark/light preview와 실제 1920x1080 production renderer 캡처
- 거절 후보와 거절 사유, 남은 blocked/unverified 항목

## 11. 호란 v5 승인 타이밍 예외 (2026-09-06)

사용자가 승인한 `horan_click_max97_v5_chuckle`의 일반 클릭/선택 확정은
97개 원본 프레임을 순서대로 쓰되 F0–11 `.021`, F12–41 `.0336`,
F42–96 `.021`초로 재생한다. 총 2.415초, 사격 F12 `.252`초,
눈웃음 F42 `1.260`초로 간격 1.008초다. 다른 캐릭터·대기·가슴 클릭의
기본 cadence는 바꾸지 않으며 중복 프레임이나 보간 프레임을 만들지 않는다.

`CharacterSelectMotionConfigBuilder`가 `timing_phases`, `framing_rect`를
일반 클릭/confirm에 전달한다. `CharacterLivePreview`가 기존 timing helper로
프레임과 종료 시점을 함께 계산하고 복귀/취소 시 예외를 해제한다.
`CharacterLivePreviewSheetGeometry.fit_framed_region_rect`는 원화 기준 사각형을
대기와 같은 크기로 배치하면서 바깥 투명 FX 여백까지 그린다. 이 경우에만
preview 자체의 상단 클립을 풀고, 화면 경계 및 기존 하단 apron은 유지한다.
이는 프레임별 자동 정렬이나 머리/몸 부분 합성이 아닌 고정 affine 배치다.

근거와 실제 승격 여부는
`preview_outputs/horan_click_max97_v5_chuckle/finished_v1/`의 최종 기록을 따른다.

## 12. 호란 가슴 v6 승인 타이밍·연결 예외 (2026-09-06)

사용자가 `3.03초`로 선택하고 v6 연결 후보와 업스케일을 승인한 가슴 클릭은
97개 원본 프레임을 순서대로 `.03125`초씩 재생한다. 총 `3.03125`초이며
일반 클릭의 구간별 타이밍은 상속하지 않는다. 손을 올려 가리는 자세와
긴 눈웃음은 v6 검토 시 승인한 연기이며 이번 승격에서 새로 생성하지 않는다.

`chest_click_motion_framing_rect`는 일반 클릭 v5와 같은 원화 기준 고정
사각형을 전달한다. 프레임별 자동 확대·이동, 부분 합성, 추가 몽환광은 없다.
기존 대기와 일반 클릭 에셋·타이밍, 가슴 히트 영역 및 전용 음성 대기는
유지한다. 화면 입력은 반응의 로딩·재생·복귀 블렌드 동안 재진입하지 않아
최초 대기 상태의 복원 소유권을 보존한다.

최종 승격 여부와 실제 Vulkan/임포트 검증 근거는
`preview_outputs/horan_chest_max97_v6_neutral/upscale_v1/promotion_resume_record.json`
및 그 기록이 가리키는 최종 생산 기록을 따른다. 승인만으로 검증 완료로
간주하지 않는다.

## 14. 한미량 새 원화 B 상반신 세트 예외 (2026-10-04)

사용자가 새 원화 B(화면 왼쪽으로 살짝 튼 자세)를 고르고 세 모션을
승인했다(“좋다이걸로하자”). 런타임 ID는 그대로 `ufo_player`다.

- 대기: 승인 원화의 픽셀을 AutoSprite 대기 영상의 평활한 움직임으로 옮긴
  still-motion 시트다. 사용자의 “모션이 너무 빠름” 지시로 `194 × (1/60)`초,
  총 `3.233`초로 재생한다. 매 프레임의 색과 외곽이 원화에서 오므로 영상
  외곽 색이 기어 다니지 않는다. `5×5` 페이지 8개(`25×7+19`), 1024 셀.
- 일반 클릭·선택 확정: 같은 still-motion 방식은 반응 모션에서 왜곡이 심해
  기각됐다(“지금방식은 왜곡이 너무 심해지네”). 기존 영상 방식으로 만든다.
  연기는 방패를 휘두르며 외치는 첫 착지본(“너무 호전적이고 거친여자로보임”)과
  웃으며 라켓을 여러 번 휘두르는 v10(“놀이동산에 온것처럼 기뻐하는게 좀
  안어울림”, “동작도 너무빨라”)을 거쳐, 라켓을 한 번 힘 있게 휘둘러 어깨 위
  준비 자세를 잡고 자신 있게 말하는 v19로 정했다(“지금 딱 좋구만”). 원본
  97프레임 사이에 RIFE 반 칸 중간 프레임을 넣은 193프레임을 `1/48`초씩, 총
  `4.02`초로 재생한다(“프레임이 부드럽지못하네”). 라켓이 몸 반대편으로 한 번에
  건너가는 여섯 중간 프레임은 보간이 라켓을 잃어 직전 원본을 다시 쓴다.
  AutoSprite가 그린 휘두름 궤적은 지우고, 영상 끝에 닿은 프레임은 가장자리
  알파를 서서히 낮췄다. 휘두르는 라켓이 셀 밖에서 잘리지 않도록 셀을
  `1200×1024`로 넓히고 `click_motion_framing_rect`·`confirm_intro_framing_rect`로
  대기와 같은 몸 크기·위치에 고정 배치한다(§11과 같은 고정 affine 배치).
  선택 확정도 같은 시트라 전투 진입까지 원래 2.04초보다 약 2초 길어진다.
- 클릭 다듬기 v19b (2026-10-05): 사용자가 4K 화면에서 머리끝과 턱선의 누끼 결함을
  지적했다(“얼굴 , 머리카락쪽에만 누끼불량”). 같은 193프레임에서 머리 띠의 녹색
  잔색과 머리 안쪽의 밝은 청록 줄·하늘색 점을 걷어 내고(눈 영역 보호, 원화 복귀
  구간 F164~F192의 영상 비중만큼만 적용), 보간 프레임 F51 턱의 노란 구슬 무늬는
  다음 원본 F52 조각으로 바꿨다. 턱이 빈틈과 만나는 가장자리와 실루엣 전체를
  원화의 윤곽선 단면(검정, 어두운 물체색, 피부는 붉은 갈색)으로 다시 그렸고
  (“보풀제거가능?”, “더다듬을수도잇나”), 얼굴 피부 톤을 원화에 맞췄다(색차 약
  4.7에서 1.5 이하). 첫·마지막 프레임은 원화 그대로이고 프레임 수·간격·잘라내기·
  배치·음성은 v19와 같다.
- 가슴 클릭: 영상 방식 97 × `0.021`초(§0 기본), 1024 셀.
  2026-10-05 v2b: 같은 97프레임에 클릭 v19b와 같은 누끼 다듬기(머리 띠 녹색 잔색,
  턱선, 실루엣 전체의 원화식 윤곽선)를 적용했다(“가슴라투디도 누끼불량좀
  잡아야할듯”). 홍조 연기를 살리려고 피부 톤 보정은 넣지 않았다. 원화 이음 구간
  F0~F6과 F90~F96은 영상 비중만큼만 고쳐 첫·마지막 프레임은 그대로다.
- 이음매: 두 반응은 앞뒤 프레임을 원화 still-motion 프레임에서 서서히
  넘겨받는다. 첫 프레임은 대기 첫 프레임과 같은 픽셀이고, 마지막 프레임과
  대기 첫 프레임의 프리멀티 평균 절대차는 클릭 `0.08`, 가슴 `0.81`(0~255)이다.
- 누끼: 녹색 크로마 물리 언믹스 뒤 외곽 띠의 색상만 Lab a/b로 몸 안쪽
  기준색에 맞추고 밝기는 유지한다. 벼리 레시피의 외곽 전체 색 당기기는
  녹색 배경에서 어두운 외곽선을 지워 기각했다.
- 음성 지연: 클릭·선택 확정 `1.45`초(준비 자세에서 말하는 입), 가슴 `0.25`초. 가슴 판정 사각형은
  대기 그림 기준 `Rect2(0.2954, 0.3536, 0.3659, 0.1925)`다.
- import: §8의 한미량 `Lossless + Linear + no mipmaps + paging/prewarm`을
  유지한다.

이 예외는 한미량 상반신에만 적용한다. 다른 캐릭터의 97 × `0.021` 기본
규칙은 그대로다. 실제 승격·임포트·Vulkan 검증과 거절 후보는
`godot/assets/ui/character_live2d/han_miryang_b_upperbody_production_record.json`을 따른다.
