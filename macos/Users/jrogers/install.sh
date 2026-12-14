#!/bin/sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
eval "$(/opt/homebrew/bin/brew shellenv)"
brew bundle --file="$HOME/Brewfile" || exit 1
if [ -f "$HOME/Brewfile.work" ]; then
  brew bundle --file="$HOME/Brewfile.work" || exit 1
fi
if [ -x /opt/homebrew/bin/bash ]; then
  login_user="$(id -un)"
  if [ "$(/usr/bin/dscl . -read "/Users/$login_user" UserShell 2>/dev/null)" != "UserShell: /opt/homebrew/bin/bash" ]; then
    sudo chsh -s /opt/homebrew/bin/bash "$login_user"
  fi
fi

sudo /usr/local/bin/multi_block_spam_hostnames

for key in personal-random personal-github work-github; do
  if [ ! -f ~/.ssh/id_ed25519-$key ]; then
    echo "Generating $key SSH key"
    ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519-$key
  fi
done
