# RS-8 검기파 — 관제탑 검토 후보

작업 시작 시 본 트리 최신 HEAD `893b2496d213891b90935e2dbd626df7eb147b04`를 기준선으로 고정했다.
`cb1145fe5`의 후손임을 확인했으며, 브랜치는 `codex/viper-ricochet-slash-rs8-20260914`다.
지시문이 지정한 경량 트리 `E:/codex_tmp/bosspong_ricochet_rs6_20260914`를 재사용했다.
재사용 직전 detached HEAD는 `cb1145fe55fe9fe499a74bfc46de4e5a510889bb`, porcelain은 0이었다.
본 트리 편집·통합·푸시는 하지 않았다. 착지는 관제탑 소관이다.

## 구현과 범위

- 캡슐 앞 32·뒤 88·반지름 26. 공과 보스 모두 기존 캡슐·스윕 경로가 새 상수를 사용한다.
- 접선 속도는 `lerpf(ball_vel.dot(tangent), velocity.dot(tangent), 0.8)`이다.
  `velocity`는 해당 검기의 현재 속도이며, 접선 방향 상대 속도를 매 밀기 프레임마다 1/5로 줄인다.
- 앞면 한계는 `PUSH_FRONT_COS = 0.2588190451`, 즉 75°다.
  기존 capture와 유지 중 이탈 검사가 같은 상수를 사용한다.
- 법선 속도의 max, 겹침 해소, 거리 여유 6, 최대 유지 18프레임, 보스·수명·reset 해제,
  자유 이탈 시 속도 비덮어쓰기, 옆면 flick, 이탈 쿨 4, 넉백 25.2를 유지했다.
  자석이나 중심 복귀를 추가하지 않았다.
- 프로덕션 변경은 상수와 `apply_ball_motion`의 접선 계산 한 줄뿐이다.
  나머지 모든 런타임 함수·`draw_effects`·`sync_fx_host`·`get_actor_draw_context`·FX 호스트와
  FX 씰 파일은 기준선과 동일하다. [정확한 범위·함수 해시](rs8_scope.txt).

## 기하와 유지 실측

공 반지름 14.3에서 중심선 포함 범위는 `[-128.3, +72.3]`이다.
기존 miss인 -117·+63은 hit로 바뀌며, -128.2/+72.2는 hit, -128.4/+72.4는 miss다.
옆면 거리 40.2/40.4도 hit/miss로 검사했다. 보스 6×6 rect 중심의 포함 범위는
`[-117, +61]`이며, 기존 miss -106 및 모서리 (45,19)가 hit로 바뀐다.
좌우 경계·모서리 실제 거리·스윕·벽 반사 시 잘못된 연결선 거부를 검사했다.

- 정면 8a: 캡슐 앞끝 거리 40.3, 검기 중심 거리 72.3으로 18프레임 유지.
- 접선 6px 8k: 양쪽 모두 18프레임 유지, frame 18 만료 해제, 정상 공 이동 19회, 기력 지급 1회.
- 접선 18px 8b: 양쪽 모두 **frame 7 자유 이탈**, 속도 28.6416 유지, 재포획은 f+4.
  초기 상대 접선 속도가 1/5로 줄고, 이탈 프레임에 강제 속도 결과가 없음을 검사했다.
- 75° 경계 8b: 70.1°/74.9° 접촉은 밀기, 75.1°는 flick.
  별도 유지 중 추적은 69.9°에서 시작해 frame 1의 74.9°에서 유지하고 frame 2의 75.1°에서
  속도 덮어쓰기 없이 이탈한다. 거리 조건은 40.2로 유지하여 각도만 검사한다.

### 지시문의 예상과 실제로 다른 두 지점

기존 8b의 공 속도 `d*8 + n*8`을 그대로 두고 새 반지름·마찰을 적용하면 frame 18 만료까지 유지된다.
따라서 자유 이탈을 검사하는 새 8b는 마주 오는 공 `normalize(-d*26 + n*8)*26`을 사용한다.
벽·보스 간섭을 피하도록 원점을 (200,600)으로 옮겼다. **기존 입력 그대로의 2→7 비교는 아니다.**
6px 8k는 기존 `d*8+n*8` 입력을 유지한다. 탐색 로그의 기존 입력 실측은
`RS8_PROBE offset=18 along=8 side=8 exit=18`이다. 탐색 도구는 공식 씰 terminal이 없어 wrapper exit 1이며,
그 로그를 기능 GREEN으로 사용하지 않았다.

