# Weightless

Weightless is a free Mac app that finds the AI model files you have downloaded and deletes the ones you no longer use. It is for anyone who runs large language models (LLMs, the AI models behind chat apps) on their own Mac. This README explains what the app does and how to install it. If you want to build or change the code, read [CONTRIBUTING.md](CONTRIBUTING.md) instead.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/weightless-dark.png">
  <img alt="The Weightless window. A table lists each model with its size, under a bar showing how much of the disk models use." src="docs/screenshots/weightless-light.png">
</picture>

## Features

Apps such as LM Studio and Ollama download model files of 2 to 40 GB each. Over months, old models pile up in hidden folders. Weightless finds these files and lists each model with its size. You pick the ones you no longer need, and it moves them to the Trash.

- It looks in the folders that seven popular tools use, listed in the table below.
- It also reads the folder settings you may have made with the `HF_HOME`, `HF_HUB_CACHE`, `OLLAMA_MODELS` and `LLAMA_CACHE` environment variables. (An environment variable is a setting your Mac passes to programs.)
- Each row is one model, even when the model is split across many files. The row shows its size, file format and source, plus when its files were last read.
- The date shows in orange when a model's files haven't been read for more than three months. Files in GGML, an early format that GGUF replaced in 2023, get a note saying so.
- Deleting moves files to the Trash. Press ⌘Z to put them back at once, or use Put Back in Finder later.
- On macOS 26 and later, you can also drag models from the list onto the Trash in the Dock. ⌘Z undoes that too.
- Ollama models often share files. Weightless removes a shared file only when no other model still uses it.
- Right-click a model to copy its name, or to open its page on Hugging Face or Ollama and read what it does.
- You can add your own folders, such as one on an external drive.

Weightless supports macOS 14 (Sonoma) and later, on Macs with Apple silicon (the M1 chip or later).

## Install

1. Download `Weightless.dmg` from the [latest release](../../releases/latest).
2. Double-click the file. A window opens with Weightless on the left and your Applications folder on the right.
3. Drag Weightless onto Applications, then eject the disk image.
4. Open Weightless from Applications. The first time, macOS warns that it can't check the developer. Click **Done**, then open **Privacy & Security** in **System Settings**. Scroll down and click **Open Anyway**. You only do this once.

macOS shows that warning because Apple has not notarised the app. Notarising means Apple scans and approves an app, and it needs a paid developer account. If you prefer Terminal, this command clears the warning instead.

```sh
xattr -dr com.apple.quarantine /Applications/Weightless.app
```

## Scanned folders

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

## Report a problem

If Weightless misses a model or shows something wrong, [open an issue](../../issues). Say which app downloaded the model and where it is stored.

## Licence

Weightless uses the [MIT licence](LICENSE). You can use and change the code freely, as long as you keep the copyright notice.
