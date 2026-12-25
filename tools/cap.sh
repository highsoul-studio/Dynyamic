#!/bin/zsh
# cap.swift 를 빌드해 돌린다. 사용: tools/cap.sh [ten,five,two,over,mini,ok,peek,…] · README 그림은 tools/cap.sh cards
set -e
cd "${0:A:h}/.."
mkdir -p build/shots
swiftc tools/cap.swift -o build/cap
out=build/shots; [[ "$1" == cards ]] && out=docs
build/cap "$PWD/web" "$PWD/$out" "$@" | sort
