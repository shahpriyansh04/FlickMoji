# Repository Guidelines

## Project Structure & Module Organization

FlickMoji is a SwiftUI Apple Watch app with a minimal starter interface.
- `FlickMoji Watch App/ContentView.swift` defines the main screen and its SwiftUI preview.
- `FlickMoji Watch App/FlickMojiApp.swift` contains the `@main` app entry point.
- `FlickMoji Watch App/Assets.xcassets/` stores app icons, accent colors, and future image assets.
- `FlickMoji.xcodeproj/` contains the watch app and iOS wrapper targets, build settings, and workspace metadata.

Keep new views and supporting Swift files in the watch app directory. Group related features into subdirectories as the app grows.

## Build and Development Commands

Use macOS with Xcode and the watchOS 26 SDK or newer; the watch deployment target is currently watchOS 26.

- Open `FlickMoji.xcodeproj` in Xcode, select the `FlickMoji Watch App` scheme and an Apple Watch simulator, then press **Cmd+R** to build and run.
- `xcodebuild -list -project FlickMoji.xcodeproj` lists available targets and schemes.
- `xcodebuild -project FlickMoji.xcodeproj -scheme "FlickMoji Watch App" -sdk watchsimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO` builds for the simulator without device signing.

Use the `#Preview` in `ContentView.swift` for quick interface checks.

## Coding Style & Naming Conventions

Follow the existing Swift style: four-space indentation, opening braces on the declaration line, and one SwiftUI modifier per line. Use `UpperCamelCase` for types and `lowerCamelCase` for properties and functions. Name new files after their primary type, such as `EmojiPickerView.swift`. Prefer small SwiftUI views and store reusable visual assets in the asset catalog. No formatter or linter is configured.

## Testing Guidelines

Testing is not required for this project. Do not add or run automated tests unless explicitly requested. No test target, testing framework, or coverage threshold is configured.

## Commit & Pull Request Guidelines

Git history currently contains only `Initial Commit`, so no established commit convention exists. Write concise, imperative subjects, such as `Add emoji selection view`. Keep each commit focused.

Pull requests should explain the change and link relevant issues. Include simulator screenshots for UI changes when available. Test results and manual verification are not required. Avoid unrelated Xcode user-state changes and never commit signing credentials or secrets.
