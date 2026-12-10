#!/usr/bin/env bash
# Draws the vehicles that patrol behind the landing page from the game's own
# painter into site/assets/backdrop/tanks.png (tool/site/backdrop_sprites_test.dart).
# Run it again after a vehicle's look changes.
set -euo pipefail
cd "$(dirname "$0")/../.."
flutter test tool/site/backdrop_sprites_test.dart --run-skipped --tags media
