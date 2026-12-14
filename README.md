<div align="center">

# Apollo · Picture Size

**Shrink the streamed picture until it fits your screen.**

A fork of [Apollo](https://github.com/ClassicOldSong/Apollo) that adds underscan controls and an on-screen calibration tool,<br>
for TVs that cut off the edges of the image.

[![Based on Apollo 0.4.6](https://img.shields.io/badge/based%20on-Apollo%200.4.6-6f42c1)](https://github.com/ClassicOldSong/Apollo)
![Platform: Windows](https://img.shields.io/badge/platform-Windows-0078d4)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)

<img src="docs/images/calibrate-picture.png" alt="The calibration screen: a red frame around the edges with width and height sliders in the middle" width="800">

</div>

---

## Why

Many TVs overscan: they crop a few percent off each edge, hiding taskbars, HUDs and menus. Graphics control panels can
shrink a physical output, but that doesn't affect what Apollo streams from its virtual display. This fork shrinks the
picture inside the stream itself, so it works whatever device you watch on.

## Features

- **Separate width and height**, each from 50% to 100%, with black bars around the picture
- **Calibration screen** with live preview: drag the sliders and watch the stream resize
- **Controller, keyboard, mouse and touch** input on the calibration screen
- **Input stays accurate**: absolute mouse and touch positions follow the shrunken picture
- **Web UI settings** under *Audio/Video*
- At **100% / 100%** (the default) the picture is the same as in stock Apollo

## Calibrating

Start **Calibrate picture size** from your client, then adjust until the whole red frame is visible.

| Action        | Controller  | Keyboard      | Mouse / touch   |
|---------------|-------------|---------------|-----------------|
| Change width  | D-pad ← →   | ← →           | Width slider    |
| Change height | D-pad ↑ ↓   | ↑ ↓           | Height slider   |
| Save and exit | A / ✕       | <kbd>Enter</kbd> | **Save**     |
| Cancel        | B / ○       | <kbd>Esc</kbd>   | **Cancel**   |

Saving stores the values and ends the session.

## Configuration

The same values can be set in the web UI or in `sunshine.conf`:

```ini
picture_width_percent = 93
picture_height_percent = 91
```

## Installation

There are no prebuilt downloads: build from source, then install over an existing Apollo 0.4.6.

### 1. Build

Follow the [building guide](docs/building.md), cloning this repository and branch:

```bash
git clone --recurse-submodules -b picture-size https://github.com/polygonstew/Apollo.git
cd Apollo
BRANCH=picture-size BUILD_VERSION=0.4.6 cmake -B build -G Ninja -S . -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTS=OFF -DBUILD_DOCS=OFF
ninja -C build
```

<details>
<summary><b>Building with a very recent MSYS2</b></summary>

<br>

This code base predates some current packages. With CMake 4.5 and OpenSSL 4 you may need these:

- **OpenSSL:** build against OpenSSL 3. OpenSSL 4 does not compile with this source. Node from MSYS2 may still need
  the OpenSSL 4 DLLs present next to the OpenSSL 3 ones.
- **Boost.Locale:** if CMake fails in `source_group`, add this line before the failing one in
  `build/_deps/boost-src/libs/locale/CMakeLists.txt`, then configure again:

  ```cmake
  list(FILTER sources_inc EXCLUDE REGEX "boost/locale\\.hpp$")
  ```

</details>

### 2. Install

Back up `C:\Program Files\Apollo`, stop the `ApolloService` service, then copy:

| From                                                   | To (inside `C:\Program Files\Apollo`) |
|--------------------------------------------------------|---------------------------------------|
| `build\sunshine.exe`                                   | `sunshine.exe`                        |
| `build\assets\web\`                                    | `assets\web\`                         |
| `src_assets\windows\misc\calibrate\calibrate-picture.ps1` | `scripts\`                         |

Your paired devices and app list live in `config\` and are not touched. Start the service again.

### 3. Add the calibration app

In the web UI, add an application with these settings, or add this entry to the `apps` list in `config\apps.json`:

```json
{
  "name": "Calibrate picture size",
  "cmd": "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"C:\\Program Files\\Apollo\\scripts\\calibrate-picture.ps1\"",
  "gamepad": "x360",
  "elevated": false,
  "auto-detach": false,
  "image-path": "desktop.png"
}
```

`"gamepad": "x360"` is what lets any controller, including a DualShock, drive the calibration screen.

## Limitations

- Windows only.
- Live preview needs hardware encoding. With software encoding, a new size applies from the next session.
- The size is global, not per client or per app.
- An official Apollo update will replace this build.

## How it works

Apollo already draws each frame into a viewport to letterbox mismatched aspect ratios. This fork scales that viewport
by your two percentages and applies the same transform to absolute input. While calibrating, the script writes the
values to `%PROGRAMDATA%\ApolloPictureSize.txt`, which the encoder reads for the live preview. On save, Apollo writes
them to its config file.

## Credits and license

All of the streaming host is the work of [Apollo](https://github.com/ClassicOldSong/Apollo) by ClassicOldSong, itself a
fork of [Sunshine](https://github.com/LizardByte/Sunshine) by LizardByte. See the upstream README for general usage.
This fork is not affiliated with or endorsed by either project; please report problems with these changes here.

Released under the [GPLv3](LICENSE), like the projects it is built on.
