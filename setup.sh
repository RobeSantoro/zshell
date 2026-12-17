#!/bin/bash
# macOS Apple Silicon bootstrap: installs the applications, tools, and shell
# configuration used on this machine. It is part of the zshell repository:
# https://github.com/RobeSantoro/zshell
# Run as a normal user; Homebrew may require the administrator password.

if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
  printf '%s\n' 'This script requires macOS Apple Silicon with native ARM terminal.' >&2
  exit 1
fi
if [[ "$EUID" -eq 0 ]]; then
  printf '%s\n' 'Run this script as a normal user, without sudo.' >&2
  exit 1
fi

# Install Homebrew only if it is not already present in the Apple Silicon path.
if [[ ! -x /opt/homebrew/bin/brew ]]; then
  # The separate download ensures that a network error stops the script.
  homebrew_installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  /bin/bash -c "$homebrew_installer"
fi

# Makes Homebrew available now and in future zsh login sessions.
# Adds the line without overwriting or duplicating the profile on subsequent starts.
homebrew_shellenv='eval "$(/opt/homebrew/bin/brew shellenv)"'
zsh_profile="${ZDOTDIR:-$HOME}/.zprofile"
touch "$zsh_profile"
if ! grep -Fqx "$homebrew_shellenv" "$zsh_profile"; then
  printf '\n# Homebrew (Apple Silicon)\n%s\n' "$homebrew_shellenv" >> "$zsh_profile"
fi
eval "$(/opt/homebrew/bin/brew shellenv)"

# Graphical applications indicated in the conversation.
casks=(
  raycast
  rectangle
  wispr-flow
  ghostty
  google-chrome
  chatgpt
  whatsapp
  google-drive
  parsec
  rustdesk
  macs-fan-control
  microsoft-word
  microsoft-excel
  microsoft-powerpoint
  obsidian
  unnaturalscrollwheels
  maccy
  visual-studio-code
  chamburr/tap/glance # Glance from the developer repository.
  font-caskaydia-cove-nerd-font # Cascadia Code Nerd Font (includes the Mono variant).
  obs
  cavalry
  losslesscut
  qlvideo
  tailscale-app
  blender
  telegram
)
for package in "${casks[@]}"; do
  if brew list --cask "$package" >/dev/null 2>&1; then
    printf 'Already installed: %s\n' "$package"
  else
    brew install --cask "$package"
  fi
done

# Terminal tools: keeps the formulas requested in the conversation.
for package in syncthing codex oh-my-posh fnm tree btop gh; do
  if brew list --formula "$package" >/dev/null 2>&1; then
    printf 'Already installed: %s\n' "$package"
  else
    brew install --formula "$package"
  fi
done

# Git & Zshell repository
if ! command -v git >/dev/null 2>&1; then
  printf 'Git not found. Installing...\n'
  brew install git
fi

# This script is part of the zshell repository: cloning it here provides the
# helper scripts it runs later and the directory added to PATH at the end.
ZSHELL_DIR="$HOME/CODE/zshell"
# Physical directory of this script. A run from inside the checkout must not
# clone or pull the very working tree it is running from, so both paths are
# resolved with pwd -P and the comparison cannot be defeated by symbolic links.
# When the script is piped into bash, BASH_SOURCE is empty and "." is used.
setup_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]:-.}")" && pwd -P)"
zshell_dir_found="$(cd -- "$ZSHELL_DIR" 2>/dev/null && pwd -P)"
if [[ -n "$zshell_dir_found" && "$setup_dir" == "$zshell_dir_found" ]]; then
  printf 'Running from the zshell checkout in %s: skipping clone and update.\n' "$ZSHELL_DIR"
elif [[ ! -d "$ZSHELL_DIR" ]]; then
  printf 'Cloning the zshell repository into %s...\n' "$ZSHELL_DIR"
  mkdir -p "$(dirname "$ZSHELL_DIR")"
  git clone https://github.com/RobeSantoro/zshell.git "$ZSHELL_DIR"
