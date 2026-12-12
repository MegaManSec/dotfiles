#!/bin/sh
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin
export PATH

repo="$(cd "$(dirname "$0")" && pwd)"
littlesnitch="/Applications/Little Snitch.app/Contents/Components/littlesnitch"
littlesnitch_settings="$repo/littlesnitch-settings.txt"

usage() {
  echo "usage: $0" >&2
  echo "       $0 export-littlesnitch" >&2
  exit 1
}

if [ "$(uname -s)" != "Darwin" ]; then
  echo "This script must run on MacOS." >&2
  exit 1
fi

if [ "$(id -u)" -eq 0 ]; then
  echo "This script must be run as your user, not root." >&2
  exit 1
fi

littlesnitch_ready() {
  [ -x "$littlesnitch" ] || return 1
  status="$(sudo "$littlesnitch" list-preferences 2>&1)" || return 1
  case "$status" in
    *"not authorized"*) return 1 ;;
  esac
}

littlesnitch_hint() {
  echo "Enable Little Snitch > Settings > Security > Allow access via Terminal, then rerun." >&2
}

if [ "${1:-}" = "export-littlesnitch" ]; then
  [ "$#" -eq 1 ] || usage
  littlesnitch_ready || { littlesnitch_hint; exit 1; }
  sudo "$littlesnitch" list-preferences | sed 's/^ *//' |
    grep -v -E ' = (<not set|Dictionary \(|Array \(|[0-9]{4}-[0-9]{2}-[0-9]{2} )' |
    grep -v -E '^(activeSilentMode|allowCommandLineAccess|configurationErrorInfo|enabledUserNotificationTypes|globalLastShownWelcomeWindowVersion|ipAddressDatabaseLastUpdateCheckFailed) = ' > "$littlesnitch_settings"
  echo "Wrote $littlesnitch_settings"
  exit 0
fi

[ "$#" -eq 0 ] || usage

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

sudo -v

login_items="$(osascript -e 'tell application "System Events" to get the name of every login item' | tr ',' '\n' | sed 's/^ *//')"
for app in "Magic Switch" "BetterDisplay"; do
  if [ ! -d "/Applications/$app.app" ]; then
    echo "skipped login item $app: not installed"
  elif ! printf '%s\n' "$login_items" | grep -qxF "$app"; then
    echo "+ add login item $app"
    osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"/Applications/$app.app\", hidden:false}" >/dev/null
  fi
done

guid="$(dscl . -read "/Users/$USER" GeneratedUID | awk '{print $2}')"
key=":CBUser-$guid:CBBlueReductionStatus"
cb="$tmp/corebrightness.plist"
cb_changed=0
cb_set() {
  /usr/libexec/PlistBuddy -c "Set $1 $3" "$cb" 2>/dev/null ||
    /usr/libexec/PlistBuddy -c "Add $1 $2 $3" "$cb"
  cb_changed=1
}
sudo /usr/bin/defaults export com.apple.CoreBrightness - | cat > "$cb"
mode="$(/usr/libexec/PlistBuddy -c "Print $key:BlueReductionMode" "$cb" 2>/dev/null || true)"
auto="$(/usr/libexec/PlistBuddy -c "Print $key:AutoBlueReductionEnabled" "$cb" 2>/dev/null || true)"
if [ -z "$mode" ]; then
  echo "skipped Night Shift: open System Settings > Displays > Night Shift once, then rerun"
elif [ "$mode" != "1" ] || [ "$auto" != "1" ]; then
  echo "+ set Night Shift to Sunset to Sunrise"
  /usr/libexec/PlistBuddy -c "Set $key:BlueReductionMode 1" -c "Set $key:AutoBlueReductionEnabled 1" "$cb"
  cb_changed=1
fi
displays="$(/usr/libexec/PlistBuddy -c "Print :DisplayPreferences" "$cb" 2>/dev/null | awk '/^    [^ ]+ = Dict \{$/ {print $1}')"
if [ -z "$displays" ]; then
  echo "skipped auto-brightness: open System Settings > Displays once, then rerun"
fi
for d in $displays; do
  if [ "$(/usr/libexec/PlistBuddy -c "Print :DisplayPreferences:$d:AutoBrightnessEnable" "$cb" 2>/dev/null || true)" != "false" ]; then
    echo "+ turn off automatic brightness for display $d"
    /usr/libexec/PlistBuddy -c "Set :DisplayPreferences:$d:AutoBrightnessEnable false" "$cb" 2>/dev/null ||
      /usr/libexec/PlistBuddy -c "Add :DisplayPreferences:$d:AutoBrightnessEnable bool false" "$cb"
    cb_changed=1
  fi
