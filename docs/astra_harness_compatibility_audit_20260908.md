# GPT-6 Astra와 환격전 사용자 하네스 적합성 조사

조사일: 2026-09-08 KST. 조사 대상은 `D:\main\bosspong`의 현재 작업 파일이다.
관찰한 HEAD는 `9f7bcf023744207984f9709e8fc7436a3d17810f`이며, 아래 판정은
커밋 상태만이 아니라 미커밋 지침을 포함한다. 조사 전에 이미 `AGENTS.md`,
운영 자세·하네스 유지보수 문서, 하네스 검증기가 수정 상태였다.

§1–§5는 조사 시점 기록이다. 이후 구현·커밋과 추가로 확인한 자산 계약은
§6에 구분한다. 특히 팔자윷의 32px 복원 이력은 최초 규격 대조 이후 발견했다.

**판정: 환격전에는 Astra의 작업을 방해할 수 있는 지침 충돌과 과도한 절차가
실제로 있다. 우선순위는 현행 제작 계약을 담은 원본 WIP의 보존·착지,
정규화 기반 미러 정책, 권한 표현 정리, 명시적 검증 면제 목록이다.
프로젝트 안전장치 전체를 제거할 근거는 없다.**

이번 조사는 공식 문서 확인, 로컬 설정의 비밀이 아닌 필드 확인, 지침·실행
스크립트의 정적 대조, 기존 하네스 검증기 실행으로 이루어졌다. Astra의
동일 작업 A/B 실행은 하지 않았다. 따라서 지침 불일치는 확인 사실이지만,
완료 시간·토큰·정답률의 손익과 개선 비율은 아직 측정하지 않았다.

## 1. 공식 설명이 뒷받침하는 범위

