#!/bin/bash
set -e
cd "$(dirname "$0")"
APP="get_location.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
swiftc -O get_location.swift -o "$APP/Contents/MacOS/get_location"
cp get_location.plist "$APP/Contents/Info.plist"
codesign -s - --identifier jp.qlo.get-location -f --deep "$APP"
echo "Built: $(pwd)/$APP"
