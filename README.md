# 별을 품은 섬

화면 아래에 띄워 두는 Windows 데스크톱 방치형 게임입니다. 공부하거나 일하는 동안 등대가 별빛을 모으고, 렌즈 3칸의 순서를 바꿔 수확을 키우면서 어두운 섬과 별자리를 하나씩 밝힙니다.

**▶ [게임 내려받기 (Windows 64비트)](../../releases/latest)** · Godot 4.8 · GDScript · 한국어/영어

![띠 모드](docs/images/strip.png)
*띠 모드: 작업표시줄 바로 위에 떠 있고, 빈 하늘은 투명해서 뒤에 있는 창이 그대로 눌립니다. (사진의 회색은 뒤에 둔 창입니다)*

![창 모드](docs/images/window.png)
*창 모드: 봄 섬 3개를 모두 밝혀 "봄의 대곡선"이 이어진 모습*

| 렌즈 배치 | 별똥별 |
|---|---|
| ![렌즈](docs/images/lens.png) | ![별똥별](docs/images/meteor.png) |

## 실행 방법
1. [Releases](../../releases/latest)에서 zip을 받아 압축을 풉니다.
2. `StarIsland.exe`를 켭니다. `StarIsland.pck`는 같은 폴더에 있어야 합니다.
3. 서명하지 않은 개인 제작 파일이라 Windows가 "PC 보호" 창을 띄울 수 있습니다.

저장은 이 컴퓨터의 `%APPDATA%\StarIsland`에만 하고, 인터넷에 연결하지 않습니다.

## 게임 내용
- 봄 섬 3개(큰곰자리, 목동자리, 처녀자리)와 마지막 별자리 연출
- 렌즈 4종을 3칸에 놓는 순서 퍼즐, 업그레이드 4종, 섬마다 렌즈 의뢰 하나
- 집중 항해 타이머(15, 25, 50분), 별똥별, 꺼 둔 동안의 보상
- 띠와 창 전환, 한국어와 영어, 다중 모니터와 화면 배율

## 기술적으로 볼 만한 곳
| 문제 | 푼 방법 | 코드 |
|---|---|---|
| 바탕화면 위에 떠 있으면서 하던 일을 막지 않기 | 투명 창에 섬과 바다 모양의 클릭 영역만 두고, 띠를 눌러도 쓰던 메모장에 글이 계속 써지게 앞 창이 되지 않음 | [window_manager.gd](scripts/autoload/window_manager.gd), [window_layout.gd](scripts/platform/window_layout.gd) |
| 저장이 깨져도 진행을 잃지 않기 | 임시 파일에 쓰고 바꾸기, 백업, 못 읽는 파일은 덮기 전에 보관, 다른 프로그램이 잠깐 잡고 있으면 다시 시도 | [save_service.gd](scripts/autoload/save_service.gd) |
| 두 번 켜서 저장이 덮이는 것 막기 | 먼저 켠 게임이 표시 파일을 열어 둠. 강제 종료 뒤에는 남은 파일을 지우고 켜짐 | [single_instance.gd](scripts/platform/single_instance.gd) |
| 렌즈 순서에 따라 달라지는 수확 | 화면과 떼어 놓은 순수 계산으로 만들어 테스트하기 쉽게 함 | [lens_pipeline.gd](scripts/domain/lens_pipeline.gd), [production_model.gd](scripts/domain/production_model.gd) |
| 그림 파일 없이 그리기 | 섬, 바다, 별자리, 별똥별을 코드와 셰이더로 그림(실행 파일 아이콘은 제외) | [scripts/world/](scripts/world) |

### 폴더
- `scripts/domain` 규칙과 계산(화면을 모름) · `scripts/autoload` 상태, 저장, 창 · `scripts/ui`, `scripts/world` 화면
- `data/*.tres` 비용과 배율 같은 숫자 · `i18n/strings.csv` 모든 화면 글 · `tests` 테스트

## 확인한 것
- 자동 테스트 219개 통과: `bash tests/run.sh` (Godot 4.8 필요, 다른 곳에 있으면 `GODOT_BIN`에 실행 파일 위치)
- 내보낸 실행 파일로 섬 3개를 밝힌 상태에서 30분 측정: FPS 30 유지, CPU 평균 띠 0.97%, 창 0.84%, 메모리 증가 없음 (Ryzen 5 5600, GTX 1650, PC 전체 CPU 기준)
- 직접 빌드: `powershell -ExecutionPolicy Bypass -File tools/build_release.ps1` (Godot 4.8 내보내기 템플릿 필요)

## 만든 방법과 AI 사용
1인 개발이고, AI 코딩 도구를 많이 썼습니다.

- **제가 한 일**: 무엇을 만들지와 게임의 범위를 정하고, 설계안과 화면 시안을 고르고, 직접 플레이하며 고칠 점을 찾았습니다. 예를 들어 띠를 누르면 메모장에 글이 끊기는 문제, 은색 별빛과 헷갈리던 별똥별, 뜻을 알기 어려운 렌즈 이름을 플레이 중에 찾아 고칠 방법을 정했습니다. 게임에 쓴 소리도 직접 듣고 확인했습니다.
- **Claude Code와 Codex가 한 일**: 코드와 테스트를 썼고, 한쪽이 쓴 코드는 다른 쪽이 리뷰하게 했습니다.
- **그림**: 섬, 바다, 배, 빛 효과와 아이콘은 AI가 쓴 코드로 그린 것입니다. 이미지 생성 결과는 게임에 넣지 않았습니다.
- **글**: 화면 문구(한국어, 영어)는 AI로 썼습니다.
- **소리와 글꼴**: 소리 3개는 CC0, 글꼴 2개는 OFL입니다. 출처는 [docs/legal.md](docs/legal.md)에 있습니다.

## 라이선스
코드와 그림은 [모든 권리를 보유합니다](LICENSE). 읽고 해 보는 것은 괜찮지만 복사하거나 다시 배포할 수는 없습니다. 글꼴, 소리, Godot은 [각자의 라이선스](licenses/)를 따릅니다.
