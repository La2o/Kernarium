#!/bin/bash
# Runs the pause policy's own tests on Linux: linux_pause_tests.sh <commit of the sources> <commit of the tests>
# The whole package needs macOS 27; the pause policy is plain Swift, so its files are put in a small package.
set -euo pipefail
SRC=$1; TESTS=$2; P=$RUNNER_TEMP/p; A=Andarium/AndariumCore; G=GuestHost/Core/Sources/GuestHostCore
mkdir -p "$P/Sources/AndariumCore" "$P/Sources/GuestHostCore" "$P/Tests/AndariumCoreTests"
for f in BackgroundMediaMachine BackgroundMode BackgroundModeAvailability BackgroundOffer BackgroundWindow HeldGPUFreezer \
  MediaBridgeModel MediaBridgeProtocol MediaChannelCore MediaCushionPlan MediaRule MediaSessionDump MediaState NowPlayingPlan \
  Pause PauseMedia Adb/GuestRunClock; do
  git show "$SRC:$A/Sources/AndariumCore/$f.swift" > "$P/Sources/AndariumCore/$(basename $f).swift"
done
# The few types they use of another file, as they are written there.
{ echo "import Foundation"; git show "$SRC:$A/Sources/AndariumCore/GraphicsReclaim.swift" \
  | awk '/^public (struct (GuestShellOutput|AndroidProcess)|enum AndroidProcessList|protocol GuestShell)/ {on=1} on {print} on && /^}/ {on=0}'
  git show "$SRC:$A/Sources/AndariumCore/Adb/AdbMessage.swift" | awk '/^extension Data/ {on=1} on {print} on && /^}/ {on=0}'; } > "$P/Sources/AndariumCore/GuestShell.swift"
# SystemInfo reads the package's resources; of it, only this value is asked here.
echo 'public struct SystemInfo: Sendable { public var mediaBridge: Int? }' > "$P/Sources/AndariumCore/SystemInfo.swift"
for f in $(git grep -lE "(class|struct|enum|protocol) (RunSpace|SpacePauseEffects|SpacePauser|SpaceSuspension|SuspensionCheck|MonotonicClock|Bytes)\b" "$SRC" -- "$G"); do
  git show "$f" > "$P/Sources/GuestHostCore/$(basename "$f")"
done
for f in PauseMediaTests PauseKeptTests PauseShellTests HeldGPUFreezeControllerTests MediaModelTests MediaModelOracles \
  MediaModelGhost MediaReviewReplayTests MediaCushionPlanTests MediaFixtures ScratchDirectory; do
  git show "$TESTS:$A/Tests/AndariumCoreTests/$f.swift" > "$P/Tests/AndariumCoreTests/$f.swift"
done
if [ -n "${UNGUARDED:-}" ]; then
  sed -i -e 's/let tellsTheApplication = resuming == 0 \&\& !gpuAlreadyHeld/let tellsTheApplication = !gpuAlreadyHeld/' \
    -e 's/effectiveRun.allowsMedia \&\& env.displayActive == true$/env.displayActive != false/' "$P/Sources/AndariumCore/BackgroundMediaMachine.swift"
  grep -A1 "let tellsTheApplication" "$P/Sources/AndariumCore/BackgroundMediaMachine.swift"
fi
cat > "$P/Package.swift" <<'EOF'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "PausePolicy", targets: [
    .target(name: "GuestHostCore"),
    .target(name: "AndariumCore", dependencies: ["GuestHostCore"]),
    .testTarget(name: "AndariumCoreTests", dependencies: ["AndariumCore", "GuestHostCore"]),
])
EOF
cd "$P"; swift --version 2>&1 | head -2
swift build --build-tests > build.log 2>&1 || { grep -E "error" build.log | grep -vF '`-' | sort -u | head -60; exit 2; }
swift test --skip-build > test.log 2>&1 && ok=0 || ok=1
grep -E "✘ Test|recorded an issue|Test run with|Fatal|error:" test.log | cut -c1-330 | sort | uniq -c | head -80
exit $ok
