#!/bin/bash
d=$(cd "$(dirname "$0")" && pwd)
IFS= read -r token || exit 0
[[ -n $token && $token == "$(cat "$d/state/token")" ]] || exit 0
exec socat - UNIX-CONNECT:"$1"
