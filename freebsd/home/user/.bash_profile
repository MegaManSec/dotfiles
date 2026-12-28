# History settings
HISTCONTROL=ignoreboth
HISTSIZE=1000000
HISTFILESIZE=2000000
HISTIGNORE="&:[ ]*:exit:ls:bg:fg:history:clear"
export HISTTIMEFORMAT='%F %T '
shopt -s histappend cmdhist
#export PROMPT_COMMAND="history -a; history -c; history -r; $PROMPT_COMMAND"

# Shell options
shopt -s checkwinsize
shopt -s dirspell globstar 2>/dev/null
shopt -u cdspell nocaseglob

# Default editor
export EDITOR=nano
export VISUAL=nano

# Telemetry opt-outs
export GH_TELEMETRY=false
export DO_NOT_TRACK=true

# Grep and less colors
export GREP_COLORS='mt=1;35;40'
export LESS_TERMCAP_mb=$'\E[01;31m'       # blinking
export LESS_TERMCAP_md=$'\E[01;38;5;74m'  # bold
export LESS_TERMCAP_me=$'\E[0m'
export LESS_TERMCAP_se=$'\E[0m'
export LESS_TERMCAP_so=$'\E[38;5;246m'
export LESS_TERMCAP_ue=$'\E[0m'
export LESS_TERMCAP_us=$'\E[04;38;5;146m'