elif ! git -C "$ZSHELL_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  printf '%s\n' "$ZSHELL_DIR exists but is not a Git checkout; leaving it untouched." >&2
else
  printf 'zshell repository already present in %s. Updating...\n' "$ZSHELL_DIR"
  # --ff-only keeps a restart from creating an unexpected merge commit; a
  # failure leaves the current checkout in place and does not stop the setup.
  if ! git -C "$ZSHELL_DIR" pull --ff-only; then
    printf 'Could not update the zshell repository; using the current checkout.\n' >&2
  fi
fi

# Ollama: official installation, separate from Homebrew.
if ! command -v ollama >/dev/null 2>&1; then
  curl -fsSL https://ollama.com/install.sh | sh
else
  printf 'Already installed: ollama\n'
fi

# Optional login item: starts `ollama launch dsh` at login with no Terminal
# window. ollama-dsh-login.sh lives in the zshell repository cloned above and
# manages a LaunchAgent for the current user. The answer defaults to no, and the
# question is skipped when the script has no interactive terminal.
dsh_login_installer="$ZSHELL_DIR/ollama-dsh-login.sh"
if [[ -f "$dsh_login_installer" ]]; then
  dsh_login_answer=''
  if [[ -t 0 ]]; then
    printf '\nDo you want to add `ollama launch dsh` to login items? [y/N] '
    read -r dsh_login_answer
  elif { true >/dev/tty; } 2>/dev/null; then
    # Stdin is not a terminal, typically because the script was piped into bash:
    # ask on the controlling terminal so the question is not silently skipped.
    # The redirect above proves /dev/tty can actually be opened.
    printf '\nDo you want to add `ollama launch dsh` to login items? [y/N] '
    read -r dsh_login_answer </dev/tty
  else
    printf '\nSkipping the `ollama launch dsh` login item: no interactive terminal.\n'
  fi
  case "$dsh_login_answer" in
    [yY] | [yY][eE][sS])
      if /bin/bash "$dsh_login_installer" install; then
        printf 'Login item installed: `ollama launch dsh` will start at login.\n'
      else
        printf '%s\n' 'The login item could not be installed; continuing.' >&2
      fi
      ;;
    *)
      printf 'Login item skipped. Add it later with:\n'
      printf '  /bin/bash %s install\n' "$dsh_login_installer"
      ;;
  esac
else
  printf 'Login item script not found: %s\n' "$dsh_login_installer"
fi

# Node: latest version managed by fnm.
# fnm install --latest picks the newest stable version.
eval "$(fnm env --shell bash)"
fnm install --latest
fnm use --latest
fnm default --latest

# Persistent initialization and version switching based on .node-version/.nvmrc.
zsh_rc="${ZDOTDIR:-$HOME}/.zshrc"
mkdir -p "$(dirname "$zsh_rc")"
touch "$zsh_rc"
fnm_init='eval "$(fnm env --use-on-cd --shell zsh)"'
if ! grep -Fqx "$fnm_init" "$zsh_rc"; then
  cp -p "$zsh_rc" "$zsh_rc.backup.$(date +%Y%m%d%H%M%S).$$"
  printf '\n# Node version manager (fnm)\n%s\n' "$fnm_init" >> "$zsh_rc"
fi
/bin/zsh -n "$zsh_rc"

# pnpm is installed for the selected Node, authorizing only its scripts.
# Does not reinstall pnpm if it is already present among this Node's global packages.
if ! npm list --global --depth=0 pnpm >/dev/null 2>&1; then
  npm install --global pnpm --allow-scripts=pnpm
fi
node --version
npm --version
pnpm --version
fnm current

