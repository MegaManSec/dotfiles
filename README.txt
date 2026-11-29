This repository contains the configuration changes I have made on my FreeBSD system, as well as my MacOS system.

To apply ./macos to a Mac, run ./sync-macos.sh as your user (-n prints what it would change). On a work Mac it also applies that Mac's overlay (./macos-aisle), whose files replace the base files with the same path.

Before wiping the old Mac: run ./wifi-macos.sh export <file> and ./extras-macos.sh export-littlesnitch, export your GPG keys (see GPG signing below), and back up ~/.ssh (keys and known_hosts) and your real ~/.gitconfig.work outside this repository.

On a new Mac:
1. Run xcode-select --install, then git clone https://github.com/MegaManSec/dotfiles.git and cd into it.
2. Copy your SSH keys from your backup into ~/.ssh as id_ed25519-personal-github, id_ed25519-personal-random and (on a work Mac) id_ed25519-work-github, and chmod 600 ~/.ssh/id_*, so ~/install.sh does not generate new ones.
3. On a work Mac only, name its overlay: mkdir -p ~/.config/dotfiles && echo aisle > ~/.config/dotfiles/work.
4. Give Terminal Full Disk Access (System Settings > Privacy & Security > Full Disk Access), quit and reopen it, then run ./sync-macos.sh, then ~/install.sh, then ./sync-macos.sh again. ~/install.sh also installs ~/Brewfile.work if there is one.
5. Import your GPG keys and check signing (see GPG signing below). On the Aisle Mac, put your work email and signing key in ~/.gitconfig.work first, then install Tailscale by hand and sign in.
6. Download and install these apps by hand from their own websites (not with Homebrew): BetterDisplay (activate its license again), Claude, Claude Code, Codex, Firefox, Google Chrome, LibreOffice, Little Snitch and Spotify, plus nvm, Node, yarn and pnpm if you need them (their settings are already synced).
7. Open Little Snitch, approve its network extension, and turn on Settings > Security > Allow access via Terminal.
8. Run ./extras-macos.sh and do the steps it prints at the end.
9. Open Safari and Magic Switch once, then run ./sync-macos.sh again: their settings can only be written after their first launch.
10. Run ./wifi-macos.sh import <file> with the file exported from the old Mac.
11. Run git remote set-url origin git@github.com:MegaManSec/dotfiles.git to push over SSH.

CodeQL isn't installed by default: run brew install --cask codeql, and new shells get the codeql-scan-* functions.

On a Mac whose built-in keyboard has a § key, create ~/.config/dotfiles/swap-section-key before syncing to swap § and `.

Little Snitch settings (not rules) live in ./littlesnitch-settings.txt, which ./extras-macos.sh applies; refresh it with ./extras-macos.sh export-littlesnitch.

Wi-Fi passwords are private, so they are not stored here: export them with ./wifi-macos.sh export <file> outside this repository (one admin prompt per network with a password), and load that file on the other Mac with ./wifi-macos.sh import <file>.

GPG signing: every commit is signed. MegaManSec repositories always use the MegaManSec key 3379787973CD418B. Other repositories use the key in ~/.gitconfig.work on the Aisle Mac, and the MegaManSec key everywhere else, including FreeBSD. The keys are not stored here.
- Export, on the old Mac into a directory <dir> outside this repository: gpg --export-secret-keys --armor > <dir>/gpg-secret-keys.asc, gpg --export-ownertrust > <dir>/gpg-ownertrust.txt, and cp -R ~/.gnupg/openpgp-revocs.d <dir>/.
- Import: gpg --import <dir>/gpg-secret-keys.asc, gpg --import-ownertrust <dir>/gpg-ownertrust.txt, and cp -R <dir>/openpgp-revocs.d ~/.gnupg/ && chmod 700 ~/.gnupg/openpgp-revocs.d.
- Check: git init ~/signtest && git -C ~/signtest commit --allow-empty -m test, then git -C ~/signtest log --show-signature -1 must say Good signature with the key you expect, then rm -rf ~/signtest. On a Mac, tick Save in Keychain at the passphrase prompt. On a work Mac, check a MegaManSec repository too.
- FreeBSD: pkg install gnupg pinentry-curses, then import only the MegaManSec key: gpg --export-secret-keys --armor 3379787973CD418B > <dir>/megamansec-key.asc on the Mac, and gpg --import <dir>/megamansec-key.asc on FreeBSD.
- New work key on the Aisle Mac: gpg --quick-generate-key "Joshua Rogers <work email>" ed25519 sign never, and put the ID from gpg --list-secret-keys --keyid-format long in ~/.gitconfig.work as signingkey. Then, with gh on the work account: gh auth refresh -s write:gpg_key, gpg --armor --export <ID> > <dir>/work-key.asc, and gh gpg-key add <dir>/work-key.asc --title "<this Mac>". Export your keys again afterwards.

On FreeBSD, if ~/.bashrc is still a symlink to ~/.bash_profile, rm it before copying the new one, or cp overwrites ~/.bash_profile.

The following files should be kept in sync:

./macos/Users/jrogers/.nanorc
./freebsd/home/user/.nanorc

./macos/Users/jrogers/.bash_profile
./freebsd/home/user/.bash_profile

./macos/Users/jrogers/.bashrc
./freebsd/home/user/.bashrc

./macos/Users/jrogers/.gitconfig
./freebsd/home/user/.gitconfig

./macos/Users/jrogers/.gitconfig.megamansec
./freebsd/home/user/.gitconfig.megamansec

./macos/Users/jrogers/.ssh
./freebsd/home/user/.ssh

./macos/usr/local/etc/blocked-hosts
./freebsd/usr/local/etc/blocked-hosts

./macos/usr/local/etc/cloaked-hosts
./freebsd/usr/local/etc/cloaked-hosts

./macos/usr/local/etc/forwarded-hosts
./freebsd/usr/local/etc/forwarded-hosts

./macos/usr/local/etc/nanorc
./freebsd/usr/local/etc/nanorc

./macos/usr/local/bin/multi_block_spam_hostnames
./freebsd/usr/local/bin/multi_block_spam_hostnames

./macos/usr/local/bin/body
./freebsd/usr/local/bin/body

./macos/Users/jrogers/.npmrc
./freebsd/home/user/.npmrc

./macos/Users/jrogers/.yarnrc.yml
./freebsd/home/user/.yarnrc.yml

./macos/Users/jrogers/.yarnrc
./freebsd/home/user/.yarnrc

./macos/Users/jrogers/.config/uv/uv.toml
./freebsd/home/user/.config/uv/uv.toml

./macos/Users/jrogers/Library/Preferences/pnpm/rc
./freebsd/home/user/.config/pnpm/rc

./macos/Users/jrogers/Library/Application Support/Firefox/Profiles/escb03o9.default-release/user.js
./freebsd/home/user/.mozilla/firefox/escb03o9.default-release/user.js

./macos/Users/jrogers/Library/Application Support/Firefox/Profiles/escb03o9.default-release/chrome
./freebsd/home/user/.mozilla/firefox/escb03o9.default-release/chrome

