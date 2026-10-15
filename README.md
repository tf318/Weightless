# Weightless

A small, native Mac app that finds the local LLM weights you've downloaded over time —
from LM Studio, Ollama, llama.cpp, MLX, Jan, GPT4All and more — shows how much space each
one takes, and lets you delete the ones you no longer use.

- **Finds models automatically** in the places popular tools keep them (and honours
  `HF_HOME`, `HF_HUB_CACHE`, `OLLAMA_MODELS`, `LLAMA_CACHE`).
- **One row per model**, not per file — with size, format, source and when it was last used.
  Stale (3+ months) and legacy GGML models are flagged.
- **Safe deletion.** Moves to the Trash by default, with **Undo (⌘Z)**. Ollama models
  that share layers are handled correctly — shared files are only removed when nothing uses them.
- **Add your own folders**, e.g. an external drive.
- Native SwiftUI, no dependencies, no network access, no telemetry.

Requires an Apple Silicon Mac (M1 or later) running macOS 14 Sonoma or newer.

## Install

1. Download `Weightless.zip` from the [latest release](../../releases/latest) and unzip it.
2. Drag **Weightless.app** to your Applications folder.
3. Open it. Because the app isn't notarised by Apple (it's a free open-source project
   without a paid developer account), macOS will say it can't verify the developer.
   Click **Done**, then open **System Settings → Privacy & Security**, scroll down and
   click **Open Anyway**. You only need to do this once.

   Or, in Terminal: `xattr -dr com.apple.quarantine /Applications/Weightless.app`

## Where it looks

| Tool | Location |
|---|---|
| LM Studio | `~/.lmstudio/models`, `~/.cache/lm-studio/models`, custom folder from LM Studio settings |
| Ollama | `$OLLAMA_MODELS` or `~/.ollama/models` |
| Hugging Face cache (MLX, vLLM, transformers, llama.cpp `-hf`) | `$HF_HUB_CACHE`, `$HF_HOME/hub` or `~/.cache/huggingface/hub` |
| llama.cpp | `$LLAMA_CACHE` or `~/Library/Caches/llama.cpp` |
| Jan | `~/Library/Application Support/Jan/data/models`, `~/jan/models` |
| GPT4All | `~/Library/Application Support/nomic.ai/GPT4All` |
| Docker Model Runner | `~/.docker/models` |
| Whisper | `~/.cache/whisper` |

Anything else: **File → Add Folder…** (⌘O).

## Keyboard

| | |
|---|---|
| ⌘R | Rescan |
| ⌘⌫ / Delete | Delete selected |
| ⌘Z | Undo last delete |
| Space | Reveal in Finder |
| ⌘F | Search |
| ⌘, | Settings |

## Build from source

Needs Xcode 16+ (or the Swift 6 toolchain).

```sh
git clone https://github.com/tf318/Weightless.git && cd Weightless
swift test                 # run the test suite
scripts/build-app.sh       # builds dist/Weightless.app
open dist/Weightless.app
```

## Architecture

```
Sources/
  WeightlessCore/     Pure logic, no UI, fully unit-tested
    ModelSource.swift         protocol every tool plugs into
    GenericFileSource.swift   folders of weight files (most tools)
    HuggingFaceHubSource.swift
    OllamaSource.swift        manifest/blob store with shared-layer accounting
    SourceRegistry.swift      where each tool keeps its models
    Scanner.swift             runs sources concurrently, de-duplicates
    Deleter.swift             trash / permanent delete / undo
  Weightless/         Thin SwiftUI app; ModelStore owns all state
```

### Adding a new tool

Most tools just store weight files in a folder. Add one line to
`SourceRegistry.builtInSources`:

```swift
GenericFileSource(id: "mytool", displayName: "My Tool", roots: existing([h("Library/Application Support/MyTool/models")])),
```

then give it an SF Symbol and tint in `SourceStyle.swift`. Tools with their own storage
layout (like Ollama) get their own `ModelSource` type. Pull requests welcome.

## License

MIT