# Automatic startup of Oh My Posh in interactive zsh shells.
# The personal theme must be present in ~/.config.omp.json: it is not overwritten.
zsh_rc="${ZDOTDIR:-$HOME}/.zshrc"
mkdir -p "$(dirname "$zsh_rc")"
touch "$zsh_rc"
posh_init='eval "$(oh-my-posh init zsh --config "$HOME/.config.omp.json" --strict)"'
if ! grep -Fqx "$posh_init" "$zsh_rc"; then
  cp -p "$zsh_rc" "$zsh_rc.backup.$(date +%Y%m%d%H%M%S).$$"
  cat >> "$zsh_rc" <<'ZSHRC'

# Oh My Posh: personal theme, loaded only if available.
if [[ -r "$HOME/.config.omp.json" ]]; then
  if ! command -v oh-my-posh >/dev/null 2>&1 && [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
  if command -v oh-my-posh >/dev/null 2>&1; then
eval "$(oh-my-posh init zsh --config "$HOME/.config.omp.json" --strict)"
  fi
fi
ZSHRC
fi
/bin/zsh -n "$zsh_rc"
if [[ ! -r "$HOME/.config.omp.json" ]]; then
  printf '%s\n' 'Copy your theme to ~/.config.omp.json to activate Oh My Posh in new shells.'
fi

# Ghostty: uses Cascadia Nerd Font Mono; keeps other preferences.
ghostty_dir="$HOME/Library/Application Support/com.mitchellh.ghostty"
mkdir -p "$ghostty_dir"
ghostty_config="$ghostty_dir/config.ghostty"
# If the legacy file exists, it is loaded last: update that one.
if [[ -f "$ghostty_dir/config" ]]; then
  ghostty_config="$ghostty_dir/config"
fi
touch "$ghostty_config"
ghostty_tmp="$(mktemp "$ghostty_dir/.font-config.XXXXXX")"
# Removes previous font family choices, including bold/italic variants.
awk '!/^[[:space:]]*font-family(-bold|-italic|-bold-italic)?[[:space:]]*=/' "$ghostty_config" > "$ghostty_tmp"
printf '%s\n' 'font-family = "CaskaydiaCove Nerd Font Mono"' >> "$ghostty_tmp"
if ! cmp -s "$ghostty_config" "$ghostty_tmp"; then
  cp -p "$ghostty_config" "$ghostty_config.backup.$(date +%Y%m%d%H%M%S).$$"
  cat "$ghostty_tmp" > "$ghostty_config"
fi
rm -f "$ghostty_tmp"
printf '%s\n' 'To apply prompts and fonts, restart Ghostty or open a new tab.'

# Raycast launchers: typing the application name in Raycast opens the tool. A
# minimal application bundle is used because Raycast indexes the applications in
# ~/Applications by itself; a Raycast Script Command would instead need a manual
# "Add Script Directory" step once per machine.
lsregister='/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'

# Registers a bundle with Launch Services so Raycast and Spotlight find it at
# once, without waiting for a new login or a manual reindex.
register_launcher() {
  local app="$1"
  if [[ -x "$lsregister" ]]; then
    "$lsregister" -f "$app"
  fi
}

# Creates ~/Applications/<name>.app with the given bundle identifier and prints
# its path. The bundle executable is Contents/MacOS/<name>: the caller writes it
# and then calls register_launcher.
create_launcher_app() {
  local name="$1" bundle_id="$2"
  local app="$HOME/Applications/$name.app"
  mkdir -p "$app/Contents/MacOS"
  cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleDisplayName</key>
	<string>$name</string>
	<key>CFBundleExecutable</key>
	<string>$name</string>
	<key>CFBundleIdentifier</key>
	<string>$bundle_id</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$name</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>LSMinimumSystemVersion</key>
	<string>11.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
PLIST
  printf '%s\n' "$app"
}

# btop: a Ghostty window that is already running btop.
if command -v btop >/dev/null 2>&1; then
  btop_app="$(create_launcher_app btop local.btop.launcher)"
  cat > "$btop_app/Contents/MacOS/btop" <<'BTOP_LAUNCHER'
#!/bin/bash
# Opens a new Ghostty window running btop.
# Ghostty is started through `open -na Ghostty.app --args -e <command>`:
# launching the terminal from its own CLI is not supported on macOS, and -n makes
# sure the arguments reach a fresh instance even when Ghostty is already running.
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

if ! command -v btop >/dev/null 2>&1; then
  osascript -e 'display alert "btop is not installed" message "Install it with: brew install btop"' >/dev/null 2>&1
  exit 1
fi

if ! open -na Ghostty.app --args -e "$(command -v btop)"; then
  osascript -e 'display alert "Ghostty was not found" message "Install it with: brew install --cask ghostty"' >/dev/null 2>&1
  exit 1
fi
BTOP_LAUNCHER
  chmod +x "$btop_app/Contents/MacOS/btop"
  register_launcher "$btop_app"
  printf 'Raycast launcher ready: type "btop" in Raycast and press Enter.\n'
else
  printf '%s\n' 'btop not found: skipping the Raycast launcher.' >&2
fi

# Hermes: the agent starts in a silent terminal, that is with no Terminal window
# and no Dock icon, and Raycast returns immediately instead of waiting for it.
hermes_app="$(create_launcher_app Hermes local.hermes.launcher)"
cat > "$hermes_app/Contents/MacOS/Hermes" <<'HERMES_LAUNCHER'
#!/bin/bash
# Starts the Hermes agent, `ollama launch hermes-desktop`, in a silent terminal:
# the command is detached from this bundle, so neither a Terminal window nor a
# Dock icon stays behind, and its output is appended to a log file instead.
# Pressing this again while the agent is already up does nothing, so a second
# instance cannot fight with the first one over the same state.
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

hermes_model='gemma4:26b'
hermes_log="$HOME/Library/Logs/hermes-agent.log"

# Anchored at the start of the command line, so a process that merely mentions
# the command - a shell running this launcher, an editor, a log viewer - is not
# mistaken for a running agent. Two forms must be recognised: `ollama launch`
# while it starts up, and the packaged Hermes Desktop application it hands off
# to, which outlives it and is what stays up. This is the only reason the
# launcher stays silent when it has nothing to do.
if pgrep -f '^[^ ]*ollama launch hermes-desktop' >/dev/null 2>&1 ||
   pgrep -f '^[^ ]*hermes-agent/apps/desktop/release/' >/dev/null 2>&1; then
  printf '%s [hermes-launcher] already running; nothing to start\n' \
    "$(date '+%Y-%m-%d %H:%M:%S')" >> "$hermes_log"
  exit 0
fi

if ! command -v ollama >/dev/null 2>&1; then
  osascript -e 'display alert "Ollama was not found" message "Install it from https://ollama.com/download"' >/dev/null 2>&1
  exit 1
fi

mkdir -p "$(dirname "$hermes_log")"
printf '%s [hermes-launcher] starting: ollama launch hermes-desktop --model %s -y\n' \
  "$(date '+%Y-%m-%d %H:%M:%S')" "$hermes_model" >> "$hermes_log"

# -y answers confirmation prompts, because a detached launch has no terminal to
# answer them on; </dev/null keeps a prompt from reading this script's stdin.
# nohup plus the immediate exit keep the agent alive after the bundle is gone.
nohup ollama launch hermes-desktop --model "$hermes_model" -y </dev/null >>"$hermes_log" 2>&1 &
exit 0
HERMES_LAUNCHER
chmod +x "$hermes_app/Contents/MacOS/Hermes"
register_launcher "$hermes_app"
printf 'Raycast launcher ready: type "Hermes" in Raycast and press Enter.\n'

# dsh: DeepSeek Harness, started on demand. The bundle executable starts the
# server when it is not up yet and then brings the web UI window forward, so a
# single Raycast entry replaces the start-and-open pair. The bundle carries the
# name used every day: type "dsh".
dsh_app="$(create_launcher_app dsh local.dsh.launcher)"
cat > "$dsh_app/Contents/MacOS/dsh" <<'DSH_LAUNCHER'
#!/bin/bash
# Starts DeepSeek Harness if it is not up yet, then shows its window. The server
# runs detached from this bundle: no Terminal window and no Dock icon stays
# behind, and the output is appended to the log the login item writes as well.
#
# The start is delegated to ollama-launch-dsh.sh, the wrapper the LaunchAgent
# runs, so the fnm PATH, the model configured for the `dsh` integration, the
# wait for Ollama, and the "already listening" guard stay in one place.
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

dsh_wrapper="$HOME/CODE/zshell/ollama-launch-dsh.sh"
dsh_log="$HOME/Library/Logs/ollama-launch-dsh.log"
dsh_host="127.0.0.1"
dsh_port="3080"
dsh_web_url="http://$dsh_host:$dsh_port/"
dsh_chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

note() {
  printf '%s [dsh-launcher] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$dsh_log"
}

# AppleScript cannot carry a double quote inside the message, so they are
# dropped rather than making the alert fail to parse.
alert() {
  local title="${1//\"/}"
  local message="${2//\"/}"
  osascript -e "display alert \"$title\" message \"$message\"" >/dev/null 2>&1
}

listening() { /usr/bin/nc -z "$dsh_host" "$dsh_port" >/dev/null 2>&1; }

# A live client connection means a DSH page is already open in a browser.
# Without this check every Raycast invocation would open another standalone
# Chrome window.
has_client() {
  /usr/sbin/lsof -nP -iTCP:"$dsh_port" -sTCP:ESTABLISHED >/dev/null 2>&1
}

# Chrome's own app mode loads the given URL in a standalone window and stores
# the auth cookie in the default Chrome profile. The installed DeepSeek Harness
# Chrome App shim ignores a URL passed as a document and would open the bare
# origin instead, which the server answers with "authentication required".
open_dsh_window() {
  local url="$1"
  if [ -x "$dsh_chrome" ]; then
    nohup "$dsh_chrome" --app="$url" </dev/null >/dev/null 2>&1 &
  else
    open "$url"
  fi
}

# The newest `dsh web:` URL in the log may belong to a previous run: DSH issues
# a fresh per-process token, and an old one answers 401 while a valid one
# answers 303. Only a token the server accepts is handed to the browser, because
# that is also what grants the cookie.
usable_url() {
  local url code
  url="$(grep -oE "http://${dsh_host//./\\.}:${dsh_port}/\\?token=[A-Za-z0-9_-]+" "$dsh_log" 2>/dev/null | tail -1)"
  [ -n "$url" ] || return 1
  code="$(/usr/bin/curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$url")"
  case "$code" in
    2?? | 3??) printf '%s\n' "$url" ;;
    *) return 1 ;;
  esac
}