# Prompt, locale and OS-specific settings
case "$OSTYPE" in
  darwin*)
    chflags uappnd ~/.bash_history
    complete -W "NSGlobalDomain" defaults
    export LC_COLLATE=C
    export LC_CTYPE=en_US.UTF-8
    export BASH_SILENCE_DEPRECATION_WARNING=1
    export PNPM_HOME="$HOME/Library/pnpm"

    # Homebrew and GNU utilities
    if [[ -f /opt/homebrew/bin/brew ]]; then
      export HOMEBREW_PREFIX=/opt/homebrew HOMEBREW_CELLAR=/opt/homebrew/Cellar HOMEBREW_REPOSITORY=/opt/homebrew
      export INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"
      PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
      PATH="$HOMEBREW_PREFIX/opt/gnu-sed/libexec/gnubin:$PATH"
      PATH="$HOMEBREW_PREFIX/opt/gawk/libexec/gnubin:$PATH"
      PATH="$HOMEBREW_PREFIX/opt/grep/libexec/gnubin:$PATH"
      PATH="$HOMEBREW_PREFIX/opt/curl/bin:$PATH"
      PATH="$HOMEBREW_PREFIX/opt/coreutils/libexec/gnubin:$PATH"

      # Load GRC and Bash completion
      export GRC_ALIASES=true
      [[ -r "$HOMEBREW_PREFIX/etc/grc.sh" ]] && source "$HOMEBREW_PREFIX/etc/grc.sh"
      [[ -r "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh" ]] && source "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh"
    fi

    # Terminal prompt
    PS1="\[\e[32m\][\[\e[m\]\[\e[31m\]\u\[\e[m\]\[\e[33m\]@\[\e[m\]\[\e[32m\]\h\[\e[m\]:\[\e[36m\]\w\[\e[m\]\[\e[32m\]]\[\e[m\]\[\e[32m\]\\$\[\e[m\] "

    # CodeQL scans. XXX: Should standardize these and add Golang and Python (at least), and double check whether githubsecuritylab/codeql-java-queries is needed.

    if command -v codeql &>/dev/null; then
      codeql-scan-build() {
        mkdir -p /tmp/cql
        codeql database create /tmp/cql/"$(basename "$PWD")" --language=javascript --overwrite
      }
      codeql-scan-custom() {
        codeql database analyze --rerun /tmp/cql/"$(basename "$PWD")" "${CODEQL_CUSTOM_QUERIES:-$HOME/work/CodeQL-Custom-Queries}"/ --format=sarifv2.1.0 --output=/tmp/cql/"scan-$(basename "$PWD")-$(date +%s).sarif"
      }
      codeql-scan-large() {
        codeql database analyze --rerun /tmp/cql/"$(basename "$PWD")" ~/work/codeql-repo/javascript/ql/src/codeql-suites/java* --format=sarifv2.1.0 --output=/tmp/cql/"scan-$(basename "$PWD")-$(date +%s).sarif"
      }
      codeql-scan-java() (
        mkdir -p /tmp/cql
        export PATH="/opt/homebrew/opt/openjdk@21/bin:$PATH" JAVA_HOME=/opt/homebrew/opt/openjdk@21 # XXX: Change version
        codeql database create /tmp/cql/"$(basename "$PWD")" --language=java --overwrite
        codeql database analyze --rerun /tmp/cql/"$(basename "$PWD")" --ram=28000 ~/work/codeql-repo/java/ql/src/codeql-suites/java* --format=sarifv2.1.0 --output=/tmp/cql/"scan-$(basename "$PWD")-$(date +%s).sarif"
        codeql database analyze --rerun /tmp/cql/"$(basename "$PWD")" --ram=28000 --download githubsecuritylab/codeql-java-queries ~/work/CodeQL-Community-Packs/java/src/suites/* --format=sarifv2.1.0  --output=/tmp/cql/"scan-$(basename "$PWD")-$(date +%s)-gls.sarif"
      )
    fi
    copy() {
      if [ ! -t 0 ]; then
        pbcopy
        return
      fi
      if [ "$#" -eq 0 ]; then
        printf 'usage: copy [FILE...]\n       echo "text" | copy\n' >&2
        return 64
      fi
      cat -- "$@" | pbcopy
    }

    ;;
  freebsd*|linux*)
    PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
    export GPG_TTY=$(tty)
    if [[ "$OSTYPE" == freebsd* ]]; then
      export LC_ALL=C.UTF-8
      [[ -f /usr/local/share/bash-completion/bash_completion.sh ]] && \
        source /usr/local/share/bash-completion/bash_completion.sh
    else
      [[ -z "${BASH_COMPLETION_VERSINFO:-}" && -r /usr/share/bash-completion/bash_completion ]] && \
        source /usr/share/bash-completion/bash_completion
    fi
    ;;
esac

# Aliases
alias ls='ls -GFh --color=auto'
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias cp='cp -p'
alias grep='grep --color=auto'
alias grpe=grep
alias hcurl='curl -sS -o /dev/null -D -'
case "$OSTYPE" in
  darwin*) alias psf='pstree' ;;
  freebsd*) alias psf='ps -d' ;;
  linux*) alias psf='ps -ef --forest' ;;
esac
if [[ "$OSTYPE" == freebsd* ]]; then
  alias ipgrep='grep -E '\''[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}'\'''
else
  alias ipgrep='grep -E "\b((25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])\.){3}(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])\b"'
fi

# SSH agent management
if [[ -z ${CLAUDE_DOCKER:-} ]]; then
  [[ -d ~/.ssh/agent ]] || mkdir -p -m 700 ~/.ssh/agent
  export SSH_AUTH_SOCK=~/.ssh/agent/ssh-agent.sock
  ssh-add -l 2>/dev/null >/dev/null
  if [ $? -ge 2 ]; then
    rm "$SSH_AUTH_SOCK" &>/dev/null
    ssh-agent -a "$SSH_AUTH_SOCK" >/dev/null
  fi
fi


# jq 1.8.2 or newer for urlencode/urldecode, checked once per shell
_url_jq() {
  if [[ -z "${_url_jq_ok+set}" ]]; then
    local v
    v=$(jq --version 2>/dev/null)
    _url_jq_ok=0
    [[ "${v#jq-}" =~ ^([0-9]+)\.([0-9]+)(\.([0-9]+))? ]] &&
      (( BASH_REMATCH[1] * 10000 + BASH_REMATCH[2] * 100 + ${BASH_REMATCH[4]:-0} >= 10802 )) && _url_jq_ok=1
  fi
  (( _url_jq_ok ))
}

# URL encode function
urlencode() {
  local s
  if [ "$#" -eq 0 ]; then s=$(cat); else s=$1; fi
  if _url_jq; then
    printf '%s' "$s" | jq -sRr @uri
  else
    printf '%s' "$s" | od -An -v -tx1 | LC_ALL=C awk '
      BEGIN { for (n = 32; n < 127; n++) { c = sprintf("%c", n); if (c ~ /[A-Za-z0-9._~-]/) keep[sprintf("%02x", n)] = c } }
      { for (i = 1; i <= NF; i++) printf "%s", (($i in keep) ? keep[$i] : "%" toupper($i)) }
      END { print "" }'
  fi
}

# URL decode function
urldecode() {
  local s
  if [ "$#" -eq 0 ]; then s=$(cat); else s=$1; fi
  if _url_jq; then
    printf '%s' "$s" | jq -sRr @urid
  else
    printf '%s' "$s" | LC_ALL=C awk '
      BEGIN { for (n = 0; n < 256; n++) hex[sprintf("%02x", n)] = n }
      { line[NR] = $0 }
      END {
        for (r = 1; r <= NR; r++) {
          n = split(line[r], part, "%")
          for (i = 2; i <= n; i++)
            if (!(tolower(substr(part[i], 1, 2)) in hex)) { print "urldecode: invalid escape %" substr(part[i], 1, 2) > "/dev/stderr"; exit 1 }
        }
        if (NR == 0) print ""
        for (r = 1; r <= NR; r++) {
          n = split(line[r], part, "%")
          printf "%s", part[1]
          for (i = 2; i <= n; i++) printf "%c%s", hex[tolower(substr(part[i], 1, 2))], substr(part[i], 3)
          printf "\n"
        }
      }'
  fi
}


ntmp() {
  local dir f editor
  dir="${TMPDIR:-/tmp}/nano"
  mkdir -p "$dir" || return
  f=$(mktemp "$dir/nano.XXXXXX") || return
  editor=${VISUAL:-${EDITOR:-vi}}
  eval "$editor \"\$f\""
  [ -s "$f" ] && printf '%s\n' "$f" || rm -f "$f"
}

# nvm
export NVM_DIR="$HOME/.nvm"
if [[ -n ${CLAUDE_DOCKER:-} ]]; then
  :
elif [[ -s "$NVM_DIR/nvm.sh" ]]; then
  source "$NVM_DIR/nvm.sh" --no-use
  [[ -r "$NVM_DIR/bash_completion" ]] && source "$NVM_DIR/bash_completion"
elif [[ -s "${HOMEBREW_PREFIX:-}/opt/nvm/nvm.sh" ]]; then
  source "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" --no-use
  [[ -r "$HOMEBREW_PREFIX/opt/nvm/etc/bash_completion.d/nvm" ]] && source "$HOMEBREW_PREFIX/opt/nvm/etc/bash_completion.d/nvm"
fi

# Default Node on PATH, and switch versions on entering a directory with .nvmrc
if command -v nvm &>/dev/null; then
  nvm_alias=""
  [[ -r "$NVM_DIR/alias/default" ]] && nvm_alias=$(<"$NVM_DIR/alias/default")
  nvm_default="$NVM_DIR/versions/node/v${nvm_alias#v}"
  if [[ -n "$nvm_alias" && -d "$nvm_default/bin" ]]; then
    PATH="$nvm_default/bin:$PATH"
    export NVM_BIN="$nvm_default/bin"
  else
    nvm use default --silent &>/dev/null
  fi
  unset nvm_alias nvm_default

  _nvm_fast_use() {
    [[ -r "$1" && -n "${NVM_BIN:-}" && ":$PATH:" == *":$NVM_BIN:"* ]] || return 1
    local want dir=""
    want=$(<"$1")
    want=${want//[[:space:]]/}
    want=${want#v}
    if [[ "$want" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      dir="$NVM_DIR/versions/node/v$want"
    elif [[ "$want" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
      dir=$(printf '%s\n' "$NVM_DIR/versions/node/v$want".* | sort -V | tail -n 1)
    fi
    [[ -n "$dir" && -d "$dir/bin" ]] || return 1
    PATH=${PATH/"$NVM_BIN"/"$dir/bin"}
    export NVM_BIN="$dir/bin" NVM_INC="$dir/include/node"
  }

  enter_directory() {
    [[ $PWD == "$PREV_PWD" ]] && return
    PREV_PWD=$PWD
    if [[ -r .nvmrc ]]; then
      _nvm_fast_use .nvmrc || nvm use
      NVM_DIRTY=true
    elif [[ $NVM_DIRTY == true ]]; then
      _nvm_fast_use "$NVM_DIR/alias/default" || nvm use default
      NVM_DIRTY=false
    fi
  }
  PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }enter_directory"
fi

[[ -d "$HOME/go/bin" ]] && PATH="$HOME/go/bin:$PATH"
[[ -d "$HOME/.yarn/bin" ]] && PATH="$HOME/.yarn/bin:$PATH"
[[ -n "${PNPM_HOME:-}" ]] && PATH="$PNPM_HOME/bin:$PATH"
[[ -d "$HOME/bin" ]] && PATH="$HOME/bin:$PATH"
[[ -d "$HOME/.local/bin" ]] && PATH="$HOME/.local/bin:$PATH"

[[ -r "$HOME/.bash_profile.work" ]] && source "$HOME/.bash_profile.work"
[[ -r "$HOME/.bash_profile.local" ]] && source "$HOME/.bash_profile.local"

# Drop duplicate and empty PATH entries
path_dedup=""
IFS=: read -ra path_dirs <<< "$PATH"
for path_dir in "${path_dirs[@]}"; do
  [[ -z "$path_dir" || ":$path_dedup:" == *":$path_dir:"* ]] || path_dedup="${path_dedup:+$path_dedup:}$path_dir"
done
PATH=$path_dedup
unset path_dedup path_dirs path_dir
