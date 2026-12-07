# 몰랑탑 — 자동 작업용 안내

Godot 4.7.2 · 폰 웹(GitHub Pages)으로 플레이 · 사용자는 한국어로 결과를 받아요.

- **AI 협업 공용 지침 (GPT·Claude·Codex)**: [docs/ai/AI_STUDIO_RULES.md](docs/ai/AI_STUDIO_RULES.md) — 역할·업무 카드·인계·모델 올리기·사용자 승인. 시작할 때 [docs/ai/TASK_QUEUE.md](docs/ai/TASK_QUEUE.md) 와 [docs/ai/HANDOFF.md](docs/ai/HANDOFF.md) 최신 줄을 확인해요.
- **게임 방향과 스스로 결정하는 규칙**: [docs/자동개발-지침.md](docs/자동개발-지침.md) — 「머지 판 + 방치 섬」. 기획 판단은 묻지 말고 정해서 만들고 [docs/자동개발-결정기록.md](docs/자동개발-결정기록.md) 에 남겨요. `[사용자 결정]`·결정 기록의 `확인함`/`바꿈` 은 그대로 따라요.
- **밸런스**: 감으로 정하지 말고 직접 플레이·봇으로 재서 [docs/밸런스-기준.md](docs/밸런스-기준.md) 의 목표와 방법대로
- **할 일 순서**: [docs/야간개발-로드맵.md](docs/야간개발-로드맵.md) (F 가 맨 앞)
- **화면·색·글자 기준**: [docs/아트-UI-가이드.md](docs/아트-UI-가이드.md), 값은 `scripts/ui/mol.gd`
- 저장 호환을 깨지 않기(새 `Save.d` 키는 없으면 기본값), 수치는 `data/*.json`, 새 기능은 `data/features.json` 스위치 뒤에.
- 테스트 스크립트는 `_` 로 시작하는 이름(.gitignore)이나 저장소 밖에 두고 커밋하지 않기.
- **브랜치·push 규칙은 각 예약 작업 설명이 우선**이에요(예: 새벽 개발은 백업 태그 후 main, 야간 QA 는 `qa/날짜` 브랜치 + PR, 작업 기록은 devlog/ 만). 다른 브랜치(flora-isle·proto/* 등)는 건드리지 않기.