mkdir -p "$(dirname "$dsh_log")" 2>/dev/null

url=""
if listening; then
  if has_client; then
    note "a DSH page is already connected; bringing Chrome forward"
    open -a "Google Chrome" >/dev/null 2>&1 || true
    exit 0
  fi
  url="$(usable_url || true)"
  [ -n "$url" ] || note "the server is already up but no usable token was found; opening its base URL"
else
  if [ ! -r "$dsh_wrapper" ]; then
    alert "DeepSeek Harness could not start" "ollama-launch-dsh.sh was not found under ~/CODE/zshell. Clone the zshell repository there."
    exit 1
  fi

  # Everything the wrapper writes from here on belongs to this run, so a failure
  # can be reported with the line DSH itself printed.
  log_before="$(wc -l < "$dsh_log" 2>/dev/null | tr -d ' ')"
  [ -n "$log_before" ] || log_before=0

  note "starting the DSH server: $dsh_wrapper"
  nohup /bin/bash "$dsh_wrapper" </dev/null >>"$dsh_log" 2>&1 &
  starter=$!

  # The wrapper waits up to 30 seconds for Ollama before it starts DSH, so the
  # budget is longer than a cold start. The loop stops before the end when there
  # is nothing left to wait for: the port is up but its URL does not follow, or
  # the wrapper exited without the port at all. A successful launch looks like a
  # usable URL, which is the same event the browser needs.
  listening_for=0
  for _ in $(seq 1 75); do
    sleep 1
    [ -n "$url" ] || url="$(usable_url || true)"
    if [ -n "$url" ]; then
      break
    fi
    if listening; then
      listening_for=$((listening_for + 1))
      if [ "$listening_for" -ge 15 ]; then
        break
      fi
    elif ! kill -0 "$starter" 2>/dev/null; then
      break
    fi
  done

  if ! listening; then
    reason="$(tail -n +$((log_before + 1)) "$dsh_log" 2>/dev/null | grep -v '^[[:space:]]*$' | tail -n 2 | tr '\n' ' ')"
    [ -n "$reason" ] || reason="nothing was written to $dsh_log"
    case "$reason" in
      *'could not open a new TTY'*)
        # Ollama asks for an interactive confirmation when the configured model
        # needs a plan it does not have. A silent launch cannot answer it, so
        # report the cause instead of the raw error.
        reason="the model configured for dsh asked for an interactive confirmation, which a silent launch cannot answer. Choose a model that runs locally, for example: ollama launch dsh --model gemma4:26b"
        ;;
    esac
    note "start failed: $reason"
    alert "DeepSeek Harness did not start" "$reason"
    exit 1
  fi
