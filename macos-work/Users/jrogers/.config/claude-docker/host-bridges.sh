#!/bin/bash
d=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

command -v socat >/dev/null || { echo "claude-docker: run 'brew install socat' first" >&2; exit 1; }

mkdir -p -m 700 "$d/state"
if [[ ! -s $d/state/token ]]; then
  (umask 077; head -c 32 /dev/urandom | base64 | tr -d '/+=\n' > "$d/state/token")
fi

ver=$(cat "$d"/host-*.sh | shasum | cut -c1-12)
if [[ $(cat "$d/state/bridges.version" 2>/dev/null) != "$ver" ]]; then
  pkill -f 'socat TCP-LISTEN:4782[0-9]' 2>/dev/null && sleep 0.3
  echo "$ver" > "$d/state/bridges.version"
fi

start() {
  nc -z 127.0.0.1 "$1" 2>/dev/null && return
  (cd / && env -u ANTHROPIC_API_KEY perl -MPOSIX -e 'exit if fork // 1; setsid(); exec @ARGV' \
    socat TCP-LISTEN:"$1",bind=127.0.0.1,reuseaddr,fork"${3:+,$3}" "$2" </dev/null >/dev/null 2>&1)
}

gpgconf --launch gpg-agent
start 47821 EXEC:"$d/host-gate.sh $(gpgconf --list-dirs agent-extra-socket)"
start 47822 EXEC:"$d/host-gate.sh ${SSH_AUTH_SOCK:-$HOME/.ssh/agent/ssh-agent.sock}"
start 47823 EXEC:"$d/host-handler.sh full"
start 47825 EXEC:"$d/host-handler.sh copy-only" max-children=8

fprs=$(gpg --list-secret-keys --with-colons 2>/dev/null | awk -F: '$1=="fpr"{print $10}')
[[ -n $fprs ]] && gpg --export --armor $fprs > "$d/state/pubkeys.asc" 2>/dev/null
gpg --export-ownertrust > "$d/state/ownertrust.txt" 2>/dev/null
exit 0
