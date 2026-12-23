# Notch GIF

A Mac app that puts animated characters in the Dynamic Island with a real Live Activity. macOS draws and sizes the island; there is no overlay window.

## Commands

```bash
./build.sh   # Build "Notch GIF.app" here
./check.sh   # Lint, build, verify the signature and run the self-test
```

Run `./check.sh` before calling any change done. To see it in the island, copy the app to /Applications first.

## Layout

- `Sources/Shared/`: compiled into both the app and the extension. `IslandState` is what gets sent, `Pose` is the motion, `Characters` is the artwork, `Scene` draws one side of the island.
- `Sources/App/`: `Model` (settings and the Live Activity), `Library` (importing), `MainView` (the window), `SelfTest`.
- `Extension/`: the WidgetKit extension that macOS runs.

## Things that will bite you

- Built with `swiftc` and the Command Line Tools. There is no Xcode project.
- `@State` needs a macro plugin that only ships with Xcode. Use `@StateObject` with `Local`, or `@AppStorage`.
- ActivityKit allows 4 KB per update. Built-in characters are sent by name; imported frames stay under `Clip.maxBytes`.
- Only the front app can start a Live Activity, but updates work in the background.
- macOS ignores apps run from temporary folders ("App does not exist" in the `liveactivitiesd` log).
- The island stays centred, so the wider side sets its size. Each side stops growing at about 109 points.
- The extension must be signed with its sandbox entitlement before the app is signed.
- Keep the version the same in `Info.plist` and `Extension/Info.plist`.
- Set `NOTCHGIF_DIR` when testing, so real animations in `~/Library/Application Support/NotchGIF` are not touched.

## Artwork

Only original characters go in this repo. People can import their own GIFs, but don't add characters from existing shows or games.