fi

if [ -n "$url" ]; then
  note "opening $url"
  open_dsh_window "$url"
else
  note "opening $dsh_web_url without a token"
  open_dsh_window "$dsh_web_url"
fi

exit 0
DSH_LAUNCHER
chmod +x "$dsh_app/Contents/MacOS/dsh"
register_launcher "$dsh_app"
printf 'Raycast launcher ready: type "dsh" in Raycast and press Enter.\n'

# kill-dsh: stops the DSH agent and its server. The run lasts a second or two,
# so the window is held open until Enter: the log of what was stopped is the
# reason for the launcher, and a window closing on its own would take it away
# before it could be read.
killdsh_app="$(create_launcher_app kill-dsh local.kill-dsh.launcher)"
cat > "$killdsh_app/Contents/MacOS/kill-dsh" <<'KILLDSH_LAUNCHER'
#!/bin/bash
# Opens a new Ghostty window that stops DSH. The bundle executable only opens
# the window; kill-dsh-run, its neighbour, is the script that window runs.
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

# Checked before the window opens, so a missing script is reported as an alert
# rather than as an error inside a window that closes immediately afterwards.
kill_dsh="$HOME/CODE/zshell/kill-dsh.sh"
if [[ ! -r "$kill_dsh" ]]; then
  osascript -e 'display alert "kill-dsh.sh was not found" message "Clone the zshell repository into ~/CODE/zshell to use this launcher."' >/dev/null 2>&1
  exit 1
