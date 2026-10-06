# 산적 방망이 전투 시트 v1

> 2026-10-06 보스 기준으로 교체됐다: 찡그린 투박이 치비 고프레임 16장(`docs/sprites/tower_sanjeok.md`, `docs/art_candidates/sanjeok_chibi_highframe_20261006/`). 아래 7장은 런타임에서 지웠고 이 폴더는 이력으로만 남긴다.

커다란 나무 방망이를 어깨에 메고 다니다가, 양손으로 잡아 크게 휘두르는 산적 전투 시트. 대화창의 상투·수염·호랑이 가죽·먹색 한복을 이어받았다.

- 이동 16프레임, 대기·공격·대시·기절·승리·패배 각 8프레임: 총 7장/64프레임.
- 모두 투명 PNG, 256×256 셀. 이동 4×4, 나머지 3×3(마지막 셀 비움).
- [시트 ZIP](sanjeok_club_ingame_v1.zip) · [공격 미리보기](prepared/attack_preview.gif) · [전체 동작](prepared/overview.png) · [실제 전투 화면](qa/sanjeok_combat_attack.png)
- 런타임 파일: `godot/assets/sprites/tower/combat/sanjeok/`.
- 로컬 Godot 적용 완료. 산적 조우 ID에서만 전용 외형을 선택하며 일반 포도대장의 외형과 기존 전투 규칙은 유지한다. 실행 중이던 게임에서는 새 플레이 세션으로 확인한다.
- 생성: AutoSprite MCP. 최초 캐릭터 `cmtxtvy3a000h64nfcyfdbj6s`, 패딩 적용 마스터 `cmtxu7tjr000so1hq8l0dncl0`. 생성/재시도에 80크레딧 사용.
- 프레임 선별/고정 변환은 `packing_plan.json`, 개별 해시는 `prepared/manifest.json`, 적용/임포트 증거는 `runtime_acceptance.json`, 검수 및 제한은 [QA_NOTES.md](QA_NOTES.md).
- 커밋·푸시하지 않았다. 기존 작업과 스테이징은 보존했다.
