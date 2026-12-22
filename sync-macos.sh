#!/bin/sh
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin
export PATH

repo="$(cd "$(dirname "$0")" && pwd)"
tab="$(printf '\t')"
user=jrogers
if [ -e "$HOME/.config/dotfiles/user" ]; then
  user="$(head -n 1 "$HOME/.config/dotfiles/user")"
  case "$user" in
    ""|.*|*[!A-Za-z0-9._-]*)
      echo "$HOME/.config/dotfiles/user must name a folder in ./macos/Users, such as jrogers." >&2
      exit 1 ;;
  esac
fi
if [ ! -d "$repo/macos/Users/$user" ]; then
  echo "$repo/macos/Users/$user does not exist. Name a folder in ./macos/Users in $HOME/.config/dotfiles/user." >&2
  exit 1
fi
work=""
if [ -e "$HOME/.config/dotfiles/work" ]; then
  overlay="$(head -n 1 "$HOME/.config/dotfiles/work")"
  case "$overlay" in
    ""|*[!a-z0-9-]*)
      echo "$HOME/.config/dotfiles/work must name an overlay, such as work for ./macos-work." >&2
      exit 1 ;;
  esac
  work="$repo/macos-$overlay"
  if [ ! -d "$work" ]; then
    echo "$HOME/.config/dotfiles/work names $overlay, but $work does not exist." >&2
    exit 1
  fi
fi
dry=0
[ "${1:-}" = "-n" ] && dry=1

if [ "$(uname -s)" != "Darwin" ]; then
  echo "This script must run on MacOS." >&2
  exit 1
fi

if [ "$(id -u)" -eq 0 ]; then
  echo "This script must be run as your user, not root." >&2
  exit 1
fi

prefs="
.GlobalPreferences
com.apple.Accessibility
com.apple.ActivityMonitor
com.apple.AdLib
com.apple.AppleMultitouchMouse
com.apple.AppleMultitouchTrackpad
com.apple.CloudSubscriptionFeatures.optIn
com.apple.HIToolbox
com.apple.LaunchServices/com.apple.launchservices.secure
com.apple.Passwords
com.apple.Safari
com.apple.Spotlight
com.apple.Terminal
com.apple.TextInputMenu
com.apple.TextInputMenuAgent
com.apple.WindowManager
com.apple.assistant.support
com.apple.controlcenter
com.apple.dock
com.apple.driver.AppleBluetoothMultitouch.mouse
com.apple.driver.AppleBluetoothMultitouch.trackpad
com.apple.finder
com.apple.keyboard.preferences
com.apple.menuextra.clock
com.apple.ncprefs
com.apple.screensaver
com.apple.symbolichotkeys
com.apple.universalaccess
com.megamansec.magic-switch
pro.betterdisplay.BetterDisplay
"

byhost_prefs="
com.apple.controlcenter
com.apple.screensaver
"

work_prefs="
io.tailscale.ipn.macsys
"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

changed=0
prefs_changed=0
dns_changed=0
sidebar_changed=0
sync_failed=0

run() {
  echo "+ $*"
  [ "$dry" -eq 1 ] || "$@"
}

file_mode() {
  if [ -x "$1" ]; then echo 0755; else echo 0644; fi
}

put() {
  changed=0
  /usr/bin/cmp -s "$1" "$2" 2>/dev/null && return 0
  changed=1
  [ -d "$(dirname "$2")" ] || run /bin/mkdir -p "$(dirname "$2")"
  run /usr/bin/install -m "$3" "$1" "$2"
}

