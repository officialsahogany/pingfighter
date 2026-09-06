# FB23-D c01 승격 검증

승인: 관제탑 `6f3bdc6ac`, 사용자 2026-09-07 승격 지시.
기준 `b13911a97`, 후보 커밋 `704bc7458`의 D2 4종/D3 5종을 동일 SHA-256으로 승격했다.
본 트리 편집·통합·푸시는 하지 않았다. D1은 별도 [6장 판정 자료](../../art_candidates/feedback23_d_gauge/README.md)다.

## 실제 화면

- [7로케일 실제 캡처 크롭](seven_locale_capture_crops.png)
- [초식 교체 760×750](accepted_c01/d2_ko_5_select1_760x750.png)
- [초식 교체 2020×1246 러시아어](accepted_c01/d2_ru_5_select1_2020x1246.png)
- [호버 0.5](accepted_c01/d2_ru_hover_2020x1246.png)
- [2층](accepted_c01/d3_ko_floor2_760x750.png) / [9층](accepted_c01/d3_ko_floor9_2020x1246.png)
- [receipt 253건·캡처 38장 목록](accepted_c01/receipts.json)

Node2D 실창에서 실제 perk overlay/flow renderer 진입점을 실행한 Vulkan/mobile 캡처다.
지도/전투 배경은 단색 판독용 fixture이며, 전체 게임 육안 QA로 해석하지 않는다.
일본어/중국어 제목은 NanumBrush를 선택하고 미포함 글리프는 기존 fallback을 사용한다.
기준 트리에 없던 `NanumBrushScript-OFL.txt`를
[공식 배포 원문](https://raw.githubusercontent.com/google/fonts/main/ofl/nanumbrushscript/OFL.txt)에서 동봉했다.
두 내보내기 프리셋의 `include_filter`에도 이 라이선스 경로를 등록했다. 내보낸 패키지 검증은 이번 범위에서 실행하지 않았다.
기존 번역 카탈로그에 없는 초식 고유명(예: 혼천흑창·천뢰진각)은 기존 한국어 fallback을 유지한다.
교체 모달 제목/새 초식 안내/키 안내의 es·pt-BR·ru 누락 9개 항목은 소유 카탈로그에 추가했다.

## 구현

- D2: 패널 원본 inner rect `(160,300,1650,360)`와 crop offset `(-63,-2)`를
  `runtime_perk_unlock_swap_layout.gd`가 소유한다. 3/5/6개 정사각 카드와 히트 rect는
  같은 계산 결과를 쓴다. 카드 크기는 내림하여 소수점 경계 이탈을 방지했다.
  긴 이름은 최대 2줄, 최저 9px에서 실제 폰트 폭을 검사한다.
- 선택은 승인 비트맵의 내부 금박 + 작은 알파 확산 4탭이며 draw_rect 외곽선이 없다.
  호버는 입력 소유자의 기존 좌표 콜백을 통해 0.5, 키/패드 이동은 호버 좌표를 해제한다.
  원형 아이콘은 boot source job이 준비한 실제 skill orb를 48점 원형 polygon으로
  클립한다. 비급 아이콘과 같은 ID인 혈영참도 교체 UI에서는 skill orb 경로를 쓴다.
- D3: 7로케일 최장 제목 폭을 층별로 프리웜해 고정 끝 장식과 가로 확장 중간을 조합한다.
  명판 3회 + 인장 1회 + 구름 3회 = 비트맵 7회. 지도 점선 예산에서 7회를 예약하여
  기존 1,536 상한을 유지했다(대표 지도 총 1,518회).
  인장은 c01의 98px 대비 0.85배, 아래 1/3이 명판 상단과 겹친다.
  구름 알파 0.87, cloud_2 포함 전부 명판 뒤에 그린다.
  금박 텍스트/먹 외곽선/카탈로그 알파 `0.16/0.78`은 유지했다.
  Batch E는 receipt `layout.batch_e_anchors`의 중심·인장 중심·명판 rect를 사용할 수 있다.
- 새 비트맵과 원형 skill texture는 프리웜한 CanvasTexture로 선형 필터를 지정한다.
  draw 경로에서 디스크 로드·이미지 마스킹·큰 캐시 생성은 하지 않는다.

## 검증 결과

```
FB23_D_QA_WRAPPER_OK exit=0 serious=0 captures=38 cases=253 priority=BelowNormal
gd_warning_scan: checked 12/12
Godot warning scan passed with no GDScript warnings.
[ApplicationQuitCoordinator] graceful headless shutdown complete
Godot headless load check passed.
agent harness verification: ok
```

D2: 2해상도×7로케일×3/5/6개×선택 2곳 = 84건.
D3: 2해상도×7로케일×12층 = 168건. 추가 실제 입력 좌표 호버 1건.
레거시 UI 회귀: swap layout/flow, modal input, unlock showcase/choice apply,
runtime perk gamepad navigation, Guardian Spring slot/prayer, battle overlay input
priority, battle intro first draw cache seal 모두 GREEN.
지도 회귀: floor reveal cloud contract, map overlay render, floor entry title production GREEN.
층 진입 production 씰은 2/3층 각 starts=1·duration=2.0·obscured=0,
7로케일 84제목·skip_count=2·hitch_count=4·RNG 불변을 보고했다.
해당 기존 씰은 종료 시 ObjectDB 누수 경고 1건을 냈지만 래퍼 PASS였다.
전체 nightly는 실행하지 않았다. CI/pre-push에 동일한 신규 smoke를 등록했다.

역방향은 드로어의 명시적 제거 fixture를 실제 생산 호출에 적용했다.
[D2 제거](reverse/swap_removed.txt)는 panel/card/selection receipt 누락, exit=1.
[D3 제거](reverse/floor_removed.txt)는 plaque/bitmap budget receipt 누락, exit=1.
최종 정상 경로를 다시 실행한 결과가 `accepted_c01/`이다.
픽셀 반증: D2 203,258px / D3 96,257px 변화(채널 차이 >8).
[해시·픽셀 보고](pixel_counterproof.json)는 `summarize_captures.py`로 재현한다.

프리웜 후 최초 크롬 CPU 제출 7.352ms, 최초 fixture draw 7.640ms,
253건 중 최대 fixture draw 15.394ms. 프리웜은 3.015초였다.
매 프레임 이미 존재하는 정상 battle snapshot을 모사하려고 fixture 최초 카탈로그 snapshot은
그리기 전에 만들었다(그렇지 않으면 78~174ms의 기존 snapshot 초기 비용이 포함된다).
이 수치는 새 크롬의 범위 측정이며, 독점 성능 레인·전체 게임 프레임 시간 인증은 아니다.

## 자산 및 재현

9개 source/candidate SHA 검증 후 `godot/assets/ui/feedback23_d/`로 복사했다.
별도 최소 프로젝트의 창 모드 에디터 임포트가 exit=0/serious=0으로 `.import` 9개와
`.ctex` 9개를 생성했다. 동일 res 경로·원본 해시를 확인하여 이 격리 트리에 복사했다.
전체 프로젝트 임포트 시도는 새 파일 처리 전에 장시간 대기하여 제가 띄운 프로세스만
종료했다. 런타임 파일은 9개 PNG+9개 sidecar, 생성 캐시는 커밋에서 제외한다.
각 이미지 최대 1,920×793 또는 1,241×1,145 이내의 정적 UI 자산이다.
2MP/파일 미만, mipmap 없는 lossless import를 이 배치의 크기 제한으로 삼았다.
9개 RGBA 원본 총량은 35,653,884바이트(약 34MiB)다.
후보 원본/알파는 기존 `docs/art_candidates/feedback23_d_*/` LFS에 유지한다.

```
godot/tools/run_feedback23_d_chrome_qa.ps1 -GodotExe <console.exe>
godot/tools/run_feedback23_d_chrome_qa.ps1 -GodotExe <console.exe> -ReverseSwap -OutputDir <scratch>
godot/tools/run_feedback23_d_chrome_qa.ps1 -GodotExe <console.exe> -ReverseFloor -OutputDir <scratch>
```

새 래퍼는 측정 플래그가 있으면 WAIT 후 재시도하고, AllowDuringPlay·BelowNormal·고유 로그·
finally 우선순위 복원을 적용한다. D1의 v1 유지/v2 판정 및 17경로 공용화는 아직 대기 중이다.
