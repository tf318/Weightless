# Weightless

This page is for Mac users who run large language models (LLMs, the AI models behind chat apps) on their own computer. It explains what Weightless does and how to install it. A later section, for developers, shows how the code is organised.

## What it does

Apps such as LM Studio and Ollama download model files of 2 to 40 GB each. Over months, old models pile up in hidden folders. Weightless finds these files and lists each model with its size. You pick the ones you no longer need, and it moves them to the Trash.

- It looks in the folders that seven popular tools use, listed in the table below.
- It also reads the folder settings you may have made with the `HF_HOME`, `HF_HUB_CACHE`, `OLLAMA_MODELS` and `LLAMA_CACHE` environment variables. (An environment variable is a setting your Mac passes to programs.)
- Each row is one model, even when the model is split across many files. The row shows its size, file format and source, plus when its files were last read.
- The date shows in orange when a model's files haven't been read for more than three months. Old GGML files, an early format that current tools can't load, get a note.
- Deleting moves files to the Trash. Press ⌘Z to put them back at once, or use Put Back in Finder later.
- On macOS 26 and later, you can also drag models from the list onto the Trash in the Dock. ⌘Z undoes that too.
- Ollama models often share files. Weightless removes a shared file only when no other model still uses it.
- You can add your own folders, such as one on an external drive.

Weightless supports macOS 14 (Sonoma) and later, on Macs with Apple silicon (the M1 chip or later).

## Install

1. Download `Weightless.zip` from the [latest release](../../releases/latest).
2. Double-click the zip file to unzip it.
3. Drag **Weightless.app** to your Applications folder.
4. Open the app. The first time, macOS warns that it can't check the developer. Click **Done**, open **System Settings**, then **Privacy & Security**. Scroll down and click **Open Anyway**. You only do this once.

macOS shows that warning because Apple has not notarised the app. Notarising means Apple scans and approves an app, and it needs a paid developer account. If you prefer Terminal, this command clears the warning instead.

```sh
xattr -dr com.apple.quarantine /Applications/Weightless.app
```

## Where it looks

| Tool | Folders |
|---|---|
| LM Studio | `~/.lmstudio/models`, `~/.cache/lm-studio/models`, and any download folder set in LM Studio |
| Ollama | `$OLLAMA_MODELS`, or `~/.ollama/models` |
| Hugging Face cache, used by MLX, vLLM, transformers and llama.cpp | `$HF_HUB_CACHE`, `$HF_HOME/hub`, or `~/.cache/huggingface/hub` |
| llama.cpp | `$LLAMA_CACHE`, or `~/Library/Caches/llama.cpp` |
| Jan | `~/Library/Application Support/Jan/data/models`, `~/jan/models` |
| GPT4All | `~/Library/Application Support/nomic.ai/GPT4All` |
| Whisper | `~/.cache/whisper` |

The `~` sign means your home folder. To scan anywhere else, choose **File ▸ Add Folder…** (⌘O).

## Keyboard shortcuts

| Keys | Action |
|---|---|
| ⌘R | Scan again |
| ⌘⌫ or Delete | Delete the selected models |
| ⌘Z | Undo the last delete |
| Space | Show the model in Finder |
| ⌘F | Search |
| ⌘, | Open Settings |

## Build from source

You need Xcode 16 or later, or the Swift 6 toolchain. These commands fetch the code, run the checks and build the app.

```sh
git clone https://github.com/tf318/Weightless.git && cd Weightless
swift test
scripts/build-app.sh
open dist/Weightless.app
```

## How the code is organised

The code has two parts. `WeightlessCore` holds all the logic for finding models and deleting them. It has no screen code, so the checks in `Tests/` can run it against throwaway folders. `Weightless` is the app you see, written in SwiftUI (Apple's toolkit for building app screens). One object, `ModelStore`, holds everything the screens show.

```
Sources/
  WeightlessCore/
    ModelSource.swift          the shape every tool's finder must follow
    GenericFileSource.swift    finds plain folders of model files (most tools)
    HuggingFaceHubSource.swift
    OllamaSource.swift         reads Ollama's store and tracks shared files
    SourceRegistry.swift       lists where each tool keeps its models
    Scanner.swift              runs every finder at once and removes duplicates
    Deleter.swift              deletes models, with undo
  Weightless/                  the app's screens
```

### Adding a new tool

Most tools store model files in a plain folder. For those, add one line to `SourceRegistry.builtInSources`.

```swift
GenericFileSource(id: "mytool", displayName: "My Tool", roots: existing([h("Library/Application Support/MyTool/models")])),
```

Then give the tool an icon and colour in `SourceStyle.swift`. A tool with its own storage layout, as Ollama has, needs its own type that follows `ModelSource`. Pull requests are welcome.

## Licence

Weightless uses the [MIT licence](LICENSE). You can use and change the code freely, as long as you keep the copyright notice.
