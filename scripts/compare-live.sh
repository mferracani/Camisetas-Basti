#!/bin/bash
# Run from any checkout containing the baseline object. No simulator or app data.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp "${SCENARIOS:-scripts/CompareLive.swift}" "$work/main.swift"
base=${BASE:-513bda1aa9d46b2872cbd69bfafaa4a5d8867d75}
# Extract the actual shared value types without building the SwiftUI host.
{
  echo 'import Foundation'
  git show "$base:Views/TournamentSimulatorView.swift" |
    sed -n '/^enum MatchSide:/,/^}/p; /^struct MatchGoalEvent:/,/^}/p'
  git show "$base:Models/MatchSimulation.swift" |
    sed -n '/^struct PitchPoint:/,+2p'
  echo '}'
  git show "$base:Models/MatchSimulation.swift" |
    sed -n '/^struct MatchPlayerRef:/,/^}/p; /^extension MatchSide {/,/^}/p'
  sed -n '/^struct MatchFootballer:/,/^}/p; /^struct MatchChanges {/,/^}/p' Models/MatchSimulation.swift
  echo 'enum MatchPresentation {'
  git show "$base:Models/MatchPresentation.swift" | grep 'static let shotImpactProgress ='
  echo '}'
} > "$work/Types.swift"
for version in "$base" working; do
  for name in LiveMatch LiveBall LiveTactics; do
    if [[ "$version" == working ]]; then
      cp "Models/$name.swift" "$work/"
    else
      git show "$version:Models/$name.swift" > "$work/$name.swift"
    fi
  done
  echo "$version"
  swiftc -O -whole-module-optimization "$work"/*.swift -o "$work/compare"
  "$work/compare"
done
