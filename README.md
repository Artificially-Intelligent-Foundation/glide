# Glide

A computer-use agent for macOS. Press a hotkey, say or type what you want, and it
operates the machine for you.

![Glide pill](docs/pill.png)

## Build

Requires macOS 14+ and the Command Line Tools (`xcode-select --install`).

```sh
make app          # builds build/Glide.app
make run          # opens it
make test         # runs the check suite
make icon ICON_SRC=path/to/icon.png   # optional, regenerate the app icon
```

`Scripts/make-app.sh` assembles and ad-hoc signs the bundle. No Xcode project.

## First run

1. Onboarding asks for two endpoints: an OpenAI-compatible chat endpoint and a
   Jev (System One) decision endpoint, each with a key and a model.
2. Grant Screen Recording and Accessibility.
3. Press ⌥Space to open the pill.

## Using it

| Key | Action |
| --- | --- |
| ⌥Space | open / hide the pill |
| ⌥⌘. | stop a running task |
| Esc | stop, or close the pill when idle |
| Return | send the prompt |
| mic button | start a call; speak and pause to send; hang up to go back to the keyboard |

The pill collapses to a dot and the microphone when idle and expands on hover.
Drag it anywhere. While a task runs it shows the current action and how long it
took.

In call mode, talking over the agent interrupts it. The line becomes a steering
instruction, or ends the task if it is a bare "stop".

## How it works

- **Perception**: accessibility tree, Vision OCR and an on-device YOLO icon
  detector, merged into one ranked candidate list with stable ids. A continuous
  screen stream keeps the current frame fresh and reports when the screen has
  settled.
- **Decision**: Jev answers typed questions about the current state (which
  element, which action, is this todo item done). A vision LLM takes over when
  Jev's confidence is low and reviews every few steps.
- **Task**: the planner writes a todo list with a success condition per item.
  An item advances only when its condition is verified; a stuck item is
  re-planned instead of retried.
- **Input**: synthetic clicks, typing, keys, drags, scrolls and media keys via
  CGEvent, without moving the pointer.

## Layout

```
Sources/GlideCore         models, settings, task plan, annotations
Sources/GlideTransport    HTTP, OpenAI-compatible client, Jev client, prompts
Sources/GlidePerception   ScreenCaptureKit, AX tree, OCR, icon detector, watcher
Sources/GlideAction       CGEvent input, typing, gestures, media keys
Sources/GlideBrain        router, planner, monitor, advisor, agent loop
Sources/GlideUI           pill, overlay cursor, onboarding, settings
Sources/GlideVoice        microphone, speech-to-text
Sources/GlideApp          entry point
```

## Logs

`~/Library/Logs/Glide/glide.log`, 8 MB rotating. Records runs, actions, AX and
HTTP timings, and the typing fallback ladder. Toggle in Settings > General > Log
to file.

## Licence

New license grants for original, owner-controlled material are under **MITNC Strict (Zenith Source-Available No-Claude License, v1.0)**. See [LICENSE](LICENSE). This is source-available, not open source. Prior grants and third-party licenses remain unaffected. Previous terms: [LICENSE-MITNC-1.0](LICENSE-MITNC-1.0).

Bundled fonts are under the SIL Open Font License. The icon detector model is
MIT (Microsoft OmniParser `icon_detect`).
