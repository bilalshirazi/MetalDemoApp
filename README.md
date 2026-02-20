# MetalDemoApp

![Demo Screenshot](Image.png)

Minimal Metal demo app (macOS) showing a lit cube, plasma, particles, and ray-march demos.

Build & run (Terminal):

```bash
xcodebuild -project MetalDemoApp.xcodeproj -scheme MetalDemoApp -configuration Debug -derivedDataPath build clean build
open build/Build/Products/Debug/MetalDemoApp.app
```

Run in Xcode: open `MetalDemoApp.xcodeproj` and press ⌘R.

Notes:
- I added missing shader entrypoints and fixed Metal shader compilation issues so the project builds.
- If you want GPU particle speed wired to the UI, I can add that next.
