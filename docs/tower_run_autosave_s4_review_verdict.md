
---

## ★full Vulkan 재실행 결과 (2026-09-10, 관제탑 직접 수행)

`db7080ba7` 로 Stage 7 baseline 이 수리돼 재실행했다. **S4 는 통과했고, wrapper exit=1 은 S4 와 무관한 baseline 충돌이다.**

```
S4_VULKAN_CHECKS scope=full_resume assertions=14 failures=[]
```

### 실행 방법

후보 기준 `0cb849ab2` 가 수리 `db7080ba7` 보다 앞서므로 후보 트리에는 부모 파일이 없었다. 수리가 건드린 9경로를 후보 트리에 **덮어 올려** 실행했다.

- 두 쪽의 접촉 경로가 **겹치지 않음**을 먼저 확인했다(`comm -12` 빈 출력).
- 덮기 전 후보 트리는 clean 이었다(`override.cfg` 만 미추적).
- 실행 후 신규 7개 삭제·수정 2개 복원으로 **원상복구했고**, 마지막 1건은 CRLF 때문에 `checkout-index -f` 로 필터를 적용해 되돌렸다. 최종 상태는 덮기 전과 동일하다.
- **후보 커밋은 건드리지 않았다.**

### wrapper exit=1 의 귀속

```
ERROR: Battle FX must use attach_to_canvas / BattleFxRegistry.attach_host: Stage7AkamuAfterimageFxHost_pso
```

연결 고리 넷이 **전부 현재 HEAD 에 커밋돼 있다.**

| 고리 | 근거 |
|---|---|
| PSO 프리워머가 Stage 7 잔상 호스트를 preload | `battle_pso_prewarmer.gd:98-99` |
| 그 호스트가 계약 파일을 상속 | `stage7_akamu_afterimage_fx_host.gd:1` = `extends ".../battle_field_fx_host.gd"` |
| 계약 파일이 registry 미경유 호스트를 거절 | `battle_field_fx_host.gd` 의 `push_error(...)` |
| PSO 인스턴스는 프리웜용이라 attach 하지 않음 | 호스트 이름 접미 `_pso` |

**따라서 이 오류는 관제탑 오버레이의 산물이 아니라 HEAD 의 선재 충돌이다.** 1a 가 전한 "테트리서 빔·크리스탈 2 호스트가 계약 밖" 과 같은 계열이고, PSO 프리웜 인스턴스가 그 세 번째다.

**S4 판정: 검수 통과.** full Vulkan 도 S4 단언 기준으로 통과했다. 착지 대기 사유는 이제 **다국어 파일 WIP(1034/138) 하나**다.