fi

if ! open -na Ghostty.app --args -e "$(dirname "$0")/kill-dsh-run"; then
  osascript -e 'display alert "Ghostty was not found" message "Install it with: brew install --cask ghostty"' >/dev/null 2>&1
  exit 1
fi
KILLDSH_LAUNCHER
cat > "$killdsh_app/Contents/MacOS/kill-dsh-run" <<'KILLDSH_RUNNER'
#!/bin/bash
# The part of the launcher that runs inside the Ghostty window: it stops DSH
# where a terminal exists, then waits, so the log stays on screen until Enter.
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

/bin/bash "$HOME/CODE/zshell/kill-dsh.sh"

printf '\nPress Enter to close this window... '
read -r _ || true
KILLDSH_RUNNER
chmod +x "$killdsh_app/Contents/MacOS/kill-dsh" \
  "$killdsh_app/Contents/MacOS/kill-dsh-run"
register_launcher "$killdsh_app"
printf 'Raycast launcher ready: type "kill-dsh" in Raycast and press Enter.\n'

# Restores only the four personal aliases in the requested profile.
alias_profile="${ZDOTDIR:-$HOME}/.zshrc"
touch "$alias_profile"
alias_backup_done=false
while IFS= read -r alias_line; do
  if ! grep -Fqx "$alias_line" "$alias_profile"; then
    if [[ "$alias_backup_done" == false ]]; then
      cp -p "$alias_profile" "$alias_profile.backup.$(date +%Y%m%d%H%M%S).$$"
      printf '\n' >> "$alias_profile"
      alias_backup_done=true
    fi
    printf '%s\n' "$alias_line" >> "$alias_profile"
  fi
