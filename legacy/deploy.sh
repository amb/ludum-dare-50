#!/bin/sh
set -e
cd "$(dirname "$0")/.."
mkdir -p build/html5 build/linux
godot --headless --path . --export-release "Web" build/html5/index.html
godot --headless --path . --export-release "Linux" build/linux/survivor.x86_64

butler push build/linux ambi/survivor:linux
butler push build/html5 ambi/survivor:html