새 18px 사례는 이탈 직전 거리 **46.3913 > 40.3+6**, 각도 **37.151°**다.
따라서 75→70° 반증만으로 이 사례의 frame 7이 앞당겨지지는 않는다.
각도 반증은 위의 별도 8b 유지 추적으로 검출한다. 70°로 되돌리면 74.9°에서 frame 1 조기 이탈한다.
명시 수식을 유지했으며 예상 프레임에 맞추기 위해 거리 여유나 다른 물리 상수를 바꾸지 않았다.

## 검증 결과

| 분류 | 결과 |
| --- | --- |
| 기능 GREEN | 검기파 1,998 checks / 0 failures, `chaos_spear_hit_release`, `perk_fusion_character_skill_edge` 통과 |
| FX 계약 불일치 RED | 기존 FX 씰 88 checks / 7 failures. 합산 wrapper exit 1, `PASS=3 FAIL=1 TOTAL=4`. 아래 제한 참조 |
| Warning GREEN | 접촉 GDScript 3개, wrapper exit 0, 경고 0 |
| Vulkan GREEN | wrapper exit 0, `RS1_WINDOWED_QA_PASS exit=0 Vulkan 760x750`, 캡처 2장 육안 확인 |
| 의도된 RED | 마찰 0: 66 failures, 반지름 22: 351 failures, 70°: 10 failures(각도 추적 frame 1 조기 이탈 포함). 각 wrapper exit 1 / SCRIPT ERROR 0 |
| Headless 환경 RED | wrapper exit 1 / engine exit 0, 정상 종료 마커. ERROR 22,816 / SCRIPT ERROR 22. SCRIPT ERROR 메시지·횟수는 기존 RS-7 실행과 동일 |

합산 검사는 각도 유지 추적 보강 전 검기파 1,990 checks 상태에서 실행했다.
보강 후 검기파만 다시 실행했고, 경고 검사도 다시 수행했다. 프로덕션 코드는 동일하다.
전체 프로젝트 또는 nightly GREEN을 뜻하지 않는다.

### FX 씰 제한

RS-8 §1은 FX 씰 편집을 접촉 반지름 리터럴 22를 `Runtime.PROJECTILE_RADIUS`로 바꾸는 한 줄만 허용한다.
기준선 파일은 이미 그 상수를 참조하므로 허용 범위 안에서 고칠 부분이 없다.
실패 7개는 두 레그의 고정 **frame 2 이탈** 가정과 그로부터 파생된 release/ember/ribbon 검사다.
같은 FX 파일에 런타임만 기준선의 정확한 Git blob으로 잠시 되돌렸을 때 **88/0, wrapper exit 0**을 확인했다.
이후 후보 런타임을 복구하고 SHA256 일치를 확인했다. 이번 실패는 기존 환경 RED와 구분되는 새 동작과 씰의 불일치다.

두 레그가 실제 해제 프레임을 기다리도록 하는 수정안을
`E:/codex_tmp/rs8_fx_seal_proposal.patch`에 준비하고 범위 확대를 질의했지만, 별도 허용을 받지 않아
후보에는 포함하지 않았다. 관제탑은 이 불일치를 해결한 뒤 FX 씰을 다시 검증해야 한다.

## 캡처와 증거

- [접선 6px, +12프레임](rs8_offset6_frame12.png): `carrying=true`, 남은 유지 6, 속도 28.0041,
  `released=false`, `skip=false`.
- [접선 18px, 이탈 순간](rs8_offset18_exit.png): frame 7, `carrying=false`, 속도 28.6416,
  `released=true`, `skip=false`.
- 실제 Player 두 번 탭 발동 후 생산 BallUpdate/물리/스텝과 기존 FX 호스트를 사용했다.
  통제된 공 배치는 각 씰과 같으며, 기존 FX 그림을 수정하지 않았다.
- [정방향·FX 기준선·경고·Vulkan 로그](rs8_validation.txt), [반증 로그](rs8_reverse.txt),
  [환경 분류](rs8_environment.txt), [소스·로그·PNG 해시](rs8_provenance.json).

기존 경량 캐시를 유지했으며 새 에셋 hydration/import나 캐시 staging은 하지 않았다.
원본 로그는 `E:/codex_tmp/rs8_*_20260914.log`, 증거 패커는 `E:/codex_tmp/rs8_pack_evidence.py`다.
