#!/bin/zsh
# 스크린샷 원본을 찍는다. 디버그 빌드의 -practice… 인자로 화면을 바로 연다.
# 사용법: scripts/capture_raw.sh <iphone|ipad> <시뮬레이터 UDID> <.app 경로>
# 결과: docs/screenshots/raw/<기기>/<언어>/NN-*.png. 하나라도 못 찍으면 끝 코드 1.
set -u
KIND=$1 UDID=$2 APP=$3
ROOT=${0:A:h:h}
ID=com.leeo.DividendFarm
FAILED=0
EXTRA=()
[[ $KIND == ipad ]] && EXTRA=(-hideStatusBar)   # 아이패드 상태 막대의 날짜는 시스템 언어로만 나온다

xcrun simctl uninstall $UDID $ID 2>/dev/null
xcrun simctl install $UDID "$APP" || exit 1
xcrun simctl status_bar $UDID override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4

shot() { # 이름 [실행 인자...]
  local out=$ROOT/docs/screenshots/raw/$KIND/$L/$1.png; shift
  mkdir -p ${out:h}; rm -f $out
  xcrun simctl launch --terminate-running-process $UDID $ID -AppleLanguages "($L)" -practiceDemo -didWalk YES -didRunClock YES $EXTRA "$@" >/dev/null && sleep 5
  xcrun simctl io $UDID screenshot $out >/dev/null 2>&1
  [[ -s $out ]] || { echo "못 찍음: $out"; FAILED=1; }
}

for L in ko en; do
  shot 01-farm
  shot 02-market -practiceSheet market
  shot 03-stock -practiceSheet stock
  shot 04-goals -practiceSheet goals
  shot 05-report -practiceSheet report
done
exit $FAILED
