#!/bin/bash
d=$(cd "$(dirname "$0")" && pwd)
mode=${1:-full}
if [[ $mode != copy-only ]]; then
  IFS= read -r -t 30 token || exit 0
  [[ -n $token && $token == "$(cat "$d/state/token")" ]] || exit 0
fi
IFS= read -r -t 30 line || exit 0
[[ $mode == copy-only && $line != "copy "* ]] && exit 0
tmp=$(mktemp -d "${TMPDIR:-/tmp}/claude-docker.XXXXXX") || exit 0
trap 'rm -rf "$tmp"' EXIT
trap 'exit 143' TERM HUP
case $line in
  "open "*)
    url=${line#open }
    if [[ $url =~ ^https?://[^[:space:][:cntrl:]]+$ ]] && /usr/bin/open "$url"; then echo ok; else echo failed; fi ;;
  "copy "*)
    size=${line#copy }
    [[ $size =~ ^[0-9]{1,12}$ && $size != 0?* ]] || exit 0
    [[ $mode == copy-only ]] && ((size > 4 * 1024 * 1024)) && exit 0
    head -c "$size" > "$tmp/clip"
    (($(wc -c < "$tmp/clip") == size)) && /usr/bin/pbcopy < "$tmp/clip" && echo ok ;;
  "suspend /dev/ttys"*)
    tty=${line#suspend /dev/}
    [[ $tty =~ ^ttys[0-9]+$ ]] || exit 0
    pgid=$(ps -o tpgid= -t "$tty" | awk 'NR == 1 {print $1}')
    [[ $pgid =~ ^[1-9][0-9]*$ ]] && kill -TSTP -- "-$pgid" 2>/dev/null || exit 0
    for _ in $(seq 40); do [[ $(ps -o stat= -p "$pgid") == T* ]] && break; sleep 0.05; done
    echo ok ;;
  chrome)
    if ! nc -z 127.0.0.1 9222 2>/dev/null; then
      profile=$d/chrome-profile
      ublock_lite=ddkjiahejlhfcafbddmgiahcphecmpfh
      mkdir -p "$profile/External Extensions"
      echo '{"external_update_url": "https://clients2.google.com/service/update2/crx"}' \
        > "$profile/External Extensions/$ublock_lite.json"
      /usr/bin/open -na "Google Chrome" --args \
        --remote-debugging-port=9222 \
        --user-data-dir="$profile" \
        --no-first-run --no-default-browser-check
      for _ in $(seq 150); do nc -z 127.0.0.1 9222 2>/dev/null && break; sleep 0.1; done
    fi
    nc -z 127.0.0.1 9222 2>/dev/null && echo ok || echo "Chrome did not open port 9222" ;;
  paste-text)
    /usr/bin/pbpaste ;;
  paste-types)
    info=$(/usr/bin/osascript -e 'clipboard info' 2>/dev/null)
    [[ $info == *PNGf* || $info == *TIFF* ]] && echo image/png
    [[ $info == *utf8* || $info == *ut16* || $info == *string* ]] && printf 'UTF8_STRING\ntext/plain\n'
    ;;
  paste-image)
    /usr/bin/osascript \
      -e "set f to open for access (POSIX file \"$tmp/png\") with write permission" \
      -e 'try' -e 'write (the clipboard as «class PNGf») to f' -e 'end try' \
      -e 'close access f' >/dev/null 2>&1
    cat "$tmp/png" ;;
  "run "*)
    rest=${line#run }
    size=${rest%% *}
    dir=${rest#* }
    [[ $size =~ ^[0-9]+$ ]] || exit 0
    IFS= read -r script || exit 0
    printf '%s' "$script" | base64 -d > "$tmp/script" || exit 0
    : > "$tmp/stdin"
    if ((size > 0)); then
      head -c "$size" > "$tmp/stdin"
      (($(wc -c < "$tmp/stdin") == size)) || exit 0
    fi
    if ! cd "$dir" 2>/dev/null; then
      echo "mac: $dir does not exist on the Mac"
      echo "__CLAUDE_DOCKER_EXIT__1"
      exit 0
    fi
    sh=/bin/bash
    [[ -x /opt/homebrew/bin/bash ]] && sh=/opt/homebrew/bin/bash
    unset $(compgen -v SOCAT_)
    exec 3<&0
    set -m
    "$sh" -l "$tmp/script" < "$tmp/stdin" 2>&1 3<&- &
    pid=$!
    trap 'kill -TERM -- -"$pid" 2>/dev/null; exit 143' TERM HUP
    { while IFS= read -r _; do :; done; kill -TERM -- -"$pid" 2>/dev/null; } <&3 &
    watcher=$!
    wait "$pid"
    status=$?
    kill "$watcher" 2>/dev/null
    echo "__CLAUDE_DOCKER_EXIT__$status" ;;
esac
