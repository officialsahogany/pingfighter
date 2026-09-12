# 산적 5.5등신 · 상반신 중심 v3

2026-09-12 최종 사용자 지시: **5.5등신, 상반신 위주**. 현재 작업 트리에 적용했으며 스테이징·커밋하지 않았다.

## 최종 표현

- 머리를 크게, 몸통을 짧게 잡은 5.5등신 캐릭터 설계로 다시 생성했다. 납품 이미지는 상투부터 허리띠까지의 상반신 크롭이며 다리·전신을 표시하지 않는다.
- 기본 팔짱 / 주먹을 든 협박 / 기본 포즈와 알파가 같은 그림자 3종. 상투·수염·호랑이 가죽과 기존 남성 산적 정체성, 깨끗한 애니 선화·셀 채색을 유지했다.
- 760×750 기준 인물 rect `(-52, 35, 572, 715)`. 얼굴·어깨·팔을 크게 표시하고 대화창 뒤에서 화면 하단까지 이어져, 떠 있는 크롭 경계가 드러나지 않는다. 별도 액자·중복 명판을 제거한 공용 대화창 배치를 유지했다.
- 산적 선택 화면의 내용 없는 오퍼 카드를 그리지 않는다. 전투 선택의 협박 대사에는 `sleeve_raised`, 승리/패배 대사에는 `closed_sleeve`를 명시했다. 대사 내용·보상·경제·전투 경로는 유지했다.

## 에셋과 재현

생성 도구: 내장 `image_gen`. 전체 프롬프트는 [prompts.md](prompts.md). v2 산적을 정체성, 현재 한미량 v47 정지화를 비율·스타일 참고로 제공했다.

런타임 경로 `godot/assets/sprites/tower/noncombat/sanjeok_npc/`:

- `sanjeok_portrait_closed_sleeve_55head_upperbody_imagegen_v3.png`
- `sanjeok_portrait_sleeve_raised_55head_upperbody_imagegen_v3.png`
- `sanjeok_portrait_shadow_55head_upperbody_imagegen_v3.png`

각 768×960 RGBA, 무손실·밉맵 없음. 비압축 GPU 메모리 합계 8.4375 MiB. 생성 원본은 `source/`, 기존 v1/v2는 보존했다.

오프라인 준비:

```powershell
./docs/art_candidates/sanjeok_anime_dialogue_v2/prepare_assets.ps1 -SourceRoot (Resolve-Path docs/art_candidates/sanjeok_55head_upperbody_v3).Path -Variant 55head_upperbody_imagegen_v3 -OutputHeight 960
./docs/art_candidates/sanjeok_anime_dialogue_v2/qa/verify_assets.ps1 -Variant 55head_upperbody_imagegen_v3 -ExpectedHeight 960 -ReportDirectory (Resolve-Path docs/art_candidates/sanjeok_55head_upperbody_v3/qa).Path
```

에디터가 재임포트했으며 3개 `.ctex` 존재와 source MD5 일치를 확인했다. `qa/import_receipt.json`에 SHA256과 임포트 영수증을 저장했다. 런타임 이미지 가공이나 draw 중 로드는 추가하지 않았다.

## 검증

최종 집계 **GREEN**. 아래 exit는 해당 PowerShell wrapper 호출의 실제 반환값이다.

| 검사 | exit | 결과/증거 |
|---|---:|---|
| 집중 스모크 4개 | 0 | `qa/smokes_final.txt`: PASS=4 FAIL=0 TOTAL=4. 산적 production 경로 287 checks, 태극노인·공용 대사 회귀 포함 |
| 접촉 7개 `.gd` 경고 | 0 | `qa/warnings_final.txt`: no GDScript warnings |
| 최종 headless load | 0 | `qa/headless_load_final.txt`: graceful shutdown + passed |
| 산적 windowed Vulkan | 0 | `qa/sanjeok_vulkan_final.txt`: `tower_sanjeok_visual: ok`, primary captures=8 |
| 공용 scripted-event Vulkan | 0 | `qa/shared_vulkan.txt`: `tower_scripted_event_visual_qa: ok`, 일반 NPC 폴백·그림자·명판·대사·결제 효과 유지 |
| 분리 배치 역방향 | 1, 의도한 RED | `qa/detached_reverse.txt`: 부착/중복 명판 단언 실패를 검출 |
| 경로 오타 역방향 | 1, 의도한 RED | `qa/path_reverse.txt`: `.png.typo` 등록 경로 실패를 검출 |
| 오프라인 픽셀 | 0 | `qa/asset_pixels.txt`: 매젠타 번짐 0, 기본/그림자 알파 불일치 0 |
| 접촉 diff 검사 | 0 | `git diff --check` |

두 역방향 변수는 각 테스트 프로세스에서만 설정하고 `finally`에서 원복했다. 역방향 후 최종 GREEN 스모크를 다시 실행했다. 초기 QA 도구의 없는 함수 호출 및 미연결 협박 포즈 검출 기록도 보존했으며, 수정 후 최종 실행이 위 결과다. 공용 NPC 렌더는 산적 전용 분기를 통과하지 않으므로 통과한 공용 캡처를 재사용했다.

모든 Godot 검증 wrapper는 `-AllowDuringPlay`, 검증된 BelowNormal 우선순위, 고유 로그를 사용했다. 기존 게임/에디터는 종료하지 않았다. 전체 nightly는 이번 범위에 포함하지 않았다.

검수한 실제 캡처:

- [기본 760×750](qa/sanjeok_revealed.png)
- [기본 2856×2151](qa/sanjeok_revealed_2856x2151.png)
- [기본 2020×1246](qa/sanjeok_revealed_2020x1246.png)
- [협박](qa/sanjeok_threat.png), [선택](qa/sanjeok_decision.png)
- [첫 등장](qa/sanjeok_shadow.png), [독백](qa/sanjeok_monologue.png), [결제](qa/sanjeok_pay_currency.png)

화면은 실제 Godot windowed Vulkan 프로세스의 production renderer와 SubViewport 픽셀 캡처다. 레이아웃 합성 미리보기가 아니다. 실행 중이던 게임은 이전 리소스를 보유할 수 있으므로 새 실행에서 변경을 확인한다.
