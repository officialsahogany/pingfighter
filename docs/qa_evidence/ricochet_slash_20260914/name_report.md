# 검기파 명칭 확정 — 2026-09-14

사용자 확정명 `검기파`를 RS-3 후보 `478ad73ae7ed9efdef8d0f12e4ac6e710d375735` 위에 반영했다.
브랜치: `codex/viper-ricochet-slash-rs3-20260914`. 관제탑 착지 대기 후보이며 본 트리 편집·통합·푸시는 하지 않았다.

한국어 초식명은 `검기파`, 획득 비급명은 `검기파 비급`, 비급 설명은 `검기파 초식 비급`으로 변경했다.
현재 v2 오브·비급 manifest의 한국어 표시명과 후보 README도 일치시켰다.
내부 식별자, 다른 언어 번역, 기력 90·쿨타임 7초·속도 25.35, 아이콘 PNG는 그대로다.

## 검증

- GREEN: `run_smoke_tests.ps1` wrapper exit 0, PASS=2 FAIL=0. `viper_ricochet_slash_smoke` 500 checks / 0 failures와 `runtime_perk_debug_picker_tabs_smoke: ok`.
- 기존 부정 검증도 포함: 기력 89 차단 / 90 발동, 쿨타임 중 재발동 차단, 지연·혼합·동시 입력 차단. 검출 경로 변경이 없어 기존 부정 테스트를 재사용했다.
- GREEN: 변경한 두 `.gd`의 `run_warning_scan.ps1 -Paths` wrapper exit 0, 경고 없음.
- GREEN: 실제 tooltip renderer를 호출한 `run_ricochet_slash_windowed_qa.ps1` wrapper exit 0, Vulkan 760×750. [검기파 툴팁](name_tooltip_300px.png)을 육안 확인했다. 설명 4줄 / 허용 6줄.
- 런타임 getter 관측: `NAME_QA skill=검기파 manual=검기파 비급 cost=90.0 cooldown=7.0`. QA 도구에는 외부 출력 경로와 이름 관측만 임시로 추가했고 실행 완료 후 원복했다.
- GREEN: `git diff --check`, 활성 `.gd` / `.ps1`의 `반탄검기` 잔존 0건, 기력 90 소모 번역 키 6건 / 기존 80·120 키 0건.
- ENVIRONMENT RED: 전체 `run_headless_load_check.ps1` wrapper exit 1 / engine exit 0. graceful shutdown 완료. 기존 누락 에셋으로 ERROR 22,537 / SCRIPT ERROR 22가 발생했다. 직전 RS-3 실행과 같은 건수이며 Tower·메뉴 이미지 preload 실패와 종속 컴파일 오류가 남는다. 전체 프로젝트 GREEN은 아니다.

원본 로그는 `E:/claude_tmp/ricochet_name_{smokes,warnings,vulkan,headless}_20260914.log`에 보존했다.
각 SHA256은 순서대로 `aba5ec1bc0faf792ebdd5778a6fd9ec037a56ab65186211b2c3aaec6993ea24b`, `2ca069a9f9cae3d1ef6b6dc2ec9ce1c4c2f9ab210c24a0b006f20a8ba7fbd6f5`, `c3998353ec4bac3ad6ba11c3bfb61e104e8e3ab05bb3be941e2b439a9d953a93`, `1cfaae92f20e084f3d0c02b25ee7abbc04bac5ea260017c78de46136479a490b`이다.

런타임 PNG SHA256은 오브 `1e9d70ca4a1b253fe3bd201fe553d809db9086362029c924dfb13dcea2596bd6`, 비급 `53e198867a652a14233c4caa7566164ffa0b3be74a8de040c5b4fa348c814042`로 RS-3와 동일하다.
