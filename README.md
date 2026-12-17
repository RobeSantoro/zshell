# zshell

A collection of small command-line scripts for macOS dedicated to converting audio, images, and PDFs, plus simple file-name operations, a launch-at-login helper for DeepSeek Harness, and a bootstrap script for a new Apple Silicon machine.

The scripts are standalone: there is no build process, package manager, or global project configuration. Every utility can be run directly from the repository directory.

## Available scripts

| Script | Purpose | Default output | Dependencies |
| --- | --- | --- | --- |
| `flac2mp3.sh` | Converts one or more FLAC files to MP3 and preserves compatible metadata and cover art | Next to the FLAC, with a `.mp3` extension | `ffmpeg` |
| `video2mp3.sh` | Extracts the first audio track from one or more video files (MKV, MP4, MOV, and other common containers) and encodes it to MP3 | Next to the source, with a `.mp3` extension | `ffmpeg` |
| `png2webp.sh` | Converts PNG images to WebP with quality 80 | Next to the PNG, with a `.webp` extension | `cwebp` |
| `jpg2webp.sh` | Converts JPG/JPEG images to WebP with quality 80 | Next to the JPG/JPEG, with a `.webp` extension | `cwebp` |
| `luma2alpha.sh` | Uses inverted, high-contrast luminance as the alpha channel | `<name>_alpha.png` | ImageMagick |
| `flatpdf.sh` | Rasterizes and recompresses a PDF at the chosen resolution | `<name>_optimized.pdf` | Ghostscript, `img2pdf` |
| `prepend.sh` | Adds a prefix to the names of multiple files | Files renamed in place | Standard macOS utilities |
| `ollama-launch-dsh.sh` | Starts `ollama launch dsh` (DeepSeek Harness web) with no Terminal window; it is the program the LaunchAgent runs | - | Ollama, `dsh` from fnm |
| `ollama-dsh-login.sh` | Manages the launch-at-login item for DeepSeek Harness: install, uninstall, status, restart, open | - | Standard macOS utilities |
| `kill-dsh.sh` | Stops DeepSeek Harness and its server: boots the LaunchAgent out, then frees port 3080 | - | Standard macOS utilities |
| `setup.sh` | Provisions a new Apple Silicon Mac: Homebrew, casks, formulae, Node, zsh profile blocks, launcher configuration | - | Homebrew, network |

## Installation

On macOS, all dependencies can be installed with Homebrew:

```bash
brew install ffmpeg webp imagemagick ghostscript img2pdf
```

The scripts in the repository are already executable. If they are not:

```bash
chmod +x ./*.sh
```

## New machine setup

`setup.sh` provisions a fresh Apple Silicon Mac. It installs Homebrew when
missing, a fixed list of casks and formulae, Node through `fnm`, and `pnpm`; it
then writes the zsh login and profile blocks, the Ghostty font, the Raycast
`btop`, `Hermes`, `dsh`, and `kill-dsh` launchers, four personal aliases, the `gb`
function, and the global Git identity. It requires macOS on Apple Silicon and
refuses to run as `root`.

Run it as a normal user:

```bash
curl -fsSL -o /tmp/zshell-setup.sh https://raw.githubusercontent.com/RobeSantoro/zshell/main/setup.sh
/bin/bash /tmp/zshell-setup.sh
```

Piping the script into `bash` also works; in that case the single interactive
question, the `ollama launch dsh` login item, is asked on the controlling
terminal so it is not silently skipped.

The script clones this repository into `~/CODE/zshell` when the directory is
missing, and updates an existing checkout with `git pull --ff-only`. When run
from inside that checkout it skips both the clone and the update, so a local
working tree is never changed behind your back. A `~/CODE/zshell` that exists
but is not a Git checkout is reported and left untouched.

The script is additive and idempotent. It appends only the lines it manages to
`~/.zprofile` and `~/.zshrc`, skips the lines that are already present, and
copies a timestamped backup next to each file before rewriting it. Unrelated
settings, including `~/.config.omp.json`, are left untouched. Re-running it
after an edit is the intended way to pick up a new cask or formula.

## Audio conversion

### FLAC to MP3

```bash
./flac2mp3.sh track.flac
./flac2mp3.sh *.flac
./flac2mp3.sh --quality 0 *.flac
./flac2mp3.sh --bitrate 320k *.flac
./flac2mp3.sh --output-dir ./mp3 *.flac
```

### Video to MP3

`video2mp3.sh` uses the first audio track of the video, omits the image, and preserves global metadata compatible with MP3. It accepts MKV, MP4, M4V, MOV, AVI, WebM, WMV, FLV, MPG, MPEG, M2TS, TS, 3GP, OGV, and VOB, whatever the case of the extension; an unsupported format is reported and skipped. Lossless audio sources such as FLAC belong to `flac2mp3.sh`.

