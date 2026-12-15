# iOS static core link inputs

The three original `fqapi_core-1.0.207+213-ios*.a` archives are tracked once in
`prebuilt/core/`, alongside the six existing platform libraries. They add
46,218,080 bytes (46.22 MB / 44.08 MiB) of uncompressed binary content.

`scripts/prepare_ios_core.sh` verifies all three SHA256 values against the
build record for novel-core CI run `49477710954` (core `b452316`), then stages:

| Original archive suffix | Generated link input |
| --- | --- |
| `ios-arm64.a` | `iphoneos/libfqapi_core.a` (copy) |
| `ios-sim-arm64.a` + `ios-sim-x86_64.a` | `iphonesimulator/libfqapi_core.a` (`lipo -create`) |

Only the simulator slices are combined. Device arm64 and simulator arm64 have
different Mach-O platforms. Generated inputs are ignored by Git and recreated
before Flutter's Xcode build phase, including ordinary local Xcode builds.

`ios/Flutter/Core.xcconfig` retains `-force_load`, `-Wl,-export_dynamic`, the
Security/CoreFoundation frameworks, iconv/zlib and stripping settings. The App
continues to use `ExternalLibrary.process()`; `.a` files are link inputs, never
embedded frameworks or bundle resources. iOS cannot import a replacement core
at runtime. See [IOS.md](../../IOS.md) for unsigned IPA and simulator CI usage.
