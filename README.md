# 배당목장 (Dividend Farm)

게임 돈으로 투자를 미리 겪어 보는 픽셀 목장 게임입니다. iPhone · iPad, iOS 17 이상, 한국어 · 영어.
무료이고 계정 · 광고 · 결제 · 인터넷 연결이 없습니다.

배당주는 오리, 채권은 닭, 성장주는 나무입니다. 배당은 알로 쌓이고, 알로 같은 자산을 다시 사면 부화(재투자)해 무리가 커집니다.

## 게임

시드와 꿈을 고르고 시작해 시장에서 사고팝니다. 시간은 저절로 흐르지 않고 흐르기 · +1주 · +1달로 직접 보냅니다.
달마다 품삯이 들어오고 운영비와 생활비가 나가며, 해마다 성적표가 나옵니다.

시장은 `DividendFarm/Game/Practice/PracticeModel.swift` 에 있습니다. 종목마다 장기 성장률과 출렁임이 정해져 있고 시세는 매일 난수로 만듭니다.
가끔 실제로 있었던 일(`PracticeHistory.swift`)이 무작위로 일어나고, 낙폭과 회복 기간은 그때를 닮았습니다. 종목은 모두 지어낸 것입니다.

돈은 콩이고 외국 돈은 솔입니다. 환율은 시장의 건초 솔(SOL) 값이라 매일 움직입니다.

자산 비유는 오리(배당주·ETF), 닭(채권), 나무(성장주), 벌통(금), 건초 더미(달러·외화), 밀밭(원자재), 버섯(암호화폐), 우물(현금)이에요. `Shared/AnimalKind.swift`에 모여 있어요.

## 픽셀 UI

모든 화면은 `DividendFarm/Support/PixelKit.swift`의 픽셀 부품(화면 틀, 섹션, 입력칸, 스위치, 선택지, 확인창, 캔들·선·막대 차트)으로 만들어요.
글자는 읽기 쉽게 시스템 글꼴(둥근 디자인)을 써요. 틀과 그림만 픽셀이에요.
시세 색은 한국 관례대로 오름 빨강, 내림 파랑이에요.

## 조작

탭 대신 하늘에 떠 있는 2.5D(아이소메트릭) 목장 섬을 걸어 다니는 게임 화면이에요. 두 손가락으로 확대·축소할 수 있어요. 화면 아무 곳이나 누른 채 끌면 그 자리에 조이스틱이 나타나 농부가 걸어가고, 가까이 간 곳의 동작을 오른쪽 버튼으로 실행해요.
iPad 키보드(WASD, 방향키, 스페이스)와 게임 컨트롤러도 돼요.

## 구조

```
DividendFarm/       앱 (Game 게임 화면, Support 픽셀 부품과 소리)
Shared/             그림, 자산 종류, 숫자 표기
DividendFarmTests/  핵심 기능 시험 (docs/core-features.json 이 가리킨다)
MyFarm/             지금 앱에 들어가지 않는 내 목장과 위젯 코드 (MyFarm/README.md)
docs/               안내 페이지(GitHub Pages)와 스토어 그림
scripts/            배포 전 점검, 스크린샷 찍기, 스토어 그림 만들기
```

## 스크린샷

`scripts/capture_raw.sh <iphone|ipad> <시뮬레이터 UDID> <.app>` 로 원본을 찍고 `python3 scripts/make_store_images.py` 로 그림을 만듭니다.
디버그 빌드의 실행 인자: `-practiceDemo`, `-practiceSheet <market|stock|report|setup|trade|help|goals>`, `-farmZoomOut`, `-music`.
