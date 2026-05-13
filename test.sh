#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" == *"$needle"* ]] || fail "expected output to contain: $needle"
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  [[ "$haystack" != *"$needle"* ]] || fail "expected output not to contain: $needle"
}

make_fake_app() {
  local app="$TMP/Fake.app"
  mkdir -p "$app/Contents/MacOS"
  cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>Fake</string>
  <key>CFBundleIdentifier</key>
  <string>test.fake</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
</dict>
</plist>
PLIST
  touch "$app/Contents/MacOS/Fake"
  chmod +x "$app/Contents/MacOS/Fake"
  touch "$app/Contents/MacOS/ExistingPatch.dylib"
  chmod +x "$app/Contents/MacOS/ExistingPatch.dylib"
  echo "$app"
}

make_fake_otool() {
  local bin="$TMP/bin"
  mkdir -p "$bin"
  cat > "$bin/otool" <<'SCRIPT'
#!/bin/sh
cat <<'OUT'
/tmp/Fake.app/Contents/MacOS/Fake:
	@executable_path/ExistingPatch.dylib (compatibility version 0.0.0, current version 0.0.0)
	@rpath/FrameworkLocal.dylib (compatibility version 0.0.0, current version 0.0.0)
	/usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1356.0.0)
	/System/Library/Frameworks/AppKit.framework/Versions/C/AppKit (compatibility version 45.0.0, current version 2685.50.119)
OUT
SCRIPT
  chmod +x "$bin/otool"
  echo "$bin"
}

test_plan_auto_detects_app_local_dylibs() {
  local app bin output
  app="$(make_fake_app)"
  bin="$(make_fake_otool)"
  output="$(PATH="$bin:$PATH" "$ROOT/patcher" plan "$app")"

  assert_contains "$output" "app=$app"
  assert_contains "$output" "executable=Fake"
  assert_contains "$output" "real_executable=$app/Contents/MacOS/Fake.real"
  assert_contains "$output" "extra_dylib=$app/Contents/MacOS/ExistingPatch.dylib"
  assert_not_contains "$output" "libSystem.B.dylib"
  assert_not_contains "$output" "AppKit.framework"
}

test_plan_preserves_existing_launcher_extra_dylibs() {
  local app output
  app="$(make_fake_app)"
  mv "$app/Contents/MacOS/Fake" "$app/Contents/MacOS/Fake.real"
  cat > "$app/Contents/MacOS/Fake" <<'SCRIPT'
#!/bin/zsh
APP_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
MACOS_DIR="$APP_DIR/Contents/MacOS"
PATCHERS="$MACOS_DIR/ExistingPatch.dylib:$APP_DIR/Contents/Resources/SolariumFallback.dylib"
export DYLD_INSERT_LIBRARIES="$PATCHERS"
exec "$APP_DIR/Contents/MacOS/Fake.real" "$@"
SCRIPT
  chmod +x "$app/Contents/MacOS/Fake"

  output="$("$ROOT/patcher" plan "$app")"

  assert_contains "$output" "analysis_executable=$app/Contents/MacOS/Fake.real"
  assert_contains "$output" "extra_dylib=$app/Contents/MacOS/ExistingPatch.dylib"
  assert_not_contains "$output" "extra_dylib=$app/Contents/Resources/SolariumFallback.dylib"
}

test_plan_auto_detects_app_local_dylibs
test_plan_preserves_existing_launcher_extra_dylibs
echo "ok"