done
if [ -n "$mode" ] && [ "$(/usr/libexec/PlistBuddy -c "Print :CBUser-$guid:CBColorAdaptationEnabled" "$cb" 2>/dev/null || true)" != "0" ]; then
  echo "+ turn off True Tone"
  cb_set ":CBUser-$guid:CBColorAdaptationEnabled" integer 0
fi
if ! /usr/libexec/PlistBuddy -c "Print :KeyboardBacklight" "$cb" >/dev/null 2>&1; then
  echo "skipped keyboard backlight: change the keyboard brightness once, then rerun"
elif [ "$(/usr/libexec/PlistBuddy -c "Print :KeyboardBacklight:KeyboardBacklightABEnabled" "$cb" 2>/dev/null || true)" != "false" ] ||
  [ "$(/usr/libexec/PlistBuddy -c "Print :KeyboardBacklight:KeyboardBacklightMuted" "$cb" 2>/dev/null || true)" != "true" ]; then
  echo "+ turn off the keyboard backlight and its adjustment in low light"
  cb_set ":KeyboardBacklight:KeyboardBacklightABEnabled" bool false
  cb_set ":KeyboardBacklight:KeyboardBacklightMuted" bool true
fi
if [ "$cb_changed" -eq 1 ]; then
  sudo /usr/bin/defaults import com.apple.CoreBrightness "$cb"
  sudo /usr/bin/killall corebrightnessd
fi

if [ "$(/usr/bin/defaults -currentHost read -g com.apple.mouse.tapBehavior 2>/dev/null || true)" != "1" ]; then
  echo "+ turn on tap to click"
  /usr/bin/defaults -currentHost write -g com.apple.mouse.tapBehavior -int 1
fi

dock_tile() {
  printf '<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>%s</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>' "$1"
}
dock="$tmp/dock.plist"
/usr/bin/defaults export com.apple.dock "$dock"
dock_apps=""
i=0
while id="$(/usr/bin/plutil -extract "persistent-apps.$i.tile-data.bundle-identifier" raw -o - "$dock" 2>/dev/null)"; do
  dock_apps="$dock_apps $id"
  i=$((i + 1))
done
if [ "$dock_apps" != " com.apple.Terminal org.mozilla.firefox" ] ||
  [ "$(/usr/bin/plutil -extract persistent-others raw -o - "$dock" 2>/dev/null || echo 0)" != "0" ]; then
  echo "+ set the Dock to Terminal and Firefox"
  /usr/bin/defaults write com.apple.dock persistent-apps -array \
    "$(dock_tile /System/Applications/Utilities/Terminal.app)" "$(dock_tile /Applications/Firefox.app)"
  /usr/bin/defaults write com.apple.dock persistent-others -array
  /usr/bin/killall Dock
fi

wallpaper="$HOME/wallpaper.jpg"
if [ ! -f "$wallpaper" ]; then
  echo "skipped wallpaper: $wallpaper is missing, run ./sync-macos.sh first"
elif osascript -e 'tell application "System Events" to get picture of every desktop' | tr ',' '\n' | sed 's/^ *//' | grep -qvxF "$wallpaper"; then
  echo "+ set the wallpaper to $wallpaper"
  osascript -e "tell application \"System Events\" to tell every desktop to set picture to \"$wallpaper\"" >/dev/null
fi

diag="/Library/Application Support/CrashReporter/DiagnosticMessagesHistory.plist"
for k in AutoSubmit ThirdPartyDataSubmit; do
  if [ "$(sudo /usr/bin/defaults read "$diag" "$k" 2>/dev/null || true)" != "0" ]; then
    echo "+ turn off $k"
    sudo /usr/bin/defaults write "$diag" "$k" -bool false
  fi
done

for setting in "c sleep 0" "b displaysleep 10" "c womp 0"; do
  set -- $setting
  current="$(pmset -g custom | awk -v sec="$1" -v key="$2" '/^Battery Power:/ {s="b"} /^AC Power:/ {s="c"} s == sec && $1 == key {print $2}')"
  if [ -n "$current" ] && [ "$current" != "$3" ]; then
    echo "+ pmset -$1 $2 $3"
    sudo pmset "-$1" "$2" "$3"
  fi
done

