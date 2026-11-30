#!/bin/bash
set -u
cd "$(dirname "$0")"
mkdir -p build-logs

(cd Packages/DetectorKit && swift test 2>&1) > build-logs/kit-test.log
echo "kit tests exit: $?" >> build-logs/kit-test.log

rm -rf MusicTrainerProbe.xcodeproj
xcodegen generate > build-logs/xcodegen.log 2>&1
XCODEGEN_EXIT=$?
echo "xcodegen exit: $XCODEGEN_EXIT" >> build-logs/xcodegen.log

if [ $XCODEGEN_EXIT -ne 0 ]; then
  echo "SKIPPED: xcodegen failed" > build-logs/app-build.log
  echo "BUILD FAILED" >> build-logs/app-build.log
else
  xcodebuild -project MusicTrainerProbe.xcodeproj -scheme MusicTrainerProbe \
    -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build \
    > build-logs/app-build-full.log 2>&1
  BUILD_EXIT=$?
  grep -E "error:|warning:|\*\* BUILD" build-logs/app-build-full.log | sort -u > build-logs/app-build.log
  if [ $BUILD_EXIT -eq 0 ]; then echo "BUILD SUCCEEDED" >> build-logs/app-build.log
  else echo "BUILD FAILED" >> build-logs/app-build.log; fi
fi

xcodebuild -version > build-logs/toolchain.log 2>&1
swift --version >> build-logs/toolchain.log 2>&1
xcode-select -p >> build-logs/toolchain.log 2>&1

tail -n 5 build-logs/kit-test.log build-logs/xcodegen.log build-logs/app-build.log