```bash
./video2mp3.sh recording.mkv
./video2mp3.sh *.mp4
./video2mp3.sh *.mkv *.mp4
./video2mp3.sh --quality 0 *.mkv
./video2mp3.sh --bitrate 320k --output-dir ./audio *.mp4
```

The options shared by the two converters are:

| Option | Meaning |
| --- | --- |
| `-q N`, `--quality N` | VBR quality from 0, best, to 9, smallest. The default value is 2 |
| `-b RATE`, `--bitrate RATE` | Constant bitrate, for example `192k` or `320k` |
| `-o DIR`, `--output-dir DIR` | Destination directory; it is created if it does not exist |
| `-f`, `--force` | Overwrites MP3s that already exist |
| `--delete-original`, `--DO` | Deletes the source only after a successful conversion |
| `-h`, `--help` | Shows the full help |

You can also pass an already existing destination directory as the last argument:

```bash
./video2mp3.sh *.mp4 ./existing_audio
```

The audio converters first write to a temporary file and move it to the destination only once finished. Without `--force`, an MP3 that already exists is skipped. With `--delete-original`, skipped files or failed conversions are not deleted.

## Image conversion

### PNG or JPG to WebP

```bash
./png2webp.sh *.png
./png2webp.sh *.png ./existing_webp

./jpg2webp.sh photo.jpg photo.jpeg
./jpg2webp.sh *.jpg ./existing_webp
```

The last argument is interpreted as a destination only if it is an already existing directory. The WebP quality is currently fixed at 80.

### Luminance into the alpha channel

```bash
./luma2alpha.sh image.png
```

The script greatly increases contrast, inverts the luminance, and uses it as transparency: light areas become more transparent, dark areas more opaque.

## PDF optimization

```bash
./flatpdf.sh document.pdf
./flatpdf.sh document.pdf 200
```

The second argument is the resolution in DPI and defaults to 150. The PDF is rasterized page by page and then rebuilt with the Ghostscript `/ebook` profile.

> Rasterization flattens text, vector graphics, links, and other interactive elements. Always keep the original PDF.

## Adding a prefix

The prefix is always the last argument:

```bash
./prepend.sh *.webp "IMG_"
```

Run `prepend.sh` from the directory containing the files and pass simple relative names. The script renames files in place and does not offer a preview mode.

## Finder Quick Actions

The scripts can be invoked from Automator through a **Run Shell Script** action, using `/bin/bash` and passing the input as arguments.

On this machine the installed actions are located in:

```text
~/Library/Services/
```

The Automator workflows are not versioned in this repository: they contain local absolute paths to the scripts. After adding or modifying a Quick Action, enable it from **Finder → Quick Actions → Customize…** or from the macOS extensions settings.

The `Convert MKV to MP3` Quick Action accepts Finder items generically because macOS Sonoma may not associate MKVs with a standard video type; before running `ffmpeg`, the workflow still verifies that every file has a `.mkv` extension.

## Starting DeepSeek Harness from Raycast

`setup.sh` installs a Raycast launcher named `dsh`, so starting DeepSeek Harness
is the same gesture as starting any other application: type `dsh`, press Enter.
Nothing else is needed, no Terminal window appears, and Raycast returns
immediately.

The bundle executable decides what is actually missing and does only that:

- **Nothing listening on port 3080** — it starts `ollama-launch-dsh.sh`
  detached, waits for the `dsh web:` URL, and opens it. A cold start takes a few
  seconds.
- **DSH already running** — it starts nothing, so the launcher and the login
  item never fight over the port, and brings the existing window forward.

The window is a standalone Chrome window opened in Chrome's app mode at the
authenticated URL. The installed `DeepSeek Harness` Chrome App shortcut is not
used by the launcher: the shim ignores a URL passed as a document
(`open -a App URL`) and would load its bare start URL, which answers
`authentication required`. The launcher verifies the token first: DSH issues a
fresh per-process token, an old one answers `401`, and a valid one answers
`303`, so a stale URL from the log is never handed to the browser.

Every attempt is appended to `~/Library/Logs/ollama-launch-dsh.log` under a
`[dsh-launcher]` tag — the same log the login item writes. A launch that fails
reports the reason in an alert instead of staying silent. One failure has a
known cause: a model that needs an interactive confirmation (an Ollama plan
upgrade, for example) cannot be answered by a headless launch, and the alert
says so instead of printing the raw error.

```bash
tail -n 20 ~/Library/Logs/ollama-launch-dsh.log   # what the launcher did
```