fw=/usr/libexec/ApplicationFirewall/socketfilterfw
for setting in "globalstate enabled" "stealthmode is on" "loggingmode is on"; do
  name="${setting%% *}"
  state="$("$fw" "--get$name" 2>&1 || true)"
  case "$state" in
    *"managed Mac"*) echo "skipped firewall $name: managed by this Mac's MDM" ;;
    *"${setting#* }"*) ;;
    *)
      echo "+ turn on firewall $name"
      sudo "$fw" "--set$name" on >/dev/null ;;
  esac
done

if ! sysadminctl -screenLock status 2>&1 | grep -q 'immediate'; then
  echo "+ require the password immediately after sleep or the screen saver (enter your password)"
  sysadminctl -screenLock immediate -password -
fi

su="/Library/Preferences/com.apple.SoftwareUpdate"
for k in AutomaticCheckEnabled AutomaticDownload ConfigDataInstall CriticalUpdateInstall AutomaticallyInstallAppUpdates; do
  if [ "$(sudo /usr/bin/defaults read "$su" "$k" 2>/dev/null || true)" != "1" ]; then
    echo "+ turn on software update $k"
    sudo /usr/bin/defaults write "$su" "$k" -bool true
  fi
done
if [ "$(sudo /usr/bin/defaults read /Library/Preferences/com.apple.commerce AutoUpdate 2>/dev/null || true)" != "1" ]; then
  echo "+ turn on App Store automatic updates"
  sudo /usr/bin/defaults write /Library/Preferences/com.apple.commerce AutoUpdate -bool true
fi

if sudo /usr/bin/defaults read /Library/Preferences/com.apple.loginwindow autoLoginUser >/dev/null 2>&1; then
  echo "+ turn off automatic login"
  sudo sysadminctl -autologin off
fi

spotlight=/System/Volumes/Data/.Spotlight-V100/VolumeConfiguration.plist
if ! sudo /usr/bin/plutil -convert xml1 -o - "$spotlight" > "$tmp/spotlight.plist" 2>/dev/null; then
  echo "skipped Spotlight exclusions: give Terminal Full Disk Access (System Settings > Privacy & Security), reopen it, and rerun"
else
  if ! /usr/bin/plutil -extract Exclusions xml1 -o "$tmp/exclusions.plist" "$tmp/spotlight.plist" 2>/dev/null; then
    sudo /usr/bin/plutil -insert Exclusions -array "$spotlight"
    : > "$tmp/exclusions.plist"
  fi
  spotlight_changed=0
  while IFS= read -r p; do
    case "$p" in
      /*) path="$p" ;;
      *) path="$HOME/$p" ;;
    esac
    grep -qF "<string>$path</string>" "$tmp/exclusions.plist" && continue
    echo "+ exclude $path from Spotlight"
    sudo /usr/bin/plutil -insert Exclusions -string "$path" -append "$spotlight"
    spotlight_changed=1
  done <<'EOF'
/Library/Developer
.bundle
.cache
.claude
.cocoapods
.codeql
.codex
.electron
.gem
.gradle
.local
.npm
.nvm
.sdkman
.vscode
.yarn
Library/Application Support/Claude
Library/Application Support/Code
Library/Application Support/Firefox
Library/Application Support/Google
Library/Application Support/Slack
Library/Application Support/zoom.us
Library/Caches
Library/Developer
Library/Logs
Library/pnpm
go
work
EOF
  if [ "$spotlight_changed" -eq 1 ]; then
    sudo /usr/bin/killall mds
  fi
fi

if littlesnitch_ready; then
  while IFS= read -r line; do
    printf '%s\n' "$status" | sed 's/^ *//' | grep -qxF -- "$line" && continue
    echo "+ set Little Snitch ${line%% = *} to ${line#* = }"
    sudo "$littlesnitch" write-preference "${line%% = *}" "${line#* = }" </dev/null
  done < "$littlesnitch_settings"
else
  echo "skipped Little Snitch settings:"
  littlesnitch_hint
fi

if command -v gh >/dev/null 2>&1 && ! gh auth status >/dev/null 2>&1; then
  echo "+ gh auth login"
  gh auth login
fi

cat <<'EOF'

Still to do by hand:
- Approve the Little Snitch network extension and any Privacy & Security prompts (Full Disk Access, Accessibility, Bluetooth).
- Pair Magic Switch with the other Mac.
- Sign in to Spotify.
- Log out and back in, then check System Settings > Apple Intelligence & Siri shows Apple Intelligence off.
EOF
