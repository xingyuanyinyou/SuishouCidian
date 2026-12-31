#!/bin/bash
# Local universal build with an ad-hoc signature. No signing team or network fetch.
set -euo pipefail
cd "$(dirname "$0")"
xcodebuild -project LookupBar.xcodeproj -scheme LookupBar \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$PWD/build/DerivedData" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO CODE_SIGN_IDENTITY=- \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= build
app="build/DerivedData/Build/Products/Release/随手查词.app"
codesign --verify --strict --all-architectures "$app"
printf '\n构建成功：%s/%s\n' "$PWD" "$app"
