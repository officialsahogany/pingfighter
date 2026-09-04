# 지시문 R5-S3 — 스테이지3 플레이필드 오너-분할 소비자 착지 (3대상) + 쿠로미 임계 스테일 1건

- 발행: 관제탑 2026-09-05. 기준 HEAD 는 발행 시점 최신. 락스텝 **커밋본 352/352**.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5s3_<HEAD7>` (브랜치 `codex/r5s3-stage3-playfield-20260905`).
- 금지: 본 트리 편집·통합·**푸시**. 사용자 실창·에디터 종료 금지.
- **격리 브랜치에는 커밋하라.** 반송돼도 커밋본이 남아야 한다.

## ★트리 위생 (9/4 신설 — 디스크 소진 재발 방지)

격리 트리 하나가 LFS 실물 1.6GB + 임포트 캐시 2.6GB 로 4~12GB 를 먹는다. 이 배치는 **자산이 필요 없다.**
세 씰은 소스 계약 검사와 절차 생성 이미지 프로브(`Color8(65,53,75,255)`)만 쓴다.

- 트리는 **`GIT_LFS_SKIP_SMUDGE=1`** 로 만들어라. 자산은 포인터 그대로 둔다(약 1GB).
- `.godot` 임포트 캐시를 다른 트리에서 복사해 오지 마라. 대상 씰은 임포트가 필요 없다.
- 헤드리스 로드에서 LFS 포인터 때문에 나는 오류는 **환경 사유로 분리 보고**하라(기존 관례). 코드 RED 와 섞지 마라.
- 착지 후 트리는 관제탑이 삭제한다. 세션은 트리를 `worktree lock` 하지 마라(정리를 막는다).

## 확정 진단 — 관제탑이 직접 검증했다

세 오너 모듈과 세 소스-계약 씰은 **전부 tracked·클린·HEAD** 다. 소비자만 안 들어왔다.

| | HEAD | 본 트리 WIP |
|---|---|---|
| `stage3_playfield_renderer.gd` 의 `Stage3EllipseGeometryCache` 참조 | **0** | 2 |
| `Stage3PlayfieldPresentationState` 참조 | **0** | 4 |
| `Stage3PlayfieldTextureCache` 참조 | **0** | 8 |

HEAD 의 렌더러는 아직 원시 mirror 사전을 직접 소유하고 추출된 오너 셋을 하나도 부르지 않는다.
씰 셋(`stage3_ellipse_geometry_cache_smoke`·`stage3_playfield_presentation_state_smoke`·
`stage3_playfield_texture_cache_smoke`)이 그래서 RED 다. 전형적 GRT-031.

### ★사슬 검사 결과 — 단독 착지가 성립한다

렌더러 WIP 가 부르는 오너 API 를 전수 대조했다. `texture_cache` 의 `build_border_image`·`get_checker_texture`·
`draw_image_*` 7종·`point_in_polygon`·`get_*_color_for_phase` 2종·색 상수 3종 — **전부 HEAD 판 오너에 이미 있다.**
다른 오너 둘의 상수(`HEART_PARTICLE_LIMIT`·`STADIUM_SPARK_BURST_SEC`)도 HEAD 에 있다.
즉 렌더러 한 파일만 넣으면 된다. 오너 WIP 를 동반할 필요가 없다.

## 착지 범위 — 한 파일

```
M   godot/scripts/stages/stage3/stage3_playfield_renderer.gd    (+149 / -388)
```

## ★착지 금지 — `stage3_playfield_texture_cache.gd` 의 더티 WIP

같은 폴더의 오너 하나가 더티(+39/-19)인데 **이 배치의 것이 아니다.** 낡은 판석(worn-flagstone) 리라이트로,
체커 규칙을 `(tile_column * 31 + tile_row * 17 + safe_phase * 13) % 5 == 0` 으로 바꾼다.
그러면 픽셀 `(60,10)` 이 비교대(non-alternate)가 되어 `stage3_playfield_texture_cache_smoke` 의
`Color8(65,53,75,255)` 프로브가 깨진다. 팔레트/패턴 WIP 는 짝 테스트 갱신과 함께 별도 배치다.
**렌더러는 HEAD 판 texture_cache 와 짝을 이룬다.** 이 파일을 후보에 넣지 마라.

다른 stage3 더티 5종(`curse_control_input_proxy`·`menhera_skill_effect_renderer`·`pillar_background`·
`pillar_background_assets`·`tail_whip_geometry`)도 오너를 참조하지 않는 별건이다. 넣지 마라.

## 두 번째 항목(선택, 분리 커밋) — 쿠로미 각성 임계 스테일 1건

`stage3_kuromi_fracture_particles_smoke.gd` 가 기준선 RED 다: `reaching 2 points should arm Kuromi awakening`.
클러스터 진단은 "각성 임계 리밸런스 **2 → 3** 이 생산에 착지됐는데 스모크가 2 를 하드코딩"이다.
생산 상수를 찾아 **3 이 현행 정본임을 확인한 뒤** 테스트의 2 를 3 으로 고쳐라. 생산은 건드리지 마라.
정본이 3 이 아니면 거기서 멈추고 보고하라. **렌더러 착지와 별도 커밋**으로 나눠라.

## 이미 닫힌 것 — 다시 조사하지 마라

기준선 RED 였던 `stage3_boss_skill_payload_factory`·`stage3_map_port`·`stage3_tail_whip_budget` 은
`stage3_boss_skill_state.gd` 에서 이동한 상수(`WIDTH`·`KUROMI_SPIT_SOUND_LEAD_FRAMES`·`TAIL_POINT_COUNT`)
파스 오류였고 **R1 `c6599c72b` 가 이미 고쳤다.** 현 HEAD 에서 GREEN 이어야 한다. 전/후 표에 대조군으로만 넣어라.

## 요구

1. 격리 트리(skip-smudge)를 만들고 렌더러 한 파일을 본 트리에서 복사하라. SHA-256 대조.
2. **대상 3종 전/후 표.** 3/3 이 목표다. HEAD 실패 원문을 인용하라.
3. **반증 레그.** 렌더러를 HEAD 판으로 되돌리면 3종이 다시 RED 가 되는지 확인하고 원복하라.
4. **형제 회귀.** `stage3_*` 전수(19종). 신규 RED 0 을 표로. 위 "이미 닫힌 것" 3종이 GREEN 인지 함께 보여라.
   `texture_cache` 씰의 `(60,10)` 프로브가 HEAD 판 오너로 통과하는지 명시하라.
5. 쿠로미 항목을 하면 정본 확인 근거(파일:행)와 함께 별도 커밋으로.
6. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드(포인터 오류는 분리), `git diff --check`, 락스텝 352 불변.
7. **격리 브랜치에 커밋하고 tip 을 보고하라.**

## 수용 기준

- 대상 3/3 GREEN, 반증 RED→GREEN, `stage3_*` 신규 RED 0.
- 후보가 렌더러 한 파일뿐임을 `git diff --name-only <base>..<tip>` 으로 증명.
- (선택) 쿠로미 1건: 정본 근거 + 별도 커밋.
- 트리 크기 보고(skip-smudge 로 몇 GB 였는지 — 위생 규칙의 효과 측정).

## 보고 형식

SHA 대조 / 3종 전후 표 / 반증 / stage3 전수 표 / (쿠로미) / 트리 크기 / 후보 tip.
