# NR-7 rev2 근두운 문구 후보

상태: `review_pending`. 한국어·EN·ZH·JA·ES·PT-BR·RU 설명과 비급 detail을
문장체로 고쳤고, 근두운 `description_max_lines`를 7에서 8로 올렸다.
게임플레이 수치·상태·판정은 변경하지 않았다. 착지와 push는 관제탑 소유다.

## 기준과 격리

- 브랜치: `codex/smasher-nimbus-copy-rev2-20260914`.
- 기존 게이트: `C:/codex_gate_trees/mi_e_bf763d0_20260910` 재사용.
  NR-7 rev1 착지 `9135d8f01`을 확인한 뒤 시작 시점 본 트리 최신
  `a8e9a9cc3c26e7cade38378fc757b6dacf2e86c3`에서 분기했다.
- 마감 전 본 트리 재스냅샷: `43f99ace095d1a8c2967dc6b3713677df9323652`.
  이후 로딩 도움말·빠나몽 스킬 레일 커밋은 이번 접촉 파일과 겹치지 않는다.
- 본 트리 파일/index 미편집. 게이트의 상속 raw status 949건을 보존했다.
  기준 스냅샷: `D:/tmp/nr7_rev2_20260914/inherited_status.txt`.
- 후보 범위는 문구 파일 3개, 기존 smoke/실창 QA 각 1개, QA wrapper 1개,
  캡처 1개, 이 보고서로 총 8경로다. 신규 아트·import·캐시는 포함하지 않는다.

## 문구와 실측

최종 한국어 설명:

> 한미량이 구름을 타고 자유롭게 이동합니다. W/S로 오르내리며 초당 기력 30을 씁니다.
> 이동속도는 80% 오르고 방향전환은 30% 느려집니다. 비행 중에는 한령탄·건곤환문을
> 쓸 수 없고 공을 받아쳐도 기력을 얻지 못합니다. 구름 잔상이 공을 한 번 받아냅니다.
> S 더블탭으로 지상 중앙에 도술 착지하며 좌우 구름 파동이 공을 한 번 받아냅니다.
> A/D 더블탭으로 활공하며 활주 1회를 씁니다.

사용자 기준안의 의미를 유지하면서 `상승·하강하며 … 소모합니다`를
`오르내리며 … 씁니다`로 바꾸고, 잔상·파동 문장의 중복 수식을 덜었다.
수치 나열이나 `금지`, `전환 30% 지연` 같은 문장 조각으로 줄이지 않았다.
비급 detail도 `비급입니다`, `쓸 수 없습니다`, `씁니다`, `30초입니다`로 끝나는
문장으로 동기화했다. 번역은 비행 조작/소모, 속도/전환, 봉인/기력 획득 제한,
잔상, 도술 착지/파동, 활공의 순서를 유지하며 인접 문장을 합쳤다.
설명·비급 detail에 엠대시는 없다.

NR-16은 하드코딩한 7줄 wrap 대신 실제 `_build_tooltip_metrics`의 `desc_lines`를
검사한다. 예산 8, 무제한 wrap ≤8, 표시 문자열의 전체 원문 보존을 함께 단언한다.
한국어 모든 설명·detail 문장의 존댓말 종결과 전보체 회귀, 7개 로케일의 엠대시·문장
종결, 기존 봉인 초식 명칭·비행 중 조건·기력 획득 제한·30/80% 씰도 유지한다.

| 로케일 | 300px 패널 실측 줄 수 | 전체 원문 표시 |
| --- | ---: | --- |
| KO | 8 | true |
| EN | 8 | true |
| ZH | 6 | true |
| JA | 8 | true |
| ES | 8 | true |
| PT-BR | 8 | true |
| RU | 8 | true |

측정 조건은 production tooltip과 같은 fallback font 12px, 패널 300px,
좌우 padding 각 12px, 본문 폭 276px, scale=1이다. 처음 확장한 문장 중
예산을 넘은 언어는 문장을 정리한 뒤 다시 측정했다.

## 게이트

로그 루트: `D:/tmp/nr7_rev2_20260914/`. 아래 wrapper의 실제 exit를 확인했다.

| 게이트 | 결과 |
| --- | --- |
| `smasher_nimbus_ride_smoke` | `smoke_final2.log`, exit=0, `smasher_nimbus_ride_smoke: ok failures=0`, `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |
| 접촉 warning scan `-Paths` | `warning_final.log`, 접촉 GD 5개, 경고 0, exit=0. 마지막 ES 문장 정리 후 `warning_final2.log`로 locale 파일 재검증, 경고 0, exit=0 |
| Headless load | `headless_final2.log`, exit=0, `[ApplicationQuitCoordinator] graceful headless shutdown complete` |
| 실창 tooltip | `windowed_final.log`, exit=0, `smasher_nimbus_ride_windowed_qa: ok captures=1 copy_rev2`, Vulkan 760×750 |
| Diff | 접촉 파일 `git diff --check` 통과. 정확한 8경로 staging 후 `git diff --cached --check` exit=0 |

실창 관측: `tooltip_width=300.0 padding=12.0 font_size=12 lines=8 budget=8
untruncated=true`. [실창 캡처](qa/smasher_nimbus_ride_20260914/23_copy_rev2_tooltip.png)를
직접 열어 마지막 `활주 1회를 씁니다`까지 보이며, 본문·조작 행·미리보기 영역이
겹치지 않는 것을 확인했다. 캡처 후 마지막 ES 어휘만 명확하게 정리했고,
한국어 캡처 대상은 그대로다. 최종 7개 로케일 wrap은 그 이후 smoke 결과다.

## 7줄 되돌림 RED

새 씰의 검출력을 확인하려고 문구를 유지한 채 `description_max_lines`만 7로
되돌렸다. `red_budget7.log`, wrapper exit=1:

```text
NR-16 RED locale=ko drain30=true old40=false no_gain=true wrap300_padding24_lines=8 budget=7 untruncated=false
NR-16 RED locale=en drain30=true old40=false no_gain=true wrap300_padding24_lines=8 budget=7 untruncated=false
smasher_nimbus_ride_smoke: FAIL failures=8
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

6개 로케일에서 실제 잘림을 검출했고 ZH도 선언 예산 8 계약을 검출했다.
8로 복원한 최종 GREEN은 위 로그로 확인했다.

검증 wrapper의 `-AllowDuringPlay`, BelowNormal, 고유 엔진 로그 및 finally 복원을
유지했다. 사용자 게임·에디터 종료나 headless import는 수행하지 않았다.
실창 종료 로그에는 기존 QA에도 있던 `Leaked instance` 진단이 남는다
(이전 NR-7 `windowed_final2.log` 50건, 이번 39건). wrapper 판정은 exit=0이며
이번 문구 변경으로 전체 프로젝트 종료 진단까지 해결했다고 주장하지 않는다.
전체 CI/pre-push·nightly 전수는 이번 요청 범위가 아니며 실행하지 않았다.
