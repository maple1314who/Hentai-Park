#!/usr/bin/env bash
set -euo pipefail
root="$PWD"
out="$root/test"
project="$root/clients/apple/Park.xcodeproj"
version=$(node tools/platform_build.mjs metadata)
name=$(sed -n 's/^version=//p' <<< "$version")
number=$(sed -n 's/^build_number=//p' <<< "$version")
prefix="HentaiPark-$name-$number"
derived="$out/apple-derived"
mkdir -p "$out/distribution"

ios_only=false
if [[ "${1:-}" == "--ios-only" ]]; then
  ios_only=true
elif [[ $# -gt 0 ]]; then
  echo "用法：package_apple.sh [--ios-only]" >&2
  exit 2
fi

build_app() {
  local platform=$1
  shift
  xcodebuild -project "$project" -scheme HentaiPark -configuration Release \
    -destination "generic/platform=$platform" -derivedDataPath "$derived" "$@" build
}

build_app iOS CODE_SIGNING_ALLOWED=NO
ios="$derived/Build/Products/Release-iphoneos/HentaiPark.app"
lipo "$ios/HentaiPark" -verify_arch arm64
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$ios/Info.plist")" = 'com.hentaipark.hentaiPark'
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$ios/Info.plist")" = "$name"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$ios/Info.plist")" = "$number"
test "$(/usr/libexec/PlistBuddy -c 'Print UIDeviceFamily:0' "$ios/Info.plist")" -eq 1
test "$(/usr/libexec/PlistBuddy -c 'Print UIDeviceFamily:1' "$ios/Info.plist")" -eq 2
test -s "$ios/ParkSources/index.json"
test ! -e "$ios/DemoAssets" && test ! -e "$ios/Samples" || { echo "正式包含预览媒体，请使用干净的构建目录" >&2; exit 1; }
payload=$(mktemp -d "$out/apple-payload.XXXXXX")
trap 'rm -rf "$payload"' EXIT
mkdir "$payload/Payload"
ditto "$ios" "$payload/Payload/HentaiPark.app"
ditto -c -k --keepParent "$payload/Payload" "$payload/package.ipa"
mv "$payload/package.ipa" "$out/distribution/$prefix-ios-arm64-unsigned.ipa"

if [[ "$ios_only" == false ]]; then
  build_app macOS ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=
  mac="$derived/Build/Products/Release/HentaiPark.app"
  lipo "$mac/Contents/MacOS/HentaiPark" -verify_arch arm64 x86_64
  codesign --verify --deep --strict "$mac"
  test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$mac/Contents/Info.plist")" = "$name"
  test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$mac/Contents/Info.plist")" = "$number"
  ditto -c -k --keepParent "$mac" "$out/distribution/$prefix-macos-universal-adhoc.zip"
fi
(
  cd "$out/distribution"
  packages=("$prefix-ios-arm64-unsigned.ipa")
  if [[ "$ios_only" == false ]]; then
    packages+=("$prefix-macos-universal-adhoc.zip")
  fi
  for package in "${packages[@]}"; do
    shasum -a 256 "$package" > "$package.sha256"
  done
)
