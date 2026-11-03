# Contributing to Weightless

This guide is for developers who want to build Weightless from source or change its code. It explains how to build the app and how the code fits together. The last section shows how to add support for a new tool. For what the app does and how to install it, see the [README](README.md).

## Build and test

You need a Mac with Apple silicon and Xcode 16 or later. The Swift 6 toolchain alone also works. That is Apple's compiler and build tools without the Xcode app. These commands run the checks, then build the app into `dist/`. The last script packs the app into a disk image for sharing. The first time, macOS may ask you to let Terminal control Finder, which lays out the disk image window.

```sh
git clone https://github.com/tf318/Weightless.git && cd Weightless
swift test
scripts/build-app.sh
open dist/Weightless.app
scripts/build-dmg.sh
```

The checks never touch your real models. Each one works in a throwaway folder, so your home folder stays untouched.

## The app icon

`scripts/make-icon.swift` draws the feather icon in code. If you change the drawing, run `scripts/make-icon.sh` to rebuild `Resources/AppIcon.icns`, the file that holds every icon size macOS needs. The app's small icons, such as the trash can, come from SF Symbols, Apple's free icon library. Its licence forbids using those symbols in an app icon, so the feather is drawn by hand. Keep it that way if you redesign the icon.

## Releases

A Git tag marks one commit with a version name. Pushing a tag that starts with `v`, such as `v1.2.0`, starts the release workflow. That is a script GitHub runs on its own Macs, kept in `.github/workflows/release.yml`. It builds the app and attaches `Weightless.dmg` to a new release. The build stops if any check fails.

## How the code is organised

The code has two parts. `WeightlessCore` holds all the logic for finding models and deleting them. It has no screen code, so the checks in `Tests/` can run it against throwaway folders. `Weightless` is the app you see, written in SwiftUI (Apple's toolkit for building app screens). One object, `ModelStore`, holds everything the screens show.

Inside each part, files sit in folders by what they do. The tests in `Tests/` use the same folders.

```
Sources/
  WeightlessCore/
    Models/      ModelItem (one model found on disk) and ModelQuery (search and filter)
    Scanning/    ModelSource (the shape every tool's finder follows), Scanner, disk sizes
    Tools/       Tool, ToolCatalog, and one finder per storage layout
    Deleting/    Deleter, which moves models to the Trash or deletes them, with undo
    Support/     small helpers for file paths
  Weightless/
    State/       ModelStore, settings, and the link to WeightlessCore
    Views/       the window, sidebar, table and dialogs
```

A `Tool` value holds everything about one tool, such as its name and icon. Each tool's default folder sits beside the code that reads it. Ollama's lives in `OllamaSource.swift`, for example.

### Adding a new tool

Most tools store model files in a plain folder. For those, open `Tools/ToolCatalog.swift`. Add a `Tool` at the bottom, then add its folders to `plainFolderTools`.

```swift
public static let myTool = Tool(id: "mytool", name: "My Tool", symbolName: "cube", accent: .teal)

(.myTool, [env.path("Library/Application Support/MyTool/models")]),
```

That is the only file you need to change. `symbolName` names an SF Symbol, and you can browse them all in Apple's free [SF Symbols app](https://developer.apple.com/sf-symbols/).

A tool with its own storage layout, as Ollama has, needs its own type that follows `ModelSource`, in its own file in `Tools/`. It implements two duties. `scan` finds the tool's models, and each `ModelItem` it builds must state which web page describes it (pass `webPage: nil` when there is none). `filesToDelete` names the files to remove for each model. The deleter asks the finder that found each model, and it removes nothing outside that finder's folders. Pull requests are welcome.