done <<'PERSONAL_ALIASES'
alias getip="ifconfig en0 | grep inet | grep -v inet6 | cut -d ' ' -f2"
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
PERSONAL_ALIASES
/bin/zsh -n "$alias_profile"

# Personal scripts: adds the folder to the PATH only if it exists and is not already present.
zshell_profile="${ZDOTDIR:-$HOME}/.zshrc"
mkdir -p "$(dirname "$zshell_profile")"
touch "$zshell_profile"
zshell_old_line='export PATH="$HOME/CODE/zshell:$PATH"'
zshell_path_line='if [[ -d "$HOME/CODE/zshell" && ":$PATH:" != *":$HOME/CODE/zshell:"* ]]; then export PATH="$HOME/CODE/zshell:$PATH"; fi'
zshell_tmp="$(mktemp)"
awk -v old="$zshell_old_line" '$0 != old' "$zshell_profile" > "$zshell_tmp"
if ! grep -Fqx "$zshell_path_line" "$zshell_tmp"; then
  printf '\n# Personal scripts\n%s\n' "$zshell_path_line" >> "$zshell_tmp"
fi
/bin/zsh -n "$zshell_tmp"
if ! cmp -s "$zshell_profile" "$zshell_tmp"; then
  cp -p "$zshell_profile" "$zshell_profile.backup.$(date +%Y%m%d%H%M%S).$$"
  cat "$zshell_tmp" > "$zshell_profile"
fi
rm -f "$zshell_tmp"

# Personal function to open the remote Git origin or upstream.
gb_profile="${ZDOTDIR:-$HOME}/.zshrc"
mkdir -p "$(dirname "$gb_profile")"
touch "$gb_profile"
if ! grep -Fqx 'function gb {' "$gb_profile"; then
  cp -p "$gb_profile" "$gb_profile.backup.$(date +%Y%m%d%H%M%S).$$"
  printf '\n' >> "$gb_profile"
  cat >> "$gb_profile" <<'GB_FUNCTION'
function gb {
    if [[ "$1" == "origin" ]]; then
        gbrowsevar=$(git config --get remote.origin.url)
    elif [[ "$1" == "upstream" ]]; then
        gbrowsevar=$(git config --get remote.upstream.url)
    else
        echo "Invalid argument. Usage: gb origin | gb upstream"
        return 1
    fi

    if [[ -z "$gbrowsevar" ]]; then
        echo "Remote URL not found."
        return 1
    fi

    printf "Opening: ${gbrowsevar}\n"
    open "$gbrowsevar"
}
GB_FUNCTION
fi
/bin/zsh -n "$gb_profile"

# Global Git identity. --replace-all also corrects any duplicate entries.
git config --global --replace-all user.name 'RobeSantoro'
git config --global --replace-all user.email 'santoro.robe@gmail.com'

printf '\nConfiguration complete. Global Git identity:\n'
git config --global --get user.name
git config --global --get user.email