seed_marker() {
  case "$1" in
    "Library/Application Support/Firefox/"*) ;;
    "Library/Application Support/com.apple.sharedfilelist/"*) ;;
    "Library/Application Support/"*/*) printf '%s\n' "$1" | cut -d/ -f1-3 ;;
    Library/Shortcuts/*) echo Library/Shortcuts ;;
    .gitconfig.local|.gitconfig.work|.bash_profile.local) echo "$1" ;;
  esac
}

seed() {
  changed=0
  grep -qxF "$2" "$tmp/seeding" || return 0
  put "$home_src/$1" "$HOME/$1" "$3"
}

put_root() {
  changed=0
  sudo /usr/bin/cmp -s "$1" "$2" 2>/dev/null && return 0
  changed=1
  [ -d "$(dirname "$2")" ] || run sudo /usr/bin/install -d -o root -g wheel -m 0755 "$(dirname "$2")"
  run sudo /usr/bin/install -o root -g wheel -m "$3" "$1" "$2"
}

seed_root() {
  changed=0
  sudo test -e "$2" || put_root "$@"
}

put_json() {
  if [ ! -f "$2" ]; then
    put "$@"
  elif command -v jq >/dev/null; then
    jq -s '.[0] * .[1]' "$2" "$1" > "$tmp/merged.json"
    put "$tmp/merged.json" "$2" "$3"
  else
    changed=0
    echo "skipped $2: install jq, then rerun $(basename "$0")" >&2
  fi
}

defaults_host() {
  if [ "$1" = "byhost" ]; then
    shift
    /usr/bin/defaults -currentHost "$@"
  else
    shift
    /usr/bin/defaults "$@"
  fi
}

keep_entries() {
  n="$(/usr/bin/plutil -extract "$1" raw -o - "$tmp/current.plist" 2>/dev/null)" || return 0
  arr="$1"
  shift
  i=0
  while [ "$i" -lt "$n" ]; do
    id=""
    for field in "$@"; do
      if v="$(/usr/bin/plutil -extract "$arr.$i.$field" raw -o - "$tmp/current.plist" 2>/dev/null)"; then
        id="$v"
        break
      fi
    done
    if [ -n "$id" ] && ! /usr/bin/plutil -extract "$arr" xml1 -o - "$tmp/merged.plist" | grep -qF "<string>$id</string>"; then
      /usr/bin/plutil -insert "$arr" -xml "$(/usr/bin/plutil -extract "$arr.$i" xml1 -o - "$tmp/current.plist" | sed '1,3d;$d')" -append "$tmp/merged.plist"
    fi
    i=$((i + 1))
  done
}

merge_pref() {
  if ! defaults_host "$1" export "$2" "$tmp/current.plist" 2>/dev/null; then
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<plist version="1.0"><dict/></plist>' > "$tmp/current.plist"
  fi
  /bin/cp "$3" "$tmp/merged.plist"
  /usr/libexec/PlistBuddy -c "Merge $tmp/current.plist" "$tmp/merged.plist" >/dev/null 2>&1
  case "$2" in
    com.apple.ncprefs)
      keep_entries apps bundle-id ;;
    com.apple.LaunchServices/com.apple.launchservices.secure)
      keep_entries LSHandlers LSHandlerURLScheme LSHandlerContentType ;;
  esac
  if [ "$(/usr/bin/plutil -convert xml1 -o - "$tmp/current.plist")" = "$(/usr/bin/plutil -convert xml1 -o - "$tmp/merged.plist")" ]; then
    return 0
  fi
  prefs_changed=1
  if [ "$1" = "byhost" ]; then
    echo "+ defaults -currentHost import $2"
  else
    echo "+ defaults import $2"
  fi
  if [ "$dry" -eq 0 ] && ! defaults_host "$1" import "$2" "$tmp/merged.plist"; then
    echo "failed to import $2: give Terminal Full Disk Access (System Settings > Privacy & Security), reopen it, and rerun" >&2
    sync_failed=1
  fi
}

list_files() {
  if [ "$1" = home ]; then sub="Users/$user/"; else sub=; fi
  for tree in "$repo/macos" ${work:+"$work"}; do
    [ -d "$tree/$sub" ] || continue
    (cd "$tree/$sub" && find . -type f ! -name .DS_Store ! -path './Users/*') | sed 's|^\./||' | while IFS= read -r rel; do
      if [ -n "$work" ] && [ "$tree" != "$work" ] && [ -e "$work/$sub$rel" ]; then
        continue
      fi
      printf '%s\t%s\n' "$tree" "$rel"
    done
  done
}

[ "$dry" -eq 1 ] || sudo -v

firefox_dir="$HOME/Library/Application Support/Firefox"
firefox_template=Profiles/escb03o9.default-release
firefox_profile="$firefox_template"
firefox_registered=0
if [ -f "$firefox_dir/profiles.ini" ]; then
  firefox_registered=1
  firefox_profile=$(awk -F= '
    /^\[/ { section = $0; next }
    section == "[Install2656FF1E876E9973]" && $1 == "Default" {
      sub(/^[^=]*=/, ""); installed = $0
    }
    section ~ /^\[Profile[0-9]+\]$/ && $1 == "Name" { names[section] = $2 }
    section ~ /^\[Profile[0-9]+\]$/ && $1 == "Path" {
      sub(/^[^=]*=/, ""); paths[section] = $0
    }
    END {
      if (installed != "") print installed
      else for (profile in names) {
        if (names[profile] == "default-release" && paths[profile] != "") {
          print paths[profile]; break
        }
      }
    }' "$firefox_dir/profiles.ini")
  if [ -z "$firefox_profile" ]; then
    echo "Skipped Firefox settings because profiles.ini does not identify a release profile." >&2
  fi
fi
case "$firefox_profile" in
  ""|/*) ;;
  *) firefox_profile="$firefox_dir/$firefox_profile" ;;
esac

list_files home > "$tmp/home"
while IFS="$tab" read -r tree rel; do
  m="$(seed_marker "$rel")"
  if [ -n "$m" ] && [ ! -e "$HOME/$m" ]; then
    printf '%s\n' "$m"
  fi
done < "$tmp/home" | sort -u > "$tmp/seeding"

while IFS="$tab" read -r tree rel; do
  home_src="$tree/Users/$user"
  f="$home_src/$rel"
  dst="$HOME/$rel"
  mode="$(file_mode "$f")"
  case "$rel" in
    "Library/Application Support/Firefox/$firefox_template/"*)
      [ -n "$firefox_profile" ] || continue
      firefox_file="${rel#Library/Application Support/Firefox/$firefox_template/}"
      dst="$firefox_profile/$firefox_file"
      case "$firefox_file" in
        user.js|chrome/*) put "$f" "$dst" "$mode" ;;
        *) [ -e "$dst" ] || put "$f" "$dst" "$mode" ;;
      esac
      continue ;;
    "Library/Application Support/Firefox/"*.ini)
      if [ "$firefox_registered" -eq 0 ] && [ ! -e "$dst" ]; then
        put "$f" "$dst" "$mode"
      fi
      continue ;;
  esac
  m="$(seed_marker "$rel")"
  if [ -n "$m" ]; then
    seed "$rel" "$m" "$mode"
    continue
  fi
  case "$rel" in
    Library/Preferences/pnpm/*)
      put "$f" "$dst" "$mode" ;;
    Library/Preferences/*)
      ;;
    "Library/Application Support/com.apple.sharedfilelist/"*)
      put "$f" "$dst" "$mode"
      [ "$changed" -eq 0 ] || sidebar_changed=1 ;;
    .claude/settings.json)
      put_json "$f" "$dst" "$mode" ;;
    .ssh/*|.gnupg/*)
      put "$f" "$dst" 0600 ;;
    Library/LaunchAgents/local.hidutilKeyMapping.plist)
      if [ -e "$HOME/.config/dotfiles/swap-section-key" ]; then
        put "$f" "$dst" "$mode"
        if [ "$changed" -eq 1 ]; then
          run launchctl bootout "gui/$(id -u)/local.hidutilKeyMapping" 2>/dev/null || true
          run launchctl bootstrap "gui/$(id -u)" "$dst"
        fi
      else
        echo "skipped ~/$rel: create ~/.config/dotfiles/swap-section-key on a Mac whose keyboard has a § key"
      fi ;;
    *)
      put "$f" "$dst" "$mode" ;;
  esac
done < "$tmp/home"

for d in "$HOME/.ssh" "$HOME/.ssh/agent" "$HOME/.ssh/control" "$HOME/.ssh/config.d" "$HOME/.gnupg"; do
  if [ -d "$d" ] && [ "$(/usr/bin/stat -f %Lp "$d")" != "700" ]; then
    run /bin/chmod 700 "$d"
  fi
done

if [ -f "$HOME/.gitconfig.work" ]; then
  work_email=$(git config -f "$HOME/.gitconfig.work" user.email 2>/dev/null || true)
  work_key=$(git config -f "$HOME/.gitconfig.work" user.signingkey 2>/dev/null || true)
  work_commit_sign=$(git config -f "$HOME/.gitconfig.work" --type=bool --default=false --get commit.gpgsign 2>/dev/null || true)
  work_tag_sign=$(git config -f "$HOME/.gitconfig.work" --type=bool --default=false --get tag.gpgsign 2>/dev/null || true)
  case "$work_email" in
    ""|you@example.invalid) echo "Set user.email in ~/.gitconfig.work to your work email." >&2 ;;
  esac
  if [ "$work_commit_sign" != false ] || [ "$work_tag_sign" != false ]; then
    case "$work_key" in
      ""|YOUR-WORK-KEY-ID) echo "Set user.signingkey in ~/.gitconfig.work to your work signing key." >&2 ;;
    esac
  fi
fi

if [ -n "$work" ] && [ -f "$HOME/.bash_profile.local" ] && [ -f "$work/Users/$user/.bash_profile.local" ]; then
  for name in $(sed -n 's/^export \([A-Z_]*\)=$/\1/p' "$work/Users/$user/.bash_profile.local"); do
    if ! grep -Eq "^[[:space:]]*(export )?$name=[\"']?[^\"'[:space:]]" "$HOME/.bash_profile.local"; then
      echo "Set $name in ~/.bash_profile.local." >&2
    fi
  done
fi

for p in $prefs; do
  [ -f "$repo/macos/Users/$user/Library/Preferences/$p.plist" ] || continue
  domain="$p"
  [ "$p" = ".GlobalPreferences" ] && domain="NSGlobalDomain"
  case "$domain" in
    com.apple.Safari|com.megamansec.magic-switch)
      if [ ! -d "$HOME/Library/Containers/$domain" ]; then
        echo "skipped $domain: open the app once, then rerun $(basename "$0")"
        continue
      fi ;;
  esac
  merge_pref any "$domain" "$repo/macos/Users/$user/Library/Preferences/$p.plist"
done

for p in $byhost_prefs; do
  for f in "$repo/macos/Users/$user/Library/Preferences/ByHost/$p".*.plist; do
    [ -f "$f" ] || continue
    merge_pref byhost "$p" "$f"
  done
done

if [ -n "$work" ]; then
  for p in $work_prefs; do
    [ -f "$work/Users/$user/Library/Preferences/$p.plist" ] || continue
    merge_pref any "$p" "$work/Users/$user/Library/Preferences/$p.plist"
  done
fi

list_files system > "$tmp/system"
while IFS="$tab" read -r tree rel; do
  f="$tree/$rel"
  case "$rel" in
    etc/shells)
      grep -v '^#' "$f" | grep -v '^$' | while IFS= read -r shell; do
        if ! grep -qxF "$shell" /etc/shells; then
          echo "+ append $shell to /etc/shells"
          [ "$dry" -eq 1 ] || printf '%s\n' "$shell" | sudo /usr/bin/tee -a /etc/shells >/dev/null
        fi
      done ;;
    etc/sudoers.d/*)
      /usr/sbin/visudo -cqf "$f"
      put_root "$f" "/$rel" 0440 ;;
    var/at/tabs/"$user")
      for t in "$repo/macos/$rel" ${work:+"$work/$rel"}; do
        [ ! -f "$t" ] || sed '/^# /d' "$t"
      done > "$tmp/crontab"
      if ! { crontab -l 2>/dev/null | grep -v '^# '; } | /usr/bin/cmp -s - "$tmp/crontab"; then
        run crontab "$tmp/crontab"
      fi ;;
    var/at/tabs/*)
      ;;
    usr/local/bin/*)
      put_root "$f" "/$rel" 0755 ;;
    usr/local/etc/blocked-hosts)
      seed_root "$f" "/$rel" 0644 ;;
    usr/local/etc/cloaked-hosts|usr/local/etc/forwarded-hosts)
      put_root "$f" "/$rel" 0644
      [ "$changed" -eq 0 ] || dns_changed=1 ;;
    usr/local/etc/*)
      put_root "$f" "/$rel" 0644 ;;
    opt/homebrew/*)
      if [ -d /opt/homebrew/etc ]; then
        put "$f" "/$rel" 0644
        [ "$changed" -eq 0 ] || dns_changed=1
      else
        echo "skipped /$rel: Homebrew is not installed yet"
      fi ;;
    *)
      echo "skipped /$rel: no rule for it in $(basename "$0")" ;;
  esac
done < "$tmp/system"

if [ -x /opt/homebrew/sbin/dnscrypt-proxy ]; then
  dns_loaded=0
  for plist in /Library/LaunchDaemons/*dnscrypt-proxy*.plist; do
    [ -f "$plist" ] || continue
    dns_job="system/$(/usr/bin/plutil -extract Label raw -o - "$plist")"
    /bin/launchctl print "$dns_job" >/dev/null 2>&1 || continue
    dns_loaded=1
    if [ "$dns_changed" -eq 1 ]; then
      run sudo /bin/launchctl kickstart -k "$dns_job" || sync_failed=1
    fi
  done
  if [ "$dns_loaded" -eq 0 ]; then
    run sudo /opt/homebrew/bin/brew services start dnscrypt-proxy || sync_failed=1
  fi
fi

configure_work_dns() {
  [ "$work" = "$repo/macos-work" ] && [ -x /opt/homebrew/sbin/dnscrypt-proxy ] || return 0

  local_dns_ready=0
  for attempt in 1 2 3; do
    if /usr/bin/dig @127.0.0.1 +short +time=1 +tries=1 example.com. A | grep -Eq '^[0-9]+(\.[0-9]+){3}$'; then
      local_dns_ready=1
      break
    fi
    [ "$attempt" -eq 3 ] || sleep 1
  done
  if [ "$local_dns_ready" -eq 0 ]; then
    echo "Skipped work DNS setup because dnscrypt-proxy did not resolve example.com. Rerun $(basename "$0") once local DNS is ready." >&2
    return 0
  fi

  if ! /usr/sbin/networksetup -getdnsservers Wi-Fi 2>/dev/null | grep -qxF 127.0.0.1; then
    run sudo /usr/local/bin/mac_override_dns || return 1
  fi

  tailscale=/Applications/Tailscale.app/Contents/MacOS/Tailscale
  [ -x "$tailscale" ] || return 0
  [ "$("$tailscale" get accept-dns 2>/dev/null || true)" != false ] || return 0

  if [ "$dry" -eq 0 ] && ! /usr/sbin/networksetup -getdnsservers Wi-Fi 2>/dev/null | grep -qxF 127.0.0.1; then
    echo "Skipped Tailscale DNS setup because Wi-Fi DNS is not set to 127.0.0.1." >&2
    return 0
  fi
  if ! tailscale_name=$("$tailscale" status --json --peers=false 2>/dev/null |
       jq -er 'select(.BackendState == "Running") | .Self.DNSName | select(type == "string" and length > 0)'); then
    echo "Skipped Tailscale DNS setup. Sign in and connect to Tailscale, then rerun $(basename "$0")." >&2
    return 0
  fi
  if ! tailscale_ipv4=$("$tailscale" ip -4 2>/dev/null) || [ -z "$tailscale_ipv4" ] ||
     ! /usr/bin/dig @127.0.0.1 +short +time=1 +tries=1 "$tailscale_name" A | grep -qxF "$tailscale_ipv4"; then
    echo "Skipped Tailscale DNS setup because dnscrypt-proxy did not resolve the local MagicDNS name." >&2
    return 0
  fi

  run "$tailscale" set --accept-dns=false
}

if ! configure_work_dns; then
  echo "Could not apply work DNS settings. Rerun $(basename "$0") after resolving the error above." >&2
  sync_failed=1
fi

if [ "$sidebar_changed" -eq 1 ]; then
  run /usr/bin/killall sharedfilelistd Finder 2>/dev/null || true
fi

if [ "$prefs_changed" -eq 1 ]; then
  run /usr/bin/killall Dock Finder SystemUIServer ControlCenter 2>/dev/null || true
  echo "Log out and back in to apply the trackpad, keyboard and default app settings."
fi

if [ "$sync_failed" -eq 1 ]; then
  exit 1
fi
