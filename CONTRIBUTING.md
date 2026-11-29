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

The icon is an Icon Composer document, `Resources/AppIcon.icon`. Icon Composer is Apple's free icon app, included with Xcode 26. The document holds two flat layers drawn as SVG files, a stack of plates and one plate lifting away, over a gradient in Apple's indigo and blue. On macOS 26 the system renders the layers as Liquid Glass, Apple's translucent material, with light and depth.

Open the document in Icon Composer to change it. Then run `scripts/make-icon.sh`, which rebuilds both icon files: `Resources/Assets.car`, the live glass icon, and `Resources/AppIcon.icns`, the still version macOS 14 and 15 use. Commit both, because Xcode's asset tool doesn't run on build servers. It needs a one-time setup on your Mac, `xcodebuild -runFirstLaunch`. `scripts/build-app.sh` copies both files into the app.

The app's small icons, such as the trash can, come from SF Symbols, Apple's free icon library. Its licence forbids using those symbols in an app icon, so the icon's shapes are drawn by hand.

## Releases

A Git tag marks one commit with a version name. Pushing a tag that starts with `v`, such as `v1.2.0`, starts the release workflow. That is a script GitHub runs on its own Macs, kept in `.github/workflows/release.yml`. It builds the app and attaches `Weightless.dmg` to a new release. The build stops if any check fails.

## Code structure

The code has two parts. `WeightlessCore` holds all the logic for finding models and deleting them. It has no screen code, so the checks in `Tests/` can run it against throwaway folders. `Weightless` is the app you see, written in SwiftUI (Apple's toolkit for building app screens). One object, `ModelStore`, holds everything the main window shows. A second, `Updates`, handles Check for Updates, which asks GitHub for the latest release only when you choose it.

Inside each part, files sit in folders by what they do. The tests in `Tests/` use the same folders.

```
Sources/
  WeightlessCore/
    Models/      ModelItem (one model found on disk) and ModelQuery (search and filter)
    Scanning/    ModelFinder (the contract every tool's finder follows), Scanner, disk sizes
    Tools/       one file per tool, the finders they use, and ToolCatalog (the list of tools)
    Deleting/    Deleter, which moves models to the Trash or deletes them, with undo
    Support/     small helpers for file paths
  Weightless/
    State/       ModelStore, settings, Updates, and the link to WeightlessCore
    Views/       the window, sidebar, table and dialogs
```

Each tool has its own file in `Tools/`. The file defines the tool's `Tool` value, which holds its name and icon. It also says where the tool keeps its models, including folders older versions used. Shared code never mentions a tool by name.

### Adding a new tool

Most tools store model files in plain folders. For those, copy `Tools/Jan.swift` to a new file and change the tool's details and folders. Then add one line for it to `builtInFinders` in `Tools/ToolCatalog.swift`.

```swift
extension Tool {
    public static let myTool = Tool(id: "mytool", name: "My Tool", symbolName: "cube", accent: .teal)
}

extension PlainFolderFinder {
    static func myTool(in env: ToolEnvironment) -> PlainFolderFinder {
        PlainFolderFinder(tool: .myTool, roots: [env.path("Library/Application Support/MyTool/models")])
    }
}
```

`symbolName` names an SF Symbol, and you can browse them all in Apple's free [SF Symbols app](https://developer.apple.com/sf-symbols/). List every folder the tool has used, old and new. Folders that don't exist on a Mac are skipped.

A tool with its own storage layout, as Ollama has, needs its own finder type that follows `ModelFinder`. A finder has two duties. `scan` finds the tool's models, and each `ModelItem` it builds must state which web page describes it (pass `webPage: nil` when there is none). `filesToDelete` names the files to remove for each model. The deleter asks the finder that found each model, and it removes nothing outside that finder's folders. Pull requests are welcome.
