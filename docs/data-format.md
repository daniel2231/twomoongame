# 데이터 파일 형식 (MVP)

사건, 대사, 엔딩, 밸런스 수치는 모두 `data/` 폴더의 JSON 파일에 있다. 이 파일만 고치면 코드 수정 없이 내용이 바뀐다.
고친 뒤에는 `tests/simulate.gd`를 돌려 오류와 엔딩 분포를 확인한다 (README 참고).

| 파일 | 내용 |
|------|------|
| `balance.json` | 초기값, 밤 감소량, 기온, 한파 강도, 파급 규칙, 위기 회복값 |
| `npcs.json` | NPC 이름, 직책, 담당 메터, 임시 초상 색 |
| `reports.json` | 아침 보고 대사 (전날 선택 언급 + 메터 구간별 기본 대사) |
| `events.json` | 일반 사건(E1~E8)과 위기 사건(C1~C4) |
| `endings.json` | 엔딩 6종, NPC 후일담, 미해결 단서 |

메터 키: `heating`(난방), `supplies`(물자), `security`(치안), `morale`(민심)
NPC 키: `kang`(강서장), `oh`(오매니저), `yoon`(윤연구원), `park`(박대표), `lee`(이도현), `han`(한중위)

## 사건 (`events.json`)

```json
{
  "id": "E3",
  "day": 2,
  "title": "순환펌프 고장",
  "on_enter": { "flags": { "heating_facility": "불안정" } },
  "text": "본문. 줄바꿈은 \n",
  "text_variants": [ { "if": 조건, "append": "\n조건이 맞으면 본문 뒤에 붙는 문장" } ],
  "opinions": [ { "npc": "yoon", "text": "의견", "if": 조건(선택) } ],
  "prompt": "선택지 위 질문 (생략하면 '어떻게 할 것인가?')",
  "choices": [
    {
      "id": "A",
      "text": "선택지 문구",
      "lockable": true,
      "lock_text": "잠겼을 때 이유 (생략 가능)",
      "locked_if": 조건(선택),
      "effects": 효과,
      "aftermath": "결과 화면의 후일담"
    }
  ]
}
```

- `day`가 같은 사건은 파일에 적힌 순서대로 나온다.
- `on_enter`는 사건 화면에 들어갈 때 바로 적용되는 효과다 (단서 +1 같은 것).
- `lockable: true`인 선택지는 **주민 비협조** 상태일 때 잠긴다. 주민 비협조는 두 경우에 생긴다.
  - 밤 판정에서 민심이 30 미만 → 다음 날 사건 전체
  - 위기 사건 C4(불신임 회의) 처리 → 그다음 일반 사건 하나
- 선택지가 모두 잠기면 첫 번째 선택지는 자동으로 풀린다.

### 위기 사건

`crises` 배열에 같은 형식으로 쓰고 `meter`를 지정한다. 어느 메터가 어느 위기 사건으로 이어지는지는 `balance.json`의 `crisis_events`에서 정한다.

## 효과

```json
{
  "set_meters": { "heating": 15 },
  "meters": { "heating": 5, "morale": -10 },
  "population": -5,
  "flags": { "military_deal": true },
  "add": { "deserter_clues": 1 },
  "trust": { "yoon": 1, "park": -1 },
  "conditional": [ { "if": 조건, "effects": 효과 } ]
}
```

적용 순서는 `set_meters` → `meters` → `population` → `flags` → `add` → `trust` → `conditional`이다.
메터는 0~100, 신뢰는 −2~+2, `deserter_clues`는 0~3으로 자른다.

## 조건

빈 조건(`{}`)이나 생략은 항상 참이다.

| 형태 | 예 |
|------|----|
| 메터 | `{ "meter": "morale", "lt": 30 }` |
| 플래그 | `{ "flag": "deserter_fate", "eq": "보호" }` |
| 지난 선택 | `{ "choice": "E1", "eq": "A" }` |
| 신뢰 | `{ "trust": "park", "gte": 1 }` |
| 위기 횟수 | `{ "crisis": "morale", "gte": 2 }` |
| 기타 변수 | `{ "var": "day", "eq": 3 }` (`day`, `population`, `collapse`) |
| 묶음 | `{ "all": [...] }`, `{ "any": [...] }`, `{ "not": 조건 }` |

비교 연산: `eq`, `ne`, `lt`, `lte`, `gt`, `gte`, `in`(배열)

### 주요 플래그

| 플래그 | 값 |
|--------|----|
| `heating_facility` | 정상 / 불안정 |
| `deserter_clues` | 0~3 |
| `deserter_revealed` | true / false |
| `deserter_hold` | 유치장 / 마을회관 (E7) |
| `deserter_fate` | 없음 / 보호 / 인계 / 활용 / 추방 (E8) |
| `military_deal` | E5에서 협조 약속 |
| `military_soft` | E5에서 시늉만 하기로 함 |

## 아침 보고 (`reports.json`)

NPC마다 `callbacks`를 위에서부터 보고 조건이 맞는 첫 줄을 쓴다. 맞는 게 없으면 담당 메터 구간의 `bands` 대사를 쓴다.
구간 경계는 `balance.json`의 `report_bands` (기본: 30 미만 critical, 50 미만 low, 75 미만 ok, 그 이상 high).

## 엔딩 (`endings.json`)

위에서부터 `if`가 맞는 첫 엔딩을 보여준다. 후일담은 신뢰 0 이상이면 `good`, 미만이면 `bad`.
엔딩에 `epilogues`가 있으면 그 NPC는 `default_epilogues` 대신 그걸 쓴다.

## 폰트

웹 빌드는 시스템 폰트를 쓸 수 없어서 `assets/fonts/`의 Pretendard(OFL)를 넣어 두었다.
용량을 줄이려고 한글은 KS X 1001 완성형 2,350자만 남겼다. 드물게 쓰는 글자(예: 똠, 쌰)를 대사에 넣으면 네모로 보일 수 있다.
`tests/simulate.gd`가 데이터 파일의 모든 글자가 폰트에 있는지 검사한다.
