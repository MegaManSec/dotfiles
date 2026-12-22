Dotfiles for macOS and FreeBSD.

Run ./sync-macos.sh as your user to apply the macOS dotfiles. Use -n to preview changes. The work overlay takes precedence over matching files in macos/.

Sync copies macos/Users/jrogers into your home folder, whatever your account is called. To use another folder in macos/Users, such as alice, run `mkdir -p ~/.config/dotfiles && echo alice > ~/.config/dotfiles/user` before syncing. Sync then reads Users/alice and var/at/tabs/alice, in macos/ and in the work overlay.

Before wiping the old Mac
------------------------

- Back up ~/.ssh (including known_hosts), ~/.gitconfig.work and ~/.bash_profile.local if present, and your GPG keys outside this repository. See GPG signing below.
- Export Wi-Fi passwords with ./wifi-macos.sh export <file> outside the repository. Expect one admin prompt per network with a password.
- Run ./extras-macos.sh export-littlesnitch to refresh littlesnitch-settings.txt. The export contains preferences. Back up rules separately.

Set up the new Mac
------------------

1. Run xcode-select --install, clone https://github.com/MegaManSec/dotfiles.git, and cd into the checkout.
2. Restore ~/.ssh from backup. The installer generates any missing keys named id_ed25519-personal-github, id_ed25519-personal-random, or id_ed25519-work-github. Set private key permissions to 600.
3. On the work Mac, enable the work overlay and restore your work Git identity before the first sync. See Work Git below. To swap § and ` on a keyboard with a § key, run `mkdir -p ~/.config/dotfiles && touch ~/.config/dotfiles/swap-section-key` before syncing.
4. Give Terminal Full Disk Access in System Settings > Privacy & Security, then quit and reopen Terminal. Run these commands in order.

       ./sync-macos.sh
       ~/install.sh
       ./sync-macos.sh

   ~/install.sh uses Homebrew to install Magic Switch, dnscrypt-proxy, and the other packages in ~/Brewfile. It also reads ~/Brewfile.work if present. The second sync writes the dnscrypt-proxy configuration and then starts the service.
5. Install BetterDisplay, Claude, Claude Code, Codex, Firefox, Google Chrome, LibreOffice, Little Snitch, and Spotify from their websites. Run the first sync before opening Firefox so the profile starts with the saved toolbar layout, 70% zoom, and search engines. Reactivate BetterDisplay. On the work Mac, install Tailscale and sign in, then install Docker Desktop and open it once. Install nvm, Node, yarn, and pnpm as needed.
6. Open Little Snitch, approve its network extension, and enable Settings > Security > Allow access via Terminal. Run ./extras-macos.sh and follow its printed checklist.
7. Open Safari and the Homebrew-installed Magic Switch once to create their preference containers. Run ./sync-macos.sh again after connecting Tailscale on the work Mac. Log out and back in when prompted.
8. Restore Wi-Fi with ./wifi-macos.sh import <file>. Import and check any GPG keys you use. To push over SSH, run git remote set-url origin git@github.com:MegaManSec/dotfiles.git.

For CodeQL, run brew install --cask codeql. The codeql-scan-* functions are available in new shells.

Work Git
--------

On the work Mac, enable the overlay before running ./sync-macos.sh.

    mkdir -p ~/.config/dotfiles
    echo work > ~/.config/dotfiles/work

Restore ~/.gitconfig.work from backup before the first sync. If the file is missing, sync creates it from a template with placeholders. Later syncs preserve your edits.

Set your work email before making work commits. Replace YOUR_WORK_EMAIL with your address.

    git config -f "$HOME/.gitconfig.work" user.email YOUR_WORK_EMAIL

Work commits and tags are not signed. To sign them, import or generate your key (see GPG signing below), set user.signingkey in ~/.gitconfig.work, and set commit.gpgsign and tag.gpgsign to true there. MegaManSec repositories keep their own signing settings.

Work DNS
--------

The work sync sets Wi-Fi DNS to 127.0.0.1 once dnscrypt-proxy answers a public lookup. If Tailscale is missing or disconnected, sync can finish and apply the Tailscale setting on a later run. Once Tailscale is connected, sync verifies that dnscrypt-proxy can also resolve this Mac's MagicDNS name before turning off Use Tailscale DNS settings.

dnscrypt-proxy forwards tail5566.ts.net to Tailscale and resolves public names through its own upstreams. macOS gives VPNs priority in Network Service Order. To keep Tailscale DNS enabled while preferring local DNS for public names, a tailnet administrator can turn off Override DNS servers and use split DNS for private domains.

Check both paths with `dig hello.com` and `dig north-code.tail5566.ts.net`. Both should show 127.0.0.1 as the server.

GPG signing
-----------

Commit and tag signing is off. To turn it on, set commit.gpgsign and tag.gpgsign to true in ~/.gitconfig.megamansec, which covers MegaManSec repositories with key 3379787973CD418B and, outside the work Mac, every other repository too, including on FreeBSD. On the work Mac, other repositories take their flags and key from ~/.gitconfig.work. Keep key backups outside this repository.
- Export, on the old Mac into a directory <dir> outside this repository: gpg --export-secret-keys --armor > <dir>/gpg-secret-keys.asc, gpg --export-ownertrust > <dir>/gpg-ownertrust.txt, and cp -R ~/.gnupg/openpgp-revocs.d <dir>/.
- Import: gpg --import <dir>/gpg-secret-keys.asc, gpg --import-ownertrust <dir>/gpg-ownertrust.txt, and cp -R <dir>/openpgp-revocs.d ~/.gnupg/ && chmod 700 ~/.gnupg/openpgp-revocs.d.
- Check, with signing on: git init ~/signtest && git -C ~/signtest commit --allow-empty -m test, then git -C ~/signtest log --show-signature -1 must say Good signature with the key you expect, then rm -rf ~/signtest. On a Mac, tick Save in Keychain at the passphrase prompt. On a work Mac, check a MegaManSec repository too.
- FreeBSD: pkg install gnupg pinentry-curses, then import only the MegaManSec key: gpg --export-secret-keys --armor 3379787973CD418B > <dir>/megamansec-key.asc on the Mac, and gpg --import <dir>/megamansec-key.asc on FreeBSD.
- New work key on the work Mac: gpg --quick-generate-key "Joshua Rogers <work email>" ed25519 sign never, and put the ID from gpg --list-secret-keys --keyid-format long in ~/.gitconfig.work as signingkey. Then, with gh on the work account: gh auth refresh -s write:gpg_key, gpg --armor --export <ID> > <dir>/work-key.asc, and gh gpg-key add <dir>/work-key.asc --title "<this Mac>". Export your keys again afterwards.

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