`kill-dsh` is the counterpart: it stops the server again.

## DeepSeek Harness at login

`ollama-dsh-login.sh` manages the LaunchAgent that runs `ollama launch dsh`
when you log in. Because it is a LaunchAgent rather than a login item, it starts
in the background with no Terminal window and no Dock icon, and it appears in
**System Settings → General → Login Items & Extensions** under **Allow in the
Background**.

```bash
./ollama-dsh-login.sh install     # install and load (default)
./ollama-dsh-login.sh status      # launchd state, port, log
./ollama-dsh-login.sh open        # re-authenticate a browser window
./ollama-dsh-login.sh restart     # stop and start again
./ollama-dsh-login.sh uninstall   # stop and remove
```

With the `dsh` Raycast launcher above, this login item is optional: DSH starts
when you ask for it. Install the login item when DSH should already be running
at login, for example because something else connects to port 3080 on its own.

The agent runs `ollama-launch-dsh.sh`, a wrapper rather than the bare command,
because launchd starts jobs with a minimal `PATH`: `dsh` is installed in the fnm
global bin and would not be found. The wrapper also stands down when DSH web is
already listening on port 3080, so a manually started instance and the login item
never fight over the port; and it waits briefly for the Ollama server, which is
itself a login item.

A background job has no terminal, so the launch must also be headless:

- `--model` is required. `ollama launch` refuses to choose a model without an
  interactive terminal; the wrapper reuses the model configured for the `dsh`
  integration in `~/.ollama/config.json`, and `OLLAMA_DSH_MODEL` overrides it.
- `--no-open` stops DSH from opening the default browser at login. The
  authenticated URL is still printed, so it appears in the log.
- `-y` answers any remaining confirmation prompt.

DSH uses the `WorkingDirectory` of `com.robe.ollama-launch-dsh.plist` as its
workspace, and writes its log to `~/Library/Logs/ollama-launch-dsh.log`. When the
GUI is unreachable, that log is the first place to look:

```bash
./ollama-dsh-login.sh status
grep 'dsh web:' ~/Library/Logs/ollama-launch-dsh.log | tail -1
```

The `dsh web:` line carries a fresh per-process token; opening it grants a
30-day browser cookie, after which the plain `http://127.0.0.1:3080/` works. The
signing secret is persisted in `~/.dsh/.credentials.yaml`, so that cookie
survives restarts -- it is the secret, not the token, that makes the cookie
durable.

Because `--no-open` suppresses the browser handoff, nothing refreshes that
cookie. After 30 days, after clearing cookies, or when a window kept its old
connection state across a restart, the GUI answers `dsh web authentication
required`. Hand the current URL to the browser again with:

```bash
./ollama-dsh-login.sh open
```

It reads the latest `dsh web:` URL from the log and opens it in a standalone
Chrome window (falling back to the default browser). Chrome's app mode shares
the normal Chrome profile, so the cookie set here is the one later windows use.

## Stopping DeepSeek Harness

`kill-dsh.sh` is the counterpart of the login item: it boots
`com.robe.ollama-launch-dsh` out of launchd and then terminates whatever still
listens on port 3080, waiting two seconds before it escalates to `kill -9`. A
job that is not loaded and a port that is already free are both reported and
ignored, so the script is safe to run at any time.

```bash
./kill-dsh.sh
```

Because the whole run lasts a second or two, `setup.sh` installs a Raycast
launcher named `kill-dsh` as well: it opens a Ghostty window that runs the
script and then waits for Enter, so the log of what was stopped stays on screen.
DSH normally runs with no terminal of its own, and that window is where its
output can actually be read.

## Safety and overwriting

- Use `--delete-original` only when you really want to remove the audio or video sources.
- `flac2mp3.sh` and `video2mp3.sh` protect existing outputs unless `--force` is used explicitly.
- The WebP scripts, `luma2alpha.sh`, `flatpdf.sh`, and `prepend.sh` do not implement the same full protection: check the destination names in advance.
- Enclose paths containing spaces in quotes.
- `setup.sh` installs software and rewrites shell profiles. It backs up before rewriting and leaves unrelated settings alone, but review the cask and formula lists before running it.

## Quick verification

There is no automated test suite. You can at least verify the syntax with:

```bash
bash -n flac2mp3.sh kill-dsh.sh ollama-dsh-login.sh jpg2webp.sh luma2alpha.sh video2mp3.sh ollama-launch-dsh.sh png2webp.sh prepend.sh setup.sh
zsh -n flatpdf.sh
```

For the specific help of a script that supports it:

```bash
./video2mp3.sh --help
```
