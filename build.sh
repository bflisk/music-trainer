#!/bin/bash
set -u
cd "$(dirname "$0")"
mkdir -p build-logs

(cd Packages/DetectorKit && swift test 2>&1) > build-logs/kit-test.log
echo "kit tests exit: $?" >> build-logs/kit-test.log

(cd Packages/MusicCore && swift test 2>&1) > build-logs/core-test.log
echo "core tests exit: $?" >> build-logs/core-test.log

(cd Packages/PracticeModel && swift test 2>&1) > build-logs/model-test.log
echo "model tests exit: $?" >> build-logs/model-test.log

(cd Packages/PracticeEngine && swift test 2>&1) > build-logs/engine-test.log
echo "engine tests exit: $?" >> build-logs/engine-test.log

(cd Packages/PracticeStore && swift test 2>&1) > build-logs/store-test.log
echo "store tests exit: $?" >> build-logs/store-test.log

(cd Packages/DetectorAdapter && swift test 2>&1) > build-logs/adapter-test.log
echo "adapter tests exit: $?" >> build-logs/adapter-test.log

(cd Packages/PracticeSession && swift test 2>&1) > build-logs/session-test.log
echo "session tests exit: $?" >> build-logs/session-test.log

rm -rf MusicTrainer.xcodeproj MusicTrainerProbe.xcodeproj
xcodegen generate > build-logs/xcodegen.log 2>&1
XCODEGEN_EXIT=$?
echo "xcodegen exit: $XCODEGEN_EXIT" >> build-logs/xcodegen.log

if [ $XCODEGEN_EXIT -ne 0 ]; then
  echo "SKIPPED: xcodegen failed" > build-logs/app-build.log
  echo "BUILD FAILED" >> build-logs/app-build.log
  cp build-logs/app-build.log build-logs/trainer-build.log
else
  xcodebuild -project MusicTrainer.xcodeproj -scheme MusicTrainerProbe \
    -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build \
    > build-logs/app-build-full.log 2>&1
  BUILD_EXIT=$?
  grep -E "error:|warning:|\*\* BUILD" build-logs/app-build-full.log | sort -u > build-logs/app-build.log
  if [ $BUILD_EXIT -eq 0 ]; then echo "BUILD SUCCEEDED" >> build-logs/app-build.log
  else echo "BUILD FAILED" >> build-logs/app-build.log; fi

  xcodebuild -project MusicTrainer.xcodeproj -scheme MusicTrainer \
    -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build \
    > build-logs/trainer-build-full.log 2>&1
  TRAINER_EXIT=$?
  grep -E "error:|warning:|\*\* BUILD" build-logs/trainer-build-full.log | sort -u > build-logs/trainer-build.log
  if [ $TRAINER_EXIT -eq 0 ]; then echo "BUILD SUCCEEDED" >> build-logs/trainer-build.log
  else echo "BUILD FAILED" >> build-logs/trainer-build.log; fi
fi

xcodebuild -version > build-logs/toolchain.log 2>&1
swift --version >> build-logs/toolchain.log 2>&1
xcode-select -p >> build-logs/toolchain.log 2>&1

tail -n 5 build-logs/kit-test.log build-logs/core-test.log build-logs/model-test.log build-logs/engine-test.log build-logs/store-test.log build-logs/adapter-test.log build-logs/session-test.log build-logs/xcodegen.log build-logs/app-build.log build-logs/trainer-build.log
