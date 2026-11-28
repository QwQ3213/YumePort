# KiriKiri SDL3 helper

Xcode copies and signs `KiriKiriRuntime.app` inside `YumePort.app/Contents/Helpers` before signing YumePort. The helper runs as a separate process and reads the fallback font from its own bundle. The `Notices` directory contains source references and the runtime's third-party notices.

The checked-in executable is built from the upstream revisions recorded in [`Source.txt`](KiriKiriRuntime.app/Contents/Resources/Notices/Source.txt). For a maintainer rebuild, install Xcode, CMake, Ninja, pkg-config, and NASM. Run `sh Vendor/KiriKiri/rebuild-runtime.sh /tmp/yumeport-krkr-build` from the repository root. The upstream FFmpeg recipe requires a working path without spaces.

Run the bundled engine smoke test after updating the helper. Also verify the outer app and embedded helper with `codesign --verify --deep --strict`.
