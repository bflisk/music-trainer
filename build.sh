#!/bin/bash
set -u
cd "$(dirname "$0")"
mkdir -p build-logs
(cd Packages/DetectorKit && swift test 2>&1) > build-logs/kit-test.log
echo "kit tests exit: $?" >> build-logs/kit-test.log
xcodegen generate > build-logs/xcodegen.log 2>&1
xcodebuild -project MusicTrainerProbe.xcodeproj -scheme MusicTrainerProbe \
  -destination 'generic/platform=iOS' -quiet CODE_SIGNING_ALLOWED=NO build \
  > build-logs/app-build.log 2>&1
if [ $? -eq 0 ]; then echo "BUILD SUCCEEDED" >> build-logs/app-build.log
else echo "BUILD FAILED" >> build-logs/app-build.log; fi
tail -n 5 build-logs/*.log
