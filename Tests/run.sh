#!/bin/sh
# Compile et lance les tests des règles, sans Unreal.
set -e
cd "$(dirname "$0")/.."
cmake -S Tests/Core -B build/core > /dev/null
cmake --build build/core -j
ctest --test-dir build/core --output-on-failure
