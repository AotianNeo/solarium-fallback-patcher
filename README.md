# SolariumFallbackPatcher

Generic per-app patcher for macOS 26 Liquid Glass/Solarium issues when the system-wide SwiftUI Solarium feature flag is disabled.

It replaces an app's executable with a launcher that injects existing app-local dylibs plus `SolariumFallback.dylib`. The dylib asks the system feature-flag resolver whether `SwiftUI/Solarium` is enabled. If Solarium is disabled, it places an `NSVisualEffectView` behind each `NSGlassEffectView`.

## Properties

- app-local only
- no SIP changes
- no global dylib injection
- no launch daemon
- no system framework patching
- reversible via full app backups
- preserves existing app-local injected dylibs automatically

## Build

```sh
make build
```

Output:

```text
build/SolariumFallback.dylib
```

## Use

Use normal `sudo` when patching apps owned by root.

```sh
./patcher plan /Applications/SomeApp.app
./patcher install /Applications/SomeApp.app
./patcher uninstall /Applications/SomeApp.app
```

`plan` reads `CFBundleExecutable`, inspects the original executable with `otool -L`, and preserves app-local `@executable_path` / `@loader_path` dylibs that resolve to `Contents/MacOS/*.dylib`.

`install` runs `make build` first, then saves a full backup here:

```text
~/Library/Application Support/SolariumFallbackPatcher/Backups
```

`uninstall` restores the most recent backup for the app's bundle id.
