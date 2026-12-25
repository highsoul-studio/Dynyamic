#!/bin/zsh
# bench.swift 를 빌드해 돌린다(약 50초). 사용: tools/bench.sh [카드:캐릭터:배경,…]
set -e
cd "${0:A:h}/.."
mkdir -p build
swiftc -swift-version 5 tools/bench.swift -o build/bench
build/bench "$PWD/web" "$@"
