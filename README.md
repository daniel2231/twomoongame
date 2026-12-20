# 두 개의 달 (가제) — MVP

Godot 4.8 / GDScript, 2D, PC 웹(Compatibility 렌더러) 대상.
기획: [docs/game-design-v0.3.md](docs/game-design-v0.3.md) · MVP 스펙: [docs/mvp-spec-v0.1.md](docs/mvp-spec-v0.1.md)

## 구조

```
data/            사건·대사·엔딩·밸런스 (JSON, 형식은 docs/data-format.md)
scripts/
  game_data.gd   data/ 로더 (오토로드 GameData)
  game_state.gd  규칙과 진행 상태 (오토로드 GameState, UI와 분리)
  main.gd        화면 흐름: 타이틀 → 아침 → 보고 → 사건/결과 → 밤 → … → 엔딩
  ui/            HUD, 공통 스타일 (회색 박스)
scenes/main.tscn
tests/
  simulate.gd    무작위 4000판 시뮬레이션 + 폰트 글자 검사
  ui_smoke.gd    실제 화면으로 엔딩까지 버튼 눌러 보기 + 스크린샷
assets/fonts/    Pretendard 한글 서브셋 (OFL)
```

## 실행

에디터에서 프로젝트를 열고 F5. 조작은 마우스, 또는 숫자 키 1~4로 선택지, Enter/Space로 다음.

## 테스트

```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/simulate.gd        # 실패 시 종료 코드 1
godot --path . -s res://tests/ui_smoke.gd -- /tmp/shots    # 화면이 있는 환경에서
```

## 웹 빌드

에디터 > 프로젝트 > 내보내기 > Web, 또는:

```bash
godot --headless --path . --export-release "Web" build/web/index.html
python3 -m http.server -d build/web 8000   # http://localhost:8000
```

스레드 지원을 끈 빌드라 COOP/COEP 헤더 없이 아무 정적 호스팅(itch.io, Netlify, GitHub Pages 등)에 올려도 된다.
GitHub Actions(`.github/workflows/web-build.yml`)가 PR과 main 푸시마다 테스트 후 웹 빌드를 `twomoon-web` 아티팩트로 올린다.