Astra 공식 가이드는 AGENTS·스킬의 불명확하거나 충돌하는 지침에 더 민감할
수 있고, 작은 코드 작업에서 필요한 범위보다 넓게 검증할 수 있다고 설명한다.
지침 감사와 작업에 맞는 검증 범위 조정을 권한다.
[OpenAI Astra 가이드](https://developers.openai.com/api/docs/guides/latest-model)

동시에 OpenAI는 간결한 프로젝트 지침, 필요할 때 읽는 스킬, 린터·훅 등으로
프로젝트 규칙을 유지하도록 안내한다. 사용자 하네스를 일괄 삭제하라는
설명으로 해석할 수 없다.
[OpenAI 맞춤 설정](https://learn.chatgpt.com/ko-KR/docs/customization/overview)

여기서는 모델의 학습된 문제 해결 능력, Codex의 도구 실행·권한·작업 지속
환경, 저장소의 AGENTS·스킬·검증 스크립트를 구분한다. 이번에 직접 조사한
핵심 대상은 마지막 계층이다. 공개 설명으로 Codex 내부 구현 전체나 이
저장소에서의 순 성능 향상을 확인한 것은 아니다.

## 2. 확인된 문제와 우선순위

### P1 — Codex 스킬 사본이 현재 원본과 다른 제작 계약을 전달한다

현재 세션의 스킬 목록은 `.agents/skills/`를 가리킨다. 저장소가 지정한
원본은 `.claude/skills/`다. 두 경로의 실제 파일을 비교했다.

| 항목 | Codex 사본 | 원본 | 근거 위치 |
| --- | --- | --- | --- |
| 새 캐릭터 선택 Live2D | 49프레임, 프레임당 0.042초를 기본으로 기술 | 97프레임, 0.021초, 5×5 페이지 4개를 현재 공통 계약으로 기술 | sprite SKILL 사본 451–486행, 원본 445–491행 |
| 한미량 상반신 import | 큰 시트에 VRAM 압축을 요구 | 압축 shimmer A/B에 따른 Lossless 예외 명시 | sprite SKILL 사본 465–469행, 원본 461–468행 |
| Godot 액티브 아이콘 | 32·64px 픽셀아트, 회화적 음영 금지 | 1024px 생성 원본에서 256px 투명 일러스트 제작 | item SKILL 사본 268–302행, 원본 270–319행 |

파일: [sprite 원본](../.claude/skills/sprite-generation/SKILL.md),
[sprite 사본](../.agents/skills/sprite-generation/SKILL.md),
[item 원본](../.claude/skills/item-generation/SKILL.md),
[item 사본](../.agents/skills/item-generation/SKILL.md).
HUD SKILL 두 파일의 해시는 일치했다.

이는 단순 중복이나 긴 문서 문제가 아니다. 사본을 성실하게 따르면 현재
제작 기준과 다른 결과를 만들 수 있다. 실제 실패 자산이나 재작업 시간까지
이번에 추적한 것은 아니다. 루트의 원본 우선 지침을 제대로 적용하면 피할
수 있지만, 매번 모델이 충돌을 발견하고 재해석하게 하는 구조 자체가 불필요하다.

교차 리뷰 후 런타임을 대조했다. [character_select_data](../godot/scripts/ui/character_select_data.gd)
25–57행은 한미량 우측 전신에 `swaytap97_autosprite_v10`을 연결하고,
5×5 페이지의 `25 + 25 + 25 + 22`, 97프레임, 0.021초를 선언한다.
한미량 중앙 클릭·확정 경로도 1145–1150행과 1199–1204행에서 각각
97프레임·0.021초·최소 2.04초 및 후속 trim을 선언한다. 두 표시 경로를
동일 자산으로 혼동하지 않았다. `97 × 0.021 = 2.037`이다.
[v10 제작 기록](../godot/assets/ui/character_live2d/han_miryang_fullbody_cloud_c02_tucked_anchor_swaytap97_autosprite_v10_production_record.json)에도
같은 페이지·케이던스 및 과거 런타임 승격 기록이 있다. 이번에는 새 렌더를
실행하지 않았다.

해당 데이터 파일의 `Rect2` 113개에서 숫자 표기를 정규화해 검색한 결과,
옛 `Rect2(128, 27, 797, 970)`은 0건이다. 따라서 사본의 한미량 49프레임·
7×7·일괄 2.10초·옛 trim 블록은 회수 대상이 아니다. 다만 다른 캐릭터의
기존 경로에는 49프레임·2.10초가 남아 있다. 이를 모두 폐기된 런타임 값으로
취급하거나 기존 자산 전체가 97프레임으로 전환됐다고 주장하지 않는다.

[아이템 매니페스트](../godot/assets/sprites/items/active_item_hq_collection_manifest.json)는
1024px 생성 원본·256px RGBA·회화적 한국 판타지 스타일을 선언하며,
[액티브 카탈로그](../godot/scripts/items/active_item_catalog.gd)도 `hq_v1` 경로를
직접 사용한다. 최초 조사에서 디스크의 hq_v1 PNG는 35장, 미추적 매니페스트의
등록은 34개였다. 그러나 **추적된 PNG 34장과 매니페스트 34개는 구성원이
다르다.** 다음 구분은 후속 Git 이력 확인과 사용자 정정을 반영한다.

| 대상 | 조사 시점 상태 | 정합 결손의 귀속 |
| --- | --- | --- |
| `mystic_dice` | 커밋된 32px PNG와 전용 검사·QA | 착지된 예외를 미추적 매니페스트가 기록하지 않음 |
| `lucky_pouch` | 커밋된 256px PNG | 미추적 매니페스트의 등록 누락 |
| `grenade_icon_hq_v1.png` | 미추적 후보 | 출하 목록에 혼입; 별도 착지 판단 필요 |

팔자윷은 `b67f8ca5c`에서 32px로 **복원**됐으며 전용 스모크와 QA 래퍼가
함께 착지했다. 복원 사유는 커밋 본문에 없으므로 추측하지 않는다.
이는 대등한 두 계약의 충돌이나 출하된 PNG의 규격 위반이 아니다.
미추적 명세와 검사가 착지된 예외를 누락한 것이다.

`retired_exclusions`의 `strange_vial`은 대응하는 `strange_vial_icon_hq_v1.png`의
부재와 일치하므로 결함이 아니다. 새 제작 기준의 채택은 추적된 HQ PNG
34장 중 33장이 256px라는 사실로 뒷받침된다. 팔자윷의 의도된 예외를
전환 미완료 결함으로 계산하지 않는다. 이 절은 조사 시점 상태이며, 명세와
검사의 후속 수정은 §6에 구분한다.

사본에만 남은 내용도 세 스킬 트리의 Markdown 전체를 한 번 비교했다.
UTF-8 BOM·줄바꿈·행 끝 공백을 정규화하고, 삭제/교체된 사본 측 행만 세었다.
이 정의에서는 리뷰의 178줄이 아니라 아래 118줄이며, 같은 비교 범위에서
사본에만 존재하는 Markdown 파일은 없었다.

| 차이 파일 | 사본 측 행 수 | 확인 결과 |
| --- | ---: | --- |
| sprite SKILL | 35 | 메타데이터 재서술, 옛 케이던스·trim, 후속 import 예외로 대체된 규칙 |
| sprite checklists | 19 | 옛 예시·hold 확장 기준이 97프레임 기준으로 교체됨. seam·출처·prewarm·실제 QA 계약은 원본에 유지 |
| item SKILL | 49 | 옛 픽셀아트 크기·스타일·알파 임계값을 새 액티브 기준으로 교체. 패시브·전설 계열 예외는 유지 |
| active_icon_prompt | 15 | 옛 크기·표현·저장 경로 교체. 실루엣·배경·기존 파일 보호는 유지 |

이번 범위에서 별도로 원본에 회수해야 할 유효한 사본 전용 계약은 발견하지
못했다. 차이의 행 수를 회수해야 할 계약 수로 해석하지 않는다.

권고 순서를 정정한다. 먼저 `.claude/skills/`의 원본 WIP와 참조 문서를
현재 사용자 승인 범위에 따라 함께 검토·착지한다. 그다음 원본에서 미러를
생성하는 정책을 결정하고 메타데이터·참조 파일까지 정규화 후 비교한다.
미러 동등성에 바이트 해시를 고정하는 방식은 쓰지 않는다. 두 트리를
수작업으로 따로 고치는 방식은 피한다.

### P1 — 작은 작업에도 큰 작업의 반증·완료 절차가 기본 적용된다

[운영 자세 문서](agent_operating_posture.md) 10–28행은 이전 Claude 모델의
행동 비교를 근거로 쉬운 작업에도 같은 엄밀성을 기본값으로 삼고, 통과한
테스트에 임시 버그 토글·실패 확인·복구·재통과를 요구한다.
[AGENTS](../AGENTS.md)의 Build, test, and commit gates도 정방향·부정 경로,
headless load, warning scan, 가시 변경의 실제 렌더를 규정한다.

버그 수정, 저장·경제 상태, 공용 런타임, 자산 전환에서는 중요한 검증이다.
반면 문서 수정, 단순 라벨 변경, 이미 같은 불변식이 검증된 작은 수정에도
동일 절차를 반복하도록 읽힐 여지가 있다. `.gd` 편집마다 검사를 요구하는
표현도 완성된 변경 단위와 중간 편집 단위를 구분하지 않는다.

이 문서의 모델 비교는 도구 사용 빈도 등 과거 관찰 지표다. Astra에서 각
절차를 켜고 끈 실험이나 동일 작업의 품질·시간 비교가 아니므로, Astra에도
동일한 기본값이 최적인 근거가 되지 않는다.

권고: 새 검증 등급표를 추가하기보다 기본 게이트를 유지한 채 면제 조건을
짧게 열거한다. 읽기 전용 조사·문서만 바꾼 작업은 런타임 smoke/load/render
대상이 아니며, 이미 유효성이 입증된 검사를 매번 새 mutation으로 재증명할
필요는 없다. 신규 버그 방지 계약의 부정 경로와 저장·경제·공용 런타임·자산
전환의 해당 게이트는 유지한다. 필요한 검증이 끝난 뒤 재실행하려면 새
변경·실패·미해결 의심이 있어야 한다. 이는 후속 지침 수정안이며 이번 조사에서
활성 검증 정책을 바꾸지는 않았다.

### P2 — 커밋 권한과 실행 담당자를 혼동할 수 있는 표현이 남아 있다

루트 Work posture는 사용자 승인 없는 커밋을 금지한다. 반면 sprite 원본
21–26행과 73–90행은 현재 구현 에이전트가 최종 커밋까지 담당하고 AGENTS를
이전 불변식의 연속성 참조로 설명한다. 사본에도 같은 취지의 표현이 있다.

구현 담당자를 정하는 규칙이 자동 커밋 승인으로 읽힐 필요는 없다. 하지만
권한과 담당 범위를 명시적으로 분리하지 않아 불필요한 질문이나 범위 확장의
원인이 될 수 있다. 실제 무단 커밋 사건을 확인한 것은 아니다.

권고: 루트 Work posture의 커밋·푸시·자격증명 회전·이력 재작성을 묶은
한 문장을 분리하고, 각 동작은 기존 사용자 승인 범위를 따른다고 명시한다.
구현 담당자 지정이 자동 커밋 권한을 부여하지 않도록 sprite 지침의 표현도
정리한다. 이미 받은 승인을 다시 요구하는 규칙으로 바꾸지는 않는다.

### P2 — 본문 전체를 읽게 되는 스킬과 대형 참조 문서

| 파일 | 측정 크기 |
| --- | ---: |
| 루트 AGENTS | 12,132 bytes |
| 전역 개인 AGENTS | 534 bytes |
| 운영 자세 | 12,273 bytes |
| sprite SKILL 원본 | 108,429 bytes |
| runtime traps 본문 | 318,611 bytes |
| port architecture | 339,997 bytes |
| module ownership ledger | 824,210 bytes |
| item runtime checklist | 141,426 bytes |
| character skill/perk checklist | 138,170 bytes |

루트와 전역 AGENTS는 합계 약 12.4 KiB로 기본 32 KiB 한도보다 작다.
루트 잘림이 현재 주된 문제라는 증거는 없다. 문서 파일 크기는 입력 토큰
수나 매 턴 자동 로드량이 아니다. CLAUDE 규칙 전체가 Codex에도 자동으로
실리는 것으로 계산하지 않았다. 공식 로딩 설명도 참고했다.
[OpenAI AGENTS 로딩](https://learn.chatgpt.com/docs/agent-configuration/agents-md)

문제 후보는 선택된 SKILL 본문을 크게 읽게 되는 구조, 대형 문서의 필요한
절을 찾기 어려운 구조다. 현재도 원본 라우팅, GRT 앵커, 비활성 archive 등
유용한 분리가 있으므로 이를 유지하면서 개선할 수 있다.

권고: 스킬 입구에는 적용 조건·현재 계약·관련 절 찾는 경로를 두고,
걷기/공격/Live2D/누끼의 세부 절차를 필요한 때 읽는 참조로 분리한다.
소유권·아키텍처는 기능별 빠른 색인과 안정 앵커를 우선한다. 바이트 수만
줄이기 위해 중요한 규칙을 삭제하거나 루트 한도를 높이는 작업은 우선하지 않는다.

### P2 — 검증기가 통과해도 지침의 의미 충돌은 남는다

기존 `tools/verify_agent_harness.ps1` 실행은 종료 코드 0과
`agent harness verification: ok`로 끝났다. 포함된 순수 PowerShell guard
fixture는 free/foreign/owner/empty 및 우선순위 복원을 통과했다. 출력의
PID 424242는 fixture의 가상 값이다. 실제 Godot를 실행한 결과가 아니다.

그러나 검증기는 sprite·item 본문을 `.claude/skills/`에서 읽으며, 현재
`.agents/skills/` 본문과의 동등성을 검사하지 않는다. 따라서 위 불일치와
검증기 GREEN이 공존했다. 또한 137–159행 등은 정확한 제목·문장 문자열을
요구한다. 다른 표현으로 같은 정책을 유지해도 검사 수정이 필요할 수 있다.

권고: 동작·경로·계약 버전의 검사를 우선하고, 필수 문자열 검사에는 실제
참조 소비자가 있는지 구분한다. 형식·구조 검사의 GREEN을 에이전트 작업
효율이나 지침 의미의 일관성 검사로 확장 해석하지 않는다.

## 3. 유지할 가치가 확인되는 구조

- 변경 중인 다른 작업 보호, 좁은 staging, 사용자 세션 보존은 모델 능력과
  별개인 작업 권한·환경 규칙이다.
- Godot와 동결된 Python의 경계, 저장 호환 식별자, 현행 스테이지 매핑,
  실제 소유 모듈 안내는 프로젝트 지식이다.
- 공유 RNG, 해제되지 않는 FX·오디오, loading/prewarm, 실제 Vulkan 검증은
  모델의 자기 확신을 외부 증거로 대체하는 장치다.
- focused smoke, warning의 `-Paths`, 오류 종료와 최종 마커 확인은 유용하다.
  스모크 래퍼는 `-Tests`가 비어 있으면 전체 `*_smoke.gd`를 고른다. 현재
  작업 폴더에 1,886개가 있으므로 국소 작업에는 명시적 선택이 중요하다.
  이 수는 추적된 CI 목록이나 실제 실행 완료 수가 아니다.
- 현재 표준 smoke/warning/load 래퍼는 `-AllowDuringPlay`를 이미 선언한다.
  비편집기 게임 실행만으로 일상 검증을 미뤄야 한다는 옛 결론은 현재 규칙이
  아니다. 단독 성능 측정 레인 예약과 편집기 import 충돌은 별도 조건이다.
- 열려 있던 [자동저장 선행 조사 보고서](tower_run_autosave_resume_prereq_audit_report.md)
  11행은 정적 조사에서 게임 검증을 실행하지 않았다고 명확히 구분한다.
  모든 조사에 일률적으로 런타임 검증을 수행한 환경이라고 단정할 수 없다.

## 4. 교차 리뷰 후 실행 우선순위와 후속 실험

1. 사본 전용 내용의 회수 필요성 검토: 위 정규화 대조로 완료. 한미량의
   옛 값 세 가지를 복원할 필요가 없고, 추가 회수할 계약도 찾지 못했다.
2. 원본 WIP의 검토·착지: sprite SKILL과 checklists, item SKILL과
   active_icon_prompt를 각각 참조 관계에 맞춰 함께 다룬다. 현재 Git diff는
   sprite SKILL `+239/-16`(합계 255줄), item SKILL `+80/-49`(129줄),
   checklists `+202/-10`, active_icon_prompt `+29/-15`다. 이는 사본 비교와
   다른 기준이다. 이번 보고서 수정은 이 WIP의 커밋이나 착지를 수행하지 않았다.
3. 미러 정책 결정: 원본에서 생성하고 정규화된 내용으로 비교한다. 바이트
   해시 핀을 새 동등성 계약으로 도입하지 않는다.
4. AGENTS의 묶인 승인 문장을 분리하고, 스킬의 담당·권한 표현을 정리한다.
5. 검증 경량화는 추가 등급표 대신 명시적 면제 목록으로 작성한다.

먼저 잘못된 사본과 권한 충돌을 바로잡는 작업을 절차 경량화와 분리한다.
이후 A는 일관된 현행 절차, B는 같은 프로젝트 계약·안전장치·최종 합격
기준을 유지하되 반복·일률 절차를 줄인 지침으로 비교한다.

읽기 전용 조사, 작은 UI 수정, 알려진 런타임 버그, 저장·복원처럼 서로 다른
유형을 고정한다. 같은 시작 파일, Astra 버전·reasoning effort, 도구·권한,
캐시·측정 부하를 사용하고 새 세션에서 실행 순서를 교차해 반복한다.
전역 설정 파일에는 `gpt-6-astra`와 `xhigh`가 있었지만, 앱의 세션별 재정의
까지 확인한 것은 아니다. 모델 설정 변화와 하네스 효과를 섞으면 안 된다.

측정할 항목은 완료 시간, 입력·출력 토큰, 도구 호출, 사용자 개입 횟수,
재작업, 읽은 지침 분량, 독립 평가자의 기능 합격률과 범위 위반이다.
검증을 덜 해서 빨라진 결과와 같은 품질로 빨라진 결과를 구분한다.
측정 전에는 “몇 % 느리다”, “없애면 더 잘한다”는 결론을 내리지 않는다.

## 5. 조사 실행과 변경 범위

최초 조사에서 핵심 파일의 해시는 파일 크기를 잰 뒤 다시 확인했으며 각
파일의 전후 값이 일치했다. 아래 값은 당시 작업 파일의 SHA-256 앞 16자리다.
감사 시점의 출처 식별 자료이며 미러 동등성이나 CI의 바이트 해시 핀이 아니다.

| 파일 | SHA-256 prefix |
| --- | --- |
| AGENTS | `0A1E9FEA31B73003` |
| 운영 자세 | `6C4C25F344E1F83D` |
| sprite 원본 / 사본 | `C6DA4910E70967F9` / `B0B49A9B21D17CCB` |
| item 원본 / 사본 | `E5A9B03D0C4BF8FA` / `C03D5E2807F98088` |
| harness verifier | `1B382149BB73ED8A` |

하네스·스킬·런타임 코드는 수정하지 않았다. 조사 보고서만 추가했다.
커밋·푸시·워크트리 생성·사용자 프로세스 종료·Godot import는 수행하지 않았다.
교차 리뷰 후 보고서만 수정하면서 런타임 선언·매니페스트·PNG 크기 및
정규화된 사본 차이를 추가 대조했다. 위 하네스 GREEN은 최초 조사 실행
결과이며 이번 보고서 수정 뒤 새로 실행한 결과로 표시하지 않는다.
공식 설명과 현재 파일·기존 검증기 결과에 근거한 감사이며, 모델 A/B 실험이나
게임 기능·렌더·성능 검증의 완료 보고가 아니다.

## 6. 구현 결과와 자산 후속 작업 (2026-09-08)

### 하네스 변경 착지

- `27c8c3dbb`: 원본 sprite SKILL·checklists, item SKILL·active_icon_prompt와
  필수 참조인 캐릭터 선택 Live2D 상호작용·엣지 안정화 문서를 함께 커밋했다.
- `fd06aa4c1`: 원본에서 미러를 생성하는 도구·회귀 검사·CI 연결,
  AGENTS와 sprite 스킬의 권한 표현, 운영 자세의 검증 면제 목록을 커밋했다.
  기존 저장공간·나이틀리 관련 미커밋 변경은 이 커밋에 포함하지 않았다.
- 원본과 실제 미러 64개 파일의 정규화 비교가 통과했다. UTF-8 BOM과
  줄바꿈만 동등하게 취급하며, 수치·문구·들여쓰기·Markdown hard break와
  바이너리 바이트는 보존한다. 미러 전용 파일은 삭제하거나 덮어쓰지 않고
  생성 전에 실패한다. CI는 빈 미러를 생성한 후 검증한다.
- 원본 불일치 상태에서 전체 하네스가 실제 변경 파일 5개를 검출하고
  exit 1로 실패했다. 재생성 후 행동 테스트 10개와 전체 하네스가 exit 0,
  `agent harness verification: ok`로 통과했다.
- 스테이징 트리 `424942cecf2b1572018d39cabb8203955bbefa45`에서 검증 입력만
  추출한 스냅샷에서도 미러 생성·행동 테스트·전체 하네스가 통과했다.
  첫 추출에서 빠뜨린 루트 문서 3개는 같은 트리에서 보충한 후 재검증했다.
  다른 미커밋 WIP를 가져와 통과시킨 결과가 아니다.
- sprite 스킬의 형식 검사와 `git diff --check`가 통과했다. Windows 기본
  cp949에서 형식 검사기가 UTF-8 문서를 읽지 못한 문제는 `py -3 -X utf8`
  실행으로 해소했다. 임시 폴더 접근이 필요한 회귀 검사는 허용된 실행
  권한에서 검증했다. Godot 런타임·렌더·성능 A/B는 이 하네스 변경의
  검사로 실행하지 않았으며, 시간·토큰 개선율은 아직 주장하지 않는다.

### 자산 후속 정정: 착지된 결정과 미추적 WIP의 권한 구분

`lucky_pouch`의 실제 소유자는
`runtime_perk_overlay_renderer.gd`의 `SHOP_LUCKY_POUCH_ICON_PATH`,
`_prewarm_shop_lucky_pouch_icon()`, `content_kind == "capsule"` 표시 경로다.
`feedback17_y_approved_icon_wiring_smoke.gd`도 이 상점 그림을 검증한다.
매니페스트 `items`에 등록하고 `non_active_assets`로 상점 전용 용도·소유자·
256px 규격·검사 경로를 명시했다. 여기서 `items`는 PNG 자산 등록이며,
상점 그림을 액티브 인벤토리 아이템으로 새로 생성한다는 뜻이 아니다.

팔자윷은 추가 조사에서 기존의 명시적 32px 계약을 발견했다.
`docs/mystic_dice_paljja_yut_rebrand_codex_handoff.md` §2.1과
`b67f8ca5cad8ffed7c5656eaceb0a37d4d6899fd`의
`fix(item): restore Fate Yut 32px icon contract`가 그 근거다.
현재 `mystic_dice_active_item_smoke.gd`는 임포트된 텍스처 크기가 아니라
실제 PNG 바이트를 읽어 32×32를 요구한다. 일괄 256px를 요구하던
매니페스트와 컬렉션 스모크는 모두 미추적이었다. 앞서 이를 대등한 선택지로
제시한 설명은 잘못됐다. 사용자는 2026-09-08에 **32px 예외 유지**와
매니페스트·컬렉션 검사 수정 방향을 명시했다. PNG, 전용 32px 단언,
전용 QA 래퍼는 그대로 보존한다. 미추적 WIP가 착지된 복원 결정을
무효화하지 않도록 스킬과 프롬프트에도 예외 우선 경로를 연결했다.

`grenade`는 현재 HEAD의 `ActiveItemCatalog.GRENADE_ICON_PATH`가 이미
`res://assets/sprites/items/pokhwatan_icon_imagegen_v1.png`를 사용하고,
`active_item_pokhwatan_rebrand_smoke.gd`에도 그 경로가 명시돼 있다.
미추적 HQ 후보를 이번에 승격할 근거가 없으므로 등록에서 제외하고
`unlanded_candidates`에 현재 출하 경로와 함께 기록했다. 후보 파일은 삭제하지
않고 미추적 WIP로 보존한다. 후보가 없는 깨끗한 체크아웃에서도 검사가
성립해야 하며, 후보의 존재 자체는 등록·착지 근거가 아니다.

최종 등록 대상은 **추적된 HQ PNG 34장과 동일한 집합**이다. 구성은
256px 33장과 팔자윷 32px 1장이며, 상점용 `lucky_pouch`가 포함된다.
`strange_vial`의 은퇴와 HQ PNG 부재는 계속 일치한다.

### 자산 명세·검사 검증 결과

- 수정 전 컬렉션 스모크는 exit 1, `PASS=0 FAIL=1 TOTAL=1`이었다.
  팔자윷을 256px로 요구했고 32px 이미지의 255번 좌표를 읽는 경계 오류를
  냈으며, 폭화탄의 착지된 아이콘 경로도 낡은 HQ 후보 경로로 오판했다.
- 수정 후 팔자윷 예외 키를 임시로 제거한 반증은 실제 PNG 32px와 기본
  256px의 불일치를 검출해 exit 1로 실패했다. `lucky_pouch` 등록을 제거한
  반증도 등록 수·상점 자산 등록·미등록 PNG 검사에서 exit 1로 실패했다.
  각 반증 후 원래 명세를 복구했다.
- 최종 focused wrapper는 컬렉션, 팔자윷 전용, 승인 아이콘 배선의 3개
  스모크에서 `PASS=3 FAIL=0 TOTAL=3`, exit 0을 기록했다.
- 변경한 컬렉션 `.gd`의 focused warning scan과 정상 종료 마커를 요구하는
  headless load가 exit 0으로 통과했다. 전체 하네스, 미러 64개 파일 비교,
  생성기 행동 테스트 10개, item 스킬 형식 검사도 통과했다.
- 컬렉션 스모크를 CI와 pre-push의 동일 위치에 추가했다. 명세·스모크·UID와
  두 호출부는 함께 착지하며, 스모크 파일명으로 nightly 전체 수집에도 포함된다.
- 불변 Git 트리의 focused 인벤토리 검사는 변경 전 HEAD `4169984c9`에서
  440개 중 8개 누락, 이번 스테이징 트리에서 441개 중 **같은 8개 누락**으로
  exit 1이었다. 두 목록의 순서는 일치하고 새 컬렉션 스모크는 트리에 있다.
  기존 결손은 `battle_fx_map_boundary`, `battle_fx_scope_contract`,
  `character_select_live2d_touch_cursor`, `mika_hanmiryang_fullmotion_runtime`,
  `mika_hanmiryang_max_idle_runtime`, `serin_chest_click_runtime`,
  `serin_click_runtime`, `serin_max_idle_runtime`의 각 `_smoke.gd`다.
  이들 WIP를 이번 커밋에 흡수하지 않았으며, 전체 CI가 통과했다고 보고하지 않는다.
- 별도 보조 확인인 `active_item_pokhwatan_rebrand_smoke.gd`는 영문 툴팁
  설명 단언 한 건에서 실패했다. 이 작업은 해당 런타임·번역·테스트를
  수정하지 않았으며, 그 실패를 해결했다고 보고하지 않는다.
- 어떤 PNG도 교체하지 않았고, 기존 팔자윷 전용 32px 검사와 전용 Vulkan
  QA 래퍼도 그대로 보존했다. 이번 명세 정리에서 새로운 렌더나 성능 A/B를
  실행했다고 주장하지 않는다.

## 7. 후속 조사: CI 미착지 8개와 폭화탄 영문 단언 (2026-09-09)

조사 기준은 `56e8b5dacf18bc991dbf485db50632698309770e`이다. 이후 다른
세션의 문서 커밋 두 건이 HEAD에 추가됐지만 아래 런타임·테스트·CI 경로는
바뀌지 않았다. 이 절은 §6의 남은 두 건에 대한 후속 상태이며, 아이콘 계약을
다시 변경하지 않는다.

### 폭화탄: 실제 설명의 소유 경로를 검사하도록 수정

실패는 현재 작업트리에서 `PASS=0 FAIL=1 TOTAL=1`, exit 1로 재현했다.
`ActiveItemCatalog.build_item_by_name()`은 `LanguageSettings.localize_item_data()`를
거쳐 설명을 받는다. 착지된 `language_settings.gd`는 영문 폴백 상수를 사용하지만,
미커밋 버전은 미추적 `scripts/items/item_localization.gd`의 언어별 설명을 병합한다.

- 착지된 폴백: `Throws a cast-iron Gunpowder Bomb that stuns the boss inside the explosion radius.`
- 미착지 번역: `Throws a gunpowder-filled iron bomb that stuns the boss within its blast radius.`

둘 다 현재 화약·무쇠·보스 기절 계약에 맞는다. 기존 스모크는 병합 전 상수와
문장 전체를 비교했고, 옛 부적 테마 검사도 실제 출력 대신 그 상수만 읽었다.
`642905b34`는 유효한 설명 맵과 실제 카탈로그 출력의 일치, 실제 출력의
`iron / gunpowder / stuns / boss / radius`, `talisman` 부재를 함께 검사한다.
언어별 번역 WIP나 런타임은 이 커밋에 포함하지 않았다.

검증 결과:

- 실제 번역의 영문 폭화탄 설명만 옛 부적 문구로 바꾼 반증은 새 의미 단언
  6건에서 RED, wrapper exit 1이었다. 유효 맵과 출력은 같았으므로 맵끼리의
  자기 비교만으로 통과한 검사가 아니다.
- 번역 병합을 잠시 제외한 기존 영문 폴백 경로도 `PASS=1 FAIL=0`, exit 0이었다.
  이는 작업트리의 폴백 분기 검증이며, 클린 HEAD 전체 실행으로 표현하지 않는다.
- 두 임시 변경을 복구한 뒤 `item_localization.gd`와 `language_settings.gd`의
  SHA-256이 반증 전과 정확히 같음을 확인했다.
- 복구 후 폭화탄·커서 스모크는 `PASS=2 FAIL=0 TOTAL=2`, exit 0이었다.
  두 테스트의 focused warning scan과 정상 종료 마커를 요구하는 headless load도
  exit 0이었다. 런타임 출력이나 이미지를 변경하지 않아 새 Vulkan 검사는 생략했다.

### CI: 독립 착지 1개와 구현·자산이 필요한 7개 분리

기준 트리의 인벤토리 검사는 `tests=441 missing=8 errors=8`, exit 1이었다.
누락 테스트를 모두 파일만 추가하면 해결되는 상태는 아니다.

| 대상 (`_smoke.gd`) | 기준 트리와 작업트리의 차이 | 처리 범위 |
|---|---|---|
| `character_select_live2d_touch_cursor` | 커서 소유 모듈, SVG 2개와 import 2개가 모두 추적되며 HEAD blob과 동일하다. 화면의 생성·setup·update·teardown 호출도 HEAD에 있다. | 기존 테스트와 UID를 독립 착지한다. |
| `battle_fx_scope_contract`, `battle_fx_map_boundary` | `core/battle_field_fx_host.gd`, `core/battle_field_fx_scope.gd`, `tests/fixtures/battle_fx_legacy_host_inventory.json`이 미추적이다. registry의 suspend/resume 및 전환·리셋 호출도 미커밋이다. | FX 소유 모듈·소비자·fixture·테스트를 함께 검증하고 착지해야 한다. |
| `mika_hanmiryang_fullmotion_runtime`, `mika_hanmiryang_max_idle_runtime` | v47 idle 자산과 `ui/character_live2d_outer_haze_draw.gd`가 미추적이다. `character_select_data.gd`의 v47·97프레임 설정 및 preview/screen 연결도 미커밋이다. | 한미량 자산·설정·preview 소유 모듈·테스트를 함께 착지해야 한다. |
| `serin_max_idle_runtime` | v5 idle PNG/import는 추적되지만 해당 97프레임·4페이지 설정은 HEAD의 `CharacterSelectData.get_characters()`에 없다. | PNG 추적만으로 통합 완료로 판정할 수 없다. 설정·소비자 검증이 먼저다. |
| `serin_click_runtime`, `serin_chest_click_runtime` | v4 click PNG/import는 추적됐지만 click 설정은 미커밋이다. 두 테스트가 요구하는 v12 chest 경로는 미추적이며 chest 테스트의 이전 v11 비교 자산도 미추적이다. | 세린 설정·click/chest 소비자·v12 자산·비교 fixture를 함께 검증해야 한다. |

이는 대표적인 미착지 의존성 목록이며, 7개 묶음의 전체 transitive closure나
시각 QA 완료 선언이 아니다. 특히 `character_select_data.gd`에는 여러 캐릭터의
변경이 섞여 있으므로 파일 전체를 이 후속 커밋에 흡수하지 않는다. 실제 작업트리의
97프레임 실행 설정과 **착지된 Git 트리**의 재현 가능성도 구별해야 한다.

커서 테스트를 추가한 후보 트리에서도 CI/pre-push 등록 목록은 441개로 그대로이며,
누락은 나머지 7개다. 후보 `e13078a29ff65ad2802ebee5d8c011eadc6cf084`의 검증기는
`missing=7 allowed=0 new=7 stale=0 errors=7`, exit 1을 기록했다. 이번 작업은
등록을 삭제하거나 누락을 허용하는 예외를 추가하지 않는다.
따라서 이 후속은 폭화탄 실패와 커서 테스트 누락을 해소하며, **전체 CI는 여전히
RED**다. 나머지는 FX 묶음 → 캐릭터별 Live2D 묶음 순서로 정확한 변경 묶음을
정한 뒤, 각 소유 계약의 production·반증·Vulkan 검증과 함께 착지하는 것이 다음 작업이다.

이번 변경의 scoped/cached `git diff --check`는 통과했다. 작업트리 전체 검사는
기존 `godot/assets/fonts/NanumBrushScript-OFL.txt` 2·24행의 trailing whitespace
두 건으로 exit 2였다. 해당 폰트 라이선스 WIP는 수정하거나 스테이징하지 않았다.

## 8. 추가 16건 분류와 타워·플레이어 안내의 HEAD 검증 (2026-09-09)

사용자가 별도로 검토한 16건은 로컬라이제이션 8건과 스테이지 8건의 두
슬라이스로 분류한다. 파일 부재가 아니라 생산 모듈·소비자·스모크가 함께
미착지된 WIP라는 검토 결과를 반영한다. 이번 직접 실행 범위는 그중
`tower_ascent_localization_complete_smoke.gd`와
`player_guidance_localization_smoke.gd` 두 개다. 나머지 14건과 스테이지 PNG/LFS
전체를 이번에 재검증했다는 뜻은 아니며, §7의 FX·Live2D 묶음도 변경하지 않았다.

### 검증 입력과 실행 경계

- 기준 커밋: `5144e98a422f5f5169ab85c1ed40424fddea2b9c`.
  조사 중 추가된 두 커밋은 별도 인계 문서만 변경했다. 실행 기준은 계속 고정했다.
- `.tmp/localization_head_probe_20260909_011917/head/godot`에 기준 커밋의
  생산 소스를 `git archive`로 추출했다. 현재 테스트 2개와
  `tower_route_localization_fixture.gd`, 각각의 UID만 추가했다.
  따라서 이는 **HEAD 생산 코드 + 검증할 미착지 테스트/픽스처**이며,
  테스트조차 없는 원래 HEAD를 그대로 실행했다는 표현과 구별한다.
- player-guidance preload에 필요한 자산 11개는 HEAD에서 가져왔다. LFS 자산은
  원본 SHA-256, import 설정은 HEAD와의 내용 일치를 확인한 후 로컬 캐시 출력
  12개를 이 격리 디렉터리에만 복사했다. HEAD의 전역 클래스 4개도 별도 캐시에
  등록했다. 라이브 `.godot`를 공유하거나 headless import를 실행하지 않았다.
- 처음에는 01:18에 시작된 성능 레인 가드가 실행 전에 차단했다. 이후 레인이
  해제되어 표준 smoke wrapper로 재실행했다. 아래 RED는 그 후 실제 Godot
  실행의 결과이며, 레인 차단이나 자산/import 부재를 테스트 실패로 센 것이 아니다.

### 실제 RED와 분리 후보

| 실행 입력 | 결과 | 의미 |
|---|---|---|
| HEAD 생산 코드 + 타워 테스트 | `PASS=0 FAIL=1 TOTAL=1`, wrapper exit 1 | 번역표의 누락과 한국어 폴백, 치환자 불일치, 정산 동적 문구 누출을 검출했다. |
| HEAD 생산 코드 + player-guidance 테스트/픽스처 | `PASS=0 FAIL=1 TOTAL=1`, wrapper exit 1 | HEAD에 없는 생산 API/상수 때문에 테스트가 parse 단계에서 RED였다. 기능 단언까지 실행됐다고 주장하지 않는다. |
| HEAD + 타워 소유 파일 4개만 현재 WIP로 교체 | `PASS=1 FAIL=0 TOTAL=1`, wrapper exit 0 | `outputs=1442 locales=7 removed_translation_red=detected`. `language_settings.gd`와 `language_settings_data.gd`는 HEAD 그대로였다. |
| 현재 전체 작업트리 + 두 테스트 | `PASS=2 FAIL=0 TOTAL=2`, wrapper exit 0 | 로컬 WIP에서는 타워 1,442개·player-guidance 567개 출력을 검사하고 기존 반증도 통과했다. 전체 WIP의 독립 착지 증거로 사용하지 않는다. |

타워 분리 후보는 다음 네 생산 파일과 테스트/UID다.

1. `scripts/tower_ascent/tower_ascent_map_overlay_localization.gd`
2. `scripts/tower_ascent/tower_ascent_node_modal_localization.gd`
3. `scripts/tower_ascent/tower_ascent_settlement_localization.gd`
4. `scripts/tower_ascent/tower_ascent_settlement_state.gd`

이 후보는 별도 `tower_candidate/godot`에만 구성했다. 신규 생산 모듈이 없다는
사실만으로 테스트 단독 착지가 가능하지는 않지만, 이 타워 테스트에는 중앙
`LanguageSettings`의 더티 변경을 가져올 필요가 없음을 실제 실행으로 확인했다.

player-guidance의 HEAD parse 실패에는 다음이 직접 나타났다.

- `LanguageSettings._has_korean_text()`
- `ViperSkillTimerGaugeRenderer.format_timer_label()`
- `CharacterSelectLayout.wrapped_skill_tooltip_lines()`
- `Stage1HanMiryangProloguePresentation.SKIP_HOLD_SECONDS`
- 지도 번역의 `KEY_ROUTE_AIM_HINT`, `KEY_ROUTE_RETRY_HINT`, `KEY_ROUTE_MOVING`

그 테스트의 기능 범위에는 스킬 메타데이터와 세린 설명, 툴팁 CJK 줄바꿈,
수호령 능력치 6행·소수점 표시, 프롤로그 hold 안내·읽기 시간,
실제 행로 renderer 호출도 포함된다. 따라서 중앙 언어 헝크와 픽스처만 넣는
작업으로 분류하면 안 된다. parse 이후 기능별로 필요한 소비자 헝크를 분리해야 한다.

수정된 우선순위는 **타워 단독 4파일 후보 검증·착지 → player-guidance 소비자
분리 → 나머지 로컬라이제이션 → 스테이지 자산/소비자 묶음**이다. 이번에는 조사와
격리 후보의 focused smoke까지만 수행했다. 타워 후보의 warning/load/Vulkan,
불변 Git 트리의 CI 인벤토리 검증·스테이징·커밋은 아직 수행하지 않았다.

입력 해시와 자산 캐시 근거는 로컬 probe 디렉터리의 `receipt.json`,
`preload_asset_receipt.json`, `tower_candidate_receipt.json`에 있다.
HEAD RED 원문은 `tower_ascent_localization_complete_smoke.head.log`,
`player_guidance_localization_smoke.head.log`, 분류 결과는 `head_failures.json`으로 남겼다.

## 9. 심볼 대조 보완과 타워 시각 검증 (2026-09-09 후속)

§8의 우선순위는 아래 순서로 갱신한다. 사용자가 추가로 대조한 심볼 목록은
정적 분석의 하한이며, 해당 파일을 추가하면 스모크가 통과한다는 판정은 아니다.

1. 타워 후보의 나머지 검증.
2. `battle_ui`의 고정 HEAD 실행과 소비자 범위 확정.
3. `LanguageSettings._has_korean_text` 공통 헝크 분리 후 central,
   plaza_facility, plaza_interface를 각각 실행.
4. item_perk와 lingpet의 소유 모듈·소비자를 개별 검증.
5. player_guidance의 helper·타이머·툴팁 레이아웃·행로 소비자 분리.
6. 스테이지 8건의 자산/LFS·공유 소비자 묶음.

`_has_korean_text`는 세 스모크의 공통 심볼 결손을 해소하는 후보이다.
동적 호출, 이미 존재하는 메서드의 동작 변경, 실제 번역 데이터 의존성은 별도로
검증해야 한다. tower_ascent가 이 helper 없이 통과한 §8의 실행 결과는 유지된다.

### 타워: 기능 후보 4파일에 renderer의 두 영역이 추가로 필요

§8의 4파일 후보에서 실제 Vulkan 캡처를 확인하니 러시아어 정산 제목이 층 표시와
겹치고 제목·본문이 잘렸으며, 지도 잠금 안내의 끝도 잘렸다. 캡처 생성 wrapper가
exit 0을 반환해도 픽셀의 배치가 올바르다는 뜻은 아니다.

이미 작업트리에 있던 `tower_ascent_flow_renderer.gd` 수정 중
`_draw_locked_phase_hints`의 문구 폭 계산과 `_draw_run_settlement`의 제목 크기·층
표시 위치·본문 줄바꿈 헝크만 격리 후보에 추가했다. 행로 안내와 pickup 그림 관련
다른 WIP는 가져오지 않았다. 따라서 시각 검증을 포함한 후보는 **생산 5파일**이며,
renderer는 파일 전체가 아니라 선택 헝크가 착지 단위이다.

- 수정 후 7개 로케일 × 지도/노드/정산의 21개 캡처를 생성했다.
  2020×1246, RTX 5070, Vulkan 1.4.325, wrapper exit 0.
- 러시아어 정산·지도와 스페인어 정산, 일본어 노드, 중국어 정산을 직접 확인했고
  위 겹침·잘림이 해소됐다. 전체 게임 UI 또는 모든 타워 노드의 번역 완료 판정은 아니다.
- 격리 캡처의 훈련 게이지 pointer 1개는 HEAD와 로컬 import 설정이 달라
  캐시를 복사하지 않았다. 해당 자산의 fallback 경고는 남으며, 이번에 촬영하지 않은
  훈련 화면의 자산/렌더 검증으로 사용하지 않는다.
- 4파일 후보의 focused warning scan은 테스트·QA를 포함한 6개 스크립트에서 통과했다.
  renderer 추가 후에도 `outputs=1442 locales=7 removed_translation_red=detected`,
  `PASS=1 FAIL=0 TOTAL=1`, exit 0이었다. 생산 5개·스모크·QA의 7개 스크립트
  focused warning scan도 exit 0이었다.
- 메인 작업트리의 headless load는 정상 종료 마커와 함께 통과했다. 이는 전체 WIP의
  통합 로드 증거이며, 격리 후보의 클린 부팅 증거와 구분한다.

캡처는 `.tmp/localization_head_probe_20260909_011917/tower_candidate/godot/.godot/`
`codex_captures/localization_46152_20260908164751911/`에, 로그는 같은 probe의
`tower_visual_postlayout.log`에 있다. 검증 기준은 계속 `5144e98a4`로 고정했다.
조사 중 HEAD에는 별도 S0a 복구와 VFX 변경이 착지했으므로, 이후 커밋하려면
그때의 HEAD에 후보를 구성해 통합 검증해야 한다.

### battle_ui: 모듈 존재와 소비자 동작을 구분

고정 HEAD에 `battle_ui_localization.gd`와 해당 스모크/UID만 추가한 후보는
`PASS=0 FAIL=1 TOTAL=1`, wrapper exit 1이었다. parse를 넘어 번역·화면 소비자의
단언에서 실패했다. 신규 모듈 61줄이라는 수치만으로 독립 착지 크기를 정할 수 없다.
로그는 `battle_ui_module_only.log`이다.

별도로 중앙 언어 설정의 battle 전용 3줄 route와 직접 소비자 5파일을 넣은 후보도
준비했다. 다른 localization route와 `_has_korean_text`는 추가하지 않았다.
이 후보의 첫 실행은 01:48:28에 시작된 측정 레인 가드가 엔진 실행 전에 차단했다.
이는 스모크의 RED가 아니다. 레인이 해제된 뒤 다음 결과를 얻었다.

| 고정 HEAD 위의 후보 | 실제 결과 | 판정 |
|---|---|---|
| battle 모듈·스모크만 추가 | `PASS=0 FAIL=1`, exit 1 | 번역 route와 소비자 동작이 빠져 있다. |
| 위 구성 + battle 전용 route + 직접 소비자 5파일 | `PASS=0 FAIL=1`, exit 1 | `cached acquisition title failed to refresh locale` 단언 한 개가 남았다. |
| 위 구성 + `lingpet_localization.gd`/UID + guardian 전용 route 3줄 | `PASS=1 FAIL=0`, exit 0 | `outputs=700 locales=7 removed_translation_red=detected removed_lobby_wiring_red=detected`. |

두 번째 후보에 진단 출력만 잠시 추가했더니 러시아어 상태에서도
`cached_title=마리보 translated_name=마리보`였다. 제목 갱신은 호출됐지만,
HEAD 중앙 번역에는 그 이름이 없었다. 실제 WIP의 수호령 번역 모듈 38행에는
`마리보 → Марибо`가 있다. 그 모듈과 route를 넣으면 같은 스모크가 통과하므로
이것은 **심볼 결손이 아닌 번역 데이터 의존성**이다. 진단 출력은 제거했고
최종 테스트 파일은 원래 입력 해시로 복구했다.

GREEN을 낸 구성은 생산 8파일이다: battle/lingpet 번역 모듈 2개,
`language_settings.gd`의 두 route, 그리고 다음 소비자 5개다.

- `scripts/core/defeat_settlement_screen.gd`
- `scripts/ui/online_lobby_scene.gd`
- `scenes/online_lobby.tscn`
- `scripts/lingpet/lingpet_guardian_enhance_offer_engine.gd`
- `scripts/hud/lingpet_acquire_cutin_overlay_host.gd`

중앙 언어 설정의 `_has_korean_text`, 다른 번역 route, `language_settings_data.gd`,
수호령 catalog와 CJK helper는 HEAD 그대로다. 따라서 이 결과는 lingpet 전체
슬라이스의 착지 완료나 CJK 관련 스모크 통과를 뜻하지 않는다. 소비자 파일은 WIP를
통째로 넣어 실행했으므로 **통과하는 충분한 구성**을 찾은 것이며, 모든 헝크의
필요성을 증명한 최소 구성은 아니다. 착지할 때에는 인접한 피드백·레이아웃 변경을
따로 검토해야 한다.

최종 battle 후보의 생산 GDScript 7개와 스모크 1개에 대한 focused warning scan도
exit 0이었다. battle의 화면 QA와 최신 HEAD에 구성한 클린 부팅·CI 인벤토리 검증은
수행하지 않았다. 이번 후속은 격리 후보 검증이며 스테이징·커밋·푸시는 하지 않았다.
메인 생산 파일은 편집하지 않았고 보고서만 갱신했다.

후속 착지 순서는 타워의 최신 HEAD 통합 확인을 먼저 하고, battle_ui는
Lingpet 번역 데이터의 공통 착지 범위를 함께 정한 뒤 화면 검증을 진행하는 것으로
보완한다. `_has_korean_text`를 공유하는 세 건은 여전히 각자 고정 HEAD 실행이 필요하다.

추가 증거는 같은 probe의 `battle_ui_consumers_retry.log`,
`battle_ui_name_diagnostic.log`, `battle_ui_with_guardian_copy.log`,
`battle_ui_warning.log`, `tower_smoke_postlayout.log`, `tower_warning_postlayout.log`에 있다.
타워의 선별 패치와 10개 파일의 해시는 `tower_five_file_candidate.patch`와
`tower_five_file_candidate_receipt.json`, battle의 최종 구성 해시는
`battle_ui_with_guardian_receipt.json`에 남겼다.

## 10. 화면 문자열 의존성과 최신 HEAD 통합 후보 (2026-09-09 재검증)

사용자가 조사한 7개 미착지 번역 모듈의 상호 참조 부재는 독립 착지를 뜻하지 않는다.
`res://` 검사와 심볼 검사는 각각 파일·API 결손을 찾지만, 화면이 표시하는 문자열의
번역 소유 모듈까지 포괄하지 않는다. §9의 마리보 사례는 세 번째 부류인 번역 데이터
의존성이다. 이 두 정적 검사의 통과를 화면의 데이터 완결성으로 해석하지 않는다.

후속 순서는 다음과 같이 갱신한다.

1. 타워의 최신 HEAD 통합 확인.
2. Lingpet 번역 데이터를 포함한 battle_ui 범위 확정과 7언어 화면 QA.
3. lingpet: 공유 번역 데이터 뒤에 남는 픽스처·text_utils·소비자 동작을 실행 검증.
4. central: `_has_korean_text`와 boss_skill_localization의 자체 완결 여부 검증.
5. plaza_interface → plaza_facility: 아이템·수호령 이름의 연쇄 의존성을 함께 확인.
6. item_perk.
7. player_guidance.
8. 스테이지 8건.

lingpet의 잔여 범위가 픽스처와 text_utils뿐이라는 판단, central의 자체 완결성,
plaza가 item/lingpet 번역을 함께 요구할 것이라는 판단은 실행 전 가설로 둔다.
plaza_interface의 상점 거래·아이템 표시명 단언은 두 도메인을 실행 행렬에 포함할
근거이며, 필요한 모듈을 미리 모두 넣어 통과시키는 근거로 사용하지 않는다.

### 최신 HEAD에 구성한 타워 후보

이번 기준은 `a4b89184b1da330fed2234d6355257bb2653804a`이다. 기존 격리 폴더를
재사용해 종전 기준 이후 바뀐 생산 소스 42개를 각 프로젝트에 갱신했다. 복사 전에
대상 파일이 종전 HEAD와 같은지 검사해 다른 후보 편집을 덮어쓰지 않았고,
세 폴더 전체에 복사한 소스는 합계 2,506,905바이트이다. 종전 소스 archive와
패치·해시 기록은 보존했으며 메인 `.godot` 전체 복사나 headless import는 하지 않았다.

타워 생산 5파일·검증 5파일에 CI/pre-push 등록 1줄씩을 더한 검토 전용 Git 트리는
`fdb34e124cb53a1fc585f7e2a03f43cfb9652c13`이다. 별도 인덱스에서만 구성했으며
메인 인덱스·브랜치·커밋은 변경하지 않았다. 해당 불변 트리의 인벤토리는
`tests=443 missing=7 allowed=7 new=0 stale=0 errors=0`, exit 0이었다.
기존 허용 누락 7건은 이 작업에서 수정하거나 새로 허용한 것이 아니다.

구성 근거는 같은 probe의 `current_head_refresh_receipt.json`,
`tower_review_tree_receipt.json`, `tower_latest_head_candidate.patch`,
`tower_review_inventory.log`에 있다.

### battle 화면 QA의 기능 경계

기존 미착지 화면 QA는 기능 스모크보다 넓다. 정산·획득 제목 외에 강화 패널,
서브 안내, 보상 문구, 아이템 버리기 확인창의 실제 renderer를 호출한다. 이를 위해
해당 HUD 소유자 4개에서 번역·폰트·줄바꿈 헝크를 격리 후보에 추가했다.

반면 `serve_wait_indicator_renderer.gd` WIP에는 새 듀스 진입 연출과 이미지 preload,
round-state 연결도 섞여 있었다. 기준 HEAD에는 그 메서드가 없다. 이 신규 기능을
번역 착지에 포함하지 않고, probe QA에서는 기존 재시작 안내를 검사하도록 분리했다.
원래 QA 파일은 메인에서 편집하지 않았다. 강화 패널의 별도 아이콘 위치 변경 3헝크도
가져오지 않았다. 따라서 이 probe의 통과를 신규 듀스 연출 검증으로 해석하면 안 된다.

측정 레인의 사용 여부를 존중하면서 기존 wrappers로 실행한다. 실행 전 레인 대기는
RED로 세지 않으며, 실제 스모크·부팅·각 언어 화면 결과를 구분해 아래에 기록한다.

### 실행 결과와 최종 후보

- 타워 후보는 새 기준에서도 `outputs=1442 locales=7 removed_translation_red=detected`,
  `PASS=1 FAIL=0 TOTAL=1`, exit 0이었다. 생산 5개·스모크·QA의 7개 스크립트에 대한
  focused warning scan도 통과했다. 관련 렌더러와 번역 변경은 §9에서 촬영한 것과 같아
  기존 타워 Vulkan 21개 캡처를 재사용한다.
- 첫 격리 부팅은 메뉴 폰트·ambient 리소스 6개가 없어 parse/compile 오류를 냈다.
  정상 종료 마커가 있어도 wrapper는 exit 1이었다. HEAD 원본·import와 일치하는
  누락 자산/캐시 약 1.5MB를 추가한 뒤 같은 후보는 headless load exit 0이었다.
  메뉴 로고·배경·BGM의 미실체화 fallback 경고는 남는다. 메뉴 아트/음원의 시각·청각
  검증이나 전체 게임 에셋 검증으로 확대 해석하지 않는다.
- battle의 첫 7언어 자동 QA는 모두 GREEN이었지만, 직접 캡처를 확인하니 러시아어
  강화 제목의 끝이 배경의 붉은 인장과 겹쳤다. 화면 경계 이내라는 검사만으로는
  배경 장식과의 겹침을 검출하지 못했다.
- 격리 QA에 제목 오른쪽 경계를 패널의 70% 지점으로 제한하는 검사를 추가했다.
  기존 제목은 게임 좌표 `x + width = 528.0`, 허용 끝 `503.9603`으로 실제 RED였다.
  같은 제목을 쓰는 강화 56개 케이스에서 검출된 **하나의 배치 결함**이다.
- 격리 소유자의 제목 rect를 중심을 유지한 채 `x=0.28, width=0.44` 비율로 좁혔다.
  새 경계 검사로 재실행한 최종 7언어는 569개 케이스·93개 PNG에서 모두 GREEN이었다.
  러시아어 수정 화면에서 제목과 인장의 간격을 확인했다. 7언어 정산과 러시아어 로비,
  중국어 획득/강화 등도 직접 확인했다. 기존 빈 글리프 검출 반증도 유지됐다.
- 최종 battle GDScript 11개·스모크·QA의 focused warning scan 13개가 통과했다.
  기능 스모크는 `outputs=700 locales=7`과 기존 번역 제거·로비 연결 제거 반증을 통과했다.

따라서 화면 범위까지 포함한 battle 후보는 종전 생산 8파일에서 **12파일**이 된다.
추가 4개는 `lingpet_guardian_enhance_cutin_overlay_host.gd`,
`serve_wait_indicator_renderer.gd`, `scoreboard_overlay_score_panel_renderer.gd`,
`character_info_overlay_discard_confirm.gd`이다. 앞서 분리한 신규 듀스 연출과 강화
아이콘 위치 헝크는 포함하지 않는다. `item_localization`, `runtime_perk_localization`,
`_has_korean_text`, CJK text_utils WIP도 추가하지 않았다. 이번 화면에서 사용한 아이템/
무공 표시명은 HEAD 카탈로그의 기존 번역으로 성립했다. plaza의 더 넓은 문자열 범위는
여전히 별도 실행이 필요하다.

타워 5파일과 battle 12파일을 합친 검토 전용 트리는
`688971f1b7c09e259244a817cbb48c8b8252b980`이다. 두 스모크·QA·UID와 CI/pre-push
등록을 포함한 변경 경로는 31개이며, 인벤토리는 `tests=444 missing=7 allowed=7
new=0 stale=0 errors=0`, exit 0이었다. 이 구성과 같은 격리 폴더에서 두 기능 스모크를
함께 실행해 `PASS=2 FAIL=0 TOTAL=2`, exit 0을 얻었고, 합친 후보의 headless load도
정상 종료 마커와 함께 exit 0이었다.

조사 중 HEAD는 `61682e166`으로 이동했으나 `a4b89184b` 이후 두 커밋은 문서/QA 증거만
변경했고 Godot 생산 소스는 동일했다. 이번에는 **검증과 후보 확정까지** 수행했다.
메인 생산 소스·인덱스를 편집하거나 커밋·푸시하지 않았다. 제목 rect 수정과 새 QA
경계 검사도 격리 후보에만 있으며, 실제 착지 때 메인 WIP에 해당 헝크를 반영해야 한다.

최종 근거는 같은 probe의 다음 파일에 있다.

- `localization_review_tree_receipt.json`, `localization_review_candidate.patch`:
  합친 후보의 정확한 경로·해시·Git 트리. 메인 인덱스와 독립된 검토용이다.
- `localization_review_inventory.log`, `localization_combined_smoke_en.log`,
  `localization_combined_load_en.log`: 불변 트리 등록과 함께 구성한 실행 증거.
- `battle_title_slot_red_ru.log`, `battle_visual_current_final_<locale>.log`,
  `battle_visual_final_summary.json`: 제목 경계 RED와 최종 7언어 캡처/배치 결과.
- `battle_final_warning_en.log`, `tower_smoke_latest_head.log`,
  `tower_warning_latest_head.log`, `tower_load_current_hydrated_en.log`: 개별 검증 결과.

후보가 아직 착지되지 않았으므로 패치·receipt·캡처를 담은 기존 probe 폴더는 보존한다.
다음 검증 단위는 공유 번역 데이터를 전제로 한 lingpet이며, 픽스처/text_utils만으로
충분한지는 그 스모크의 고정 HEAD 실행으로 확인한다.

## 11. Lingpet 계열 WIP 축소 실행 (2026-09-09)

### 기준과 범위

§10의 Tower+Battle 검토 트리 `688971f1b7c09e259244a817cbb48c8b8252b980`을 고정했다.
따라서 battle 번역 경로, `lingpet_localization.gd`, 기존 discard-confirm 변경은 이미
포함하지만 다른 localization 도메인과 `_has_korean_text`는 추가하지 않았다.
기존 `.tmp/localization_head_probe_20260909_011917/battle_ui_consumers_candidate`를
재사용하고 계열별 원본/후보 바이트와 해시를 `lingpet_reduction/`에 먼저 보존했다.
각 제외 실험은 이 격리 폴더의 저장된 기준본으로만 수행했다.

실제 더티 tracked 계열은 23개였지만, `character_info_overlay_discard_confirm.gd`는
Battle 후보와 같아 잔여에서 제외했다. 넓은 초기 집합은 **tracked 22개 + 신규
opening_fx presenter 1개 = GDScript 23개**였다. 신규 UID는 별도 지원 파일이다.
스모크·픽스처·Vulkan QA와 각 UID, QA wrapper도 격리 후보에 넣었다.

기존 검사의 호출 범위는 다음과 같다.

- 기능 스모크: catalog → fixture → `lingpet_snapshot_builder` 및 `lingpet_card_specs`.
  15종 수호령, 액티브 26종·패시브 6종, fallback, 숫자 보존, 번역 제거 반증과 CJK
  금칙 줄바꿈 반증을 검사한다. `split_unbroken_text_to_width` 자체는 이미 기준에 있다.
- Vulkan QA: `character_info_overlay`를 로드하고 실제 `_draw_tooltip`을 호출한다.
  카탈로그/보유 카드의 제목·부제·본문 79개를 언어별로 측정하고 긴 항목 등을 캡처한다.
  **전체 수호령 패널, 통계 행, 지속시간 표시를 그리는 검사는 아니다.**

### 축소 결과

| 후보 / 제외 실험 | 실제 결과 | 해석 |
| --- | --- | --- |
| 계열 23개 전체 | 기능 GREEN, RU Vulkan wrapper exit 1 | 부팅 진단 모듈 부재와 알 렌더러 API 부재까지 끌어왔다. 전체 계열도 고정 기준에서는 닫힌 집합이 아니었다. |
| localization 관련 6개 | RU Vulkan exit 0 | card_specs, snapshot_builder, stats_projection, vitality_projection, text_utils, tooltip_presenter를 유지해 첫 렌더 GREEN 확보. |
| 위에서 stats_projection·vitality_projection·tooltip_presenter 제외 | 7언어 기능 GREEN, RU Vulkan exit 0 | 기존 검사 범위는 생산 3개로 성립. 나머지 계열은 기준본으로 복귀. |
| 3개에서 snapshot_builder 제외 | 기능 exit 1 | 영문 마리보부터 패널 제목·본문에 한국어가 남고, 번역명 뒤 별 접미사 단언도 실패. |
| 3개에서 card_specs 제외 | 기능 exit 1 | 카드 표시명/제목/본문 번역 실패. 기존 body 번역 제거 반증의 대상 헝크도 사라짐. |
| 3개에서 text_utils 제외 | 기능 exit 1 | CJK 상수 2개가 없어 파싱 실패. 정상 후보는 기존 금칙 줄바꿈 반증도 통과. |

초기 Vulkan 로그는 compile 오류 뒤에도 `ok layouts=79 captures=5`를 출력했다.
wrapper가 앞선 오류를 검사해 exit 1로 판정했으므로 GREEN으로 세지 않았다.
넓은 집합의 구체적인 결손은 `stutter_f_boot_phase_diagnostics.gd`와
`lingpet_egg_field_renderer.get_variant_texture_path/get_accumulated_crack_texture_path`였다.
이를 해결하려고 부팅/알 WIP를 더 가져오지 않고 해당 기능 묶음을 제외했다.

최종 잔여 생산 변경은 아래 **3파일, +36/−13**이다. 셋 모두 원래 WIP의 해당 파일
내용과 같으며, 이번 조사에서 새 생산 헝크를 만들지는 않았다.

1. `godot/scripts/hud/character_info_overlay_lingpet_card_specs.gd` — +12/−7.
2. `godot/scripts/hud/character_info_overlay_lingpet_snapshot_builder.gd` — +4/−4.
3. `godot/scripts/hud/character_info_overlay_text_utils.gd` — +20/−2.

각 파일을 하나씩 빼면 실패한다는 **고정 기준·기존 검사에 대한 파일 단위 축소 결과**다.
가능한 모든 조합/헝크의 전역 최소이거나 수호령 UI 전체의 최소라는 뜻은 아니다.
따라서 "22개면 이분 탐색 5회 이내"라는 상한은 적용하지 않는다. 여러 필수 파일이
서로 다른 묶음에 있으면 어느 절반을 빼도 RED가 될 수 있다.

### 최종 증거와 착지 경계

- 기능: `outputs=658 cards=3052 locales=7 removed_translation_red=detected`.
- 통합 회귀: Tower, Battle, Lingpet localization 및 기존
  `character_info_lingpet_card_specs_smoke.gd`를 함께 실행해
  `PASS=4 FAIL=0 TOTAL=4`, wrapper exit 0.
  처음에는 sparse probe에 기존 카드 스모크와 그 tracked helper
  `source_contract_function_body.gd`가 없어 RED였다. 둘을 고정 Git 기준본에서
  보충한 뒤 통과했으며, 신규 생산 의존/회귀로 세지 않는다.
- 변경 생산 3개 + fixture·스모크·QA의 focused warning scan: 6개, exit 0.
- Windowed Vulkan / RTX 5070: 7언어 모두 `layouts=79 captures=5`, wrapper exit 0.
  합계 553개 배치 검사·35 PNG, 캡처 해상도 2020×1246.
  러시아어·중국어·일본어의 긴 황사금옥 툴팁을 직접 확인해 잘림/겹침이 없음을 확인했다.
- 합친 후보 headless load: graceful shutdown 마커와 wrapper exit 0.
  §10과 같은 메뉴 로고·배경·BGM fallback 경고 4건은 남는다.
- 검토 트리 `fd283e0e7b04d8c840f9b72740d3b31c87234bb0`:
  §10 대비 12경로(생산 3 + 신규 지원 7 + CI/pre-push 2), 원래 기준 대비 총 41경로.
  실행 폴더의 `scripts/`·`scenes/` GDScript/scene 2,052개가 이 트리와 정규화 기준으로
  모두 일치했다. CI/pre-push 등록은 동일 항목을 한 줄씩 추가했다.
- 고정 트리 inventory: `tests=445 missing=7 allowed=7 new=0 stale=0 errors=0`, exit 0.
  전체 CI/nightly 실행 결과가 아니라 등록 집합 검사다. 후보 diff check도 통과했다.

근거 파일은 같은 probe 루트의 `lingpet_review_tree_receipt.json`,
`lingpet_review_candidate.patch`(§10 후보 대비),
`localization_with_lingpet_candidate.patch`(원래 기준 대비),
`lingpet_review_inventory.log`, `lingpet_final3_regression_complete_fixture_en.log`,
`lingpet_final3_warning_en.log`, `lingpet_final3_load_en.log`,
`lingpet_final3_visual_<locale>.log`와 `lingpet_reduction/*.json`이다.

조사 시작 HEAD는 `61682e166`, 종료 전 확인 HEAD는 `85d002728`이다. 그 사이 다른
작업에서 부팅/프리웜 생산 변경이 착지했고, `tower_ascent_flow_renderer.gd`도 바뀌었다.
넓은 초기 WIP의 prewarm_text_utils 내용 변경도 감지했다. 이번 실험은 처음 고정한
후보를 유지했으므로 **새 HEAD 통합 통과로 간주할 수 없다.** 실제 착지 전에는 새
HEAD의 부팅/타워 헝크를 보존해 합친 뒤 관련 검사를 다시 실행해야 한다.

이번 작업은 잔여 범위 검증과 보고서 갱신까지다. 메인 생산 파일·인덱스를 편집하거나
커밋·푸시하지 않았다. 전체 패널 렌더와 통계/지속시간 로컬라이제이션 완료 판정도
이번 결과에 포함하지 않는다. 그 표면을 승인하려면 해당 production draw 경로를
실행하는 별도 QA가 필요하다.

## 12. 최신 HEAD 재구성과 타워 형제 착지 보존 (2026-09-09)

§11에 남긴 최신 HEAD 통합 미검증을 후속 확인했다. 이번 기준은
`a1cadf47d225b1c0ea12c28ea0c5e356d0f3acf1`이며, 종료 시에도 동일했다.
기존 격리 실행 폴더를 재사용했고 메인 생산 파일이나 인덱스는 변경하지 않았다.

### 실제 병합 대상

- `lingpet_card_specs`, `lingpet_snapshot_builder`, `text_utils`와
  `language_settings.gd`에는 기준 이후 HEAD 드리프트가 없었다.
- 타워의 localization 3개와 settlement_state도 기존 후보 델타를 그대로 유지했다.
- `tower_ascent_flow_renderer.gd`는 기준 `a4b89184b` / 최신 HEAD / §11 후보를
  각각 보존해 3-way 병합했다. 부트 변경과 표시 변경은 겹치지 않아 충돌 없이 성립했다.
  최신 HEAD 대비 남은 델타는 **+14/−8**로, 잠금 힌트와 정산 표시 두 영역뿐이다.
  병합 전후 renderer 로컬라이제이션 patch-id는 모두
  `4ac7108c402505a7f17f9e76749a06e8cf026517`이었다.
- `tower_ascent_flow_state.gd`는 §11 후보가 이미 `a4b89184b` 기준본과 같았다.
  따라서 추가할 후보 변경이 없으며, 최신 HEAD의 BootScripts 조건부 renderer 생성과
  `prewarm_boot_renderer_assets_step`을 그대로 유지했다. **착지 델타에서는 제외**했다.
- S0a의 `flow_economy_progress`, `flow_map_progress`, `flow_snapshot_progress`,
  `run_identity`, `snapshot_restore_rollback` 다섯 파일도 §11 후보와 그 기준본이 같았다.
  즉 §11의 `a4b89184b` 대비 변경 목록에는 이미 없었다. 이번에는 최신 HEAD 대비
  명시적 경로 목록과 해시 증거를 만들어, 다섯 파일이 재포함되지 않음을 다시 확인했다.

### 실행 결과

| 검사 | 결과 |
| --- | --- |
| Battle+Lingpet 선행 후보 | Battle·Lingpet localization 및 기존 카드 회귀, PASS=3 FAIL=0, wrapper exit 0 |
| 타워를 합친 후보 | 위 3개 + Tower localization, PASS=4 FAIL=0, wrapper exit 0 |
| 부트/타워 owner 보존 | `stutter_f_boot_split_smoke` + `tower_ascent_flow_owner_refactor_smoke`, PASS=2 FAIL=0, wrapper exit 0 |
| 강제 eager 반증 | 격리 renderer가 `prewarm_assets=false`도 무시하게 한 줄 변경하자, 부트 생성 중 자산 작업·training catalog 동기 처리·복수 loading step 단언 3개가 RED, wrapper exit 1 |
| 반증 원복 | 원래 조건으로 복구 후 부트/owner 2개 재실행 GREEN, renderer 해시도 검토 트리와 일치 |
| 변경 renderer + 최신 flow_state warning scan | 2개 스크립트, exit 0 |
| 합친 후보 headless load | graceful shutdown 마커, wrapper exit 0. 기존 메뉴 fallback 경고는 별도 유지 |
| 타워 RU windowed Vulkan | map/node/settlement 3개, 2020×1246, wrapper exit 0. 잠금 힌트와 정산 영역을 직접 확인 |

첫 부트 보존 실행은 sparse probe에 타워 자산이 없어 RED였다. 누락 10개 경로를
고정 HEAD와 대조해 필요한 원본/캐시 약 16MB를 보충한 후 통과했다. 게이지 포인터
한 건은 메인 import의 UID 한 줄만 달랐다. 원본 SHA-256, UID를 제외한 전체 import,
source/destination MD5를 각각 대조하고 **HEAD UID를 포함한 HEAD import**를 격리에
유지했다. 이 보충은 생산 변경이 아니며, 메인 파일이나 import 캐시는 수정하지 않았다.
압축·크기 등 다른 import 차이를 포괄적으로 허용한 것도 아니다.

표시/번역 델타가 동일하므로 앞선 7언어 화면 증거를 재사용하고, 이번에는 병합된
타워의 러시아어 화면을 다시 실행했다. 전체 패널 번역이나 부트 성능 수치의 재승인,
전체 CI/nightly 완료 판정은 포함하지 않는다.

### 분리된 검토 패치

증거 폴더는 `.tmp/localization_head_probe_20260909_011917/rebase_a1cadf47d/`이다.

1. `battle_lingpet_first.patch` — 최신 HEAD 대비 31경로, 검토 트리
   `b4552a1fc4d5a2291641d9b7acd2abd7f15b5281`.
   Lingpet 3파일만의 단독 패치는 아니다. 앞서 필요성이 입증된 Battle 번역 경로와
   공유 lingpet 번역 모듈, 검사/QA를 포함해 타워와 독립적으로 성립시켰다.
2. `tower_after_battle_lingpet.patch` — 위 선행 트리 뒤에 적용할 타워 생산 5개와
   검사/QA/등록 변경. 부트 renderer/state와 S0a 착지를 보존한다.
3. `combined.patch` — 최신 HEAD 대비 총 41경로, 최종 검토 트리
   `6b46bdf76c46adfc227d78c9d1b6573e183ad90f`.

CI/pre-push에는 최신 HEAD의 기존 부트 등록 3개를 유지하고 localization 등록만
추가했다. 고정 트리 inventory는 선행 `tests=447`, 통합 `tests=448`이며 둘 다
`missing=7 allowed=7 new=0 stale=0 errors=0`, exit 0이었다.
실행 폴더의 생산 GDScript/scene/shader/project 설정 **2,081개**가 최종 트리와
정규화 기준으로 일치했다. 후보 diff check 및 메인 인덱스 무변경도 확인했다.

`receipt.json`, `unchanged_owner_proof.json`, `renderer_head_delta.patch`,
`final_execution_proof.json`이 범위/해시 근거다. 실제 wrapper 결과는
`first_smoke_ru.log`, `combined_smoke_ru.log`, `restored_boot_green_ru.log`,
`forced_eager_red_ru.log`, `merged_warning_ru.log`, `merged_load_ru.log`,
`merged_tower_visual_ru.log`, 각 `*_inventory.log`에 있다.

이번 결과는 **최신 기준에 맞춘 분리 후보와 검증 완료**다. 실제 커밋·메인 착지·푸시는
수행하지 않았다. 원래 후보 파일을 메인에 통째로 복사하는 절차는 사용하지 않는다.
