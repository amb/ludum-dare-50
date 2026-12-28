#!/bin/sh
set -e
cd "$(dirname "$0")/.."
mkdir -p build/linux
godot --headless --path . --export-release "Linux" build/linux/survivor.x86_64
./build/linux/survivor.x86_64
