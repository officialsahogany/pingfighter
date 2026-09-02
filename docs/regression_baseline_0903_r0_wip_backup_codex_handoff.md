# 지시문 회귀기준선 0903 배치 R0 — WIP 복구선 갱신 (본 트리, 스크립트 1개만)

- 발행: 관제탑 2026-09-03. 기준 HEAD `24d5633ff` 이후 최신 HEAD. HEAD 락스텝 350/350.
- 실행 위치: **본 트리 `D:\main\bosspong`** (격리 워크트리 아님). 브랜치
  `fix/plaza-lingpet-egg-full-roster-test` 그대로.
- 금지: `tools/refresh_wip_backup.sh` 외의 본 트리 git 쓰기 전부 금지
  (`add`, `commit`, `stash`, `reset`, `checkout`, `clean`, `read-tree`, `update-index`,
  브랜치 전환). 워크트리 파일 편집 금지. 사용자 실창·에디터 종료 금지.

## 배경

- 현재 복구선 `C:\Users\woduq\bosspong_backups\CURRENT.txt` 는 7/28 세대
  (tip `267bcb496`, 현재 HEAD 와 1,024 커밋 차이). 현재 미커밋 WIP 의 복구선이 아니다.
- 본 트리 더티 상태(관제탑 04:13 실측): 추적 변경 1,047 (M 1,034 + D 13), 미추적 3,728.
  더티 파일 합계 4,757개 / 10.78 GB. C: 여유 30 GB, D: 여유 154 GB.
- 야간 러너와 다른 Codex 세션이 같은 트리를 읽고 있고, 관제탑이 수시로 커밋한다.
  스크립트는 실행 중 HEAD 이동을 감지하면 스스로 중단한다(3중 고정 검증).

## 요구

1. **사전 점검을 먼저 보고한다.** 브랜치 이름, `git rev-parse HEAD`, `.git/index.lock` 부재,
   `.refresh_lock` 부재, C: 여유 공간, 더티 합계 바이트(추적 변경+미추적, `stat` 합산).
   판정 규칙: `C: 여유 − 더티 합계 ≥ 15 GB` 일 때만 실행. 미달이면 실행하지 말고 보고
   (BACKUP_DIR 이전 여부는 사용자 결정, 스크립트 편집 금지).
2. `bash tools/refresh_wip_backup.sh "baseline_0903"` 을 **단 1회** 실행한다. 출력 전체를
   로그 파일로 보존한다. HEAD 이동으로 자체 중단되면 10분 간격 최대 3회 재시도하고 각
   시도의 시작·종료 시각과 중단 사유를 기록한다.
3. 완료 후 검증: `CURRENT.txt` 가 새 세대(bundle/manifest/snapshot/tip)를 가리키는지,
   `git bundle verify <새 번들>` 통과, 스냅샷 ref `refs/heads/backup/wip-snapshot-current` 의
   부모가 실행 시점 HEAD 인지(`git rev-parse <snapshot>^`), LFS 사이드카 검증 로그에 미싱 0.
4. **인벤토리(판정 아님):**
   - 추적 삭제 13건 표: 경로, HEAD 에서 여전히 참조하는 파일 수(`git grep -l <basename> HEAD`),
     비고. 대상은 `godot/assets/bgm/stage1bgm.mp3`·`stage1bgm2.ogg`·`stage1bgm3.ogg`(+ `.import`),
     `godot/assets/sounds/power_smash.wav`(+ `.import`), `godot/scripts/items/treasure_hunt_runtime.gd`
     (+ `.uid`), `godot/tests/treasure_hunt_runtime_smoke.gd`(+ `.uid`), `회사로고/dongne.jpg`.
   - 미추적 테스트 658건 중 워크트리 CI 목록에만 등재된 6건(character_select_live2d_touch_cursor,
     mika_hanmiryang_fullmotion_runtime, mika_hanmiryang_max_idle_runtime, serin_chest_click_runtime,
     serin_click_runtime, serin_max_idle_runtime)의 존재·크기·마지막 수정 시각.
   - 미추적 상위 디렉터리 분포(관제탑 실측: `godot/assets` 1,490, `godot/tests` 658,
     `images/guardian_spirit_hwangyeokjeon_roster_redesign` 491, `art_sources/araul_prologue` 254,
     `godot/tools` 190, `godot/scripts` 134). 재계수해 차이를 적는다.

## 수용 기준

- 사전 점검 표 + 실행 로그 + 검증 4항 결과 + 인벤토리 3표.
- 본 트리 `git status --porcelain -uall` 계수가 실행 전후 동일(스크립트는 임시 인덱스만 쓴다).
  status 는 이 트리에서 수 분 걸릴 수 있으니 타임아웃 600초로 백그라운드 실행.

## 병행

R1~R4 와 동시 실행 가능(격리 트리와 무관). 관제탑 커밋과 겹치면 자체 중단되므로 시각을 보고.
