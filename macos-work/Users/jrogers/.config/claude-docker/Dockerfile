FROM node:22-bookworm

ARG HOST_HOME
ARG REFRESH

RUN echo "refresh ${REFRESH:-none}" \
 && mkdir -p /etc/apt/keyrings \
 && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list \
 && curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian bookworm stable" > /etc/apt/sources.list.d/docker.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      gh socat gnupg tzdata locales sudo procps iptables jq ripgrep less nano bash-completion clangd \
      docker-ce-cli docker-buildx-plugin docker-compose-plugin \
      aspell dos2unix htop mtr-tiny nmap p7zip-full parallel psmisc wget grc \
 && rm -rf /var/lib/apt/lists/* \
 && sed -i -E 's/^# *(en_(AU|GB|US)\.UTF-8 UTF-8)/\1/' /etc/locale.gen \
 && locale-gen \
 && dpkg-divert --local --rename --divert /usr/bin/ssh.real --add /usr/bin/ssh \
 && ln -s /usr/local/bin/ssh /usr/bin/ssh \
 && echo 'node ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/node \
 && npm install -g npm@11 --before="$(date -d '3 days ago' +%F)" \
 && npm config set --global ignore-scripts=true min-release-age=3 \
 && npm install -g chrome-devtools-mcp@latest typescript typescript-language-server pyright \
 && chrome-devtools-mcp --version && tsc --version && pyright --version && typescript-language-server --version

RUN mkdir /opt/playwright-mcp \
 && cd /opt/playwright-mcp \
 && echo '{"private": true, "dependencies": {"@playwright/mcp": "latest"}, "overrides": {"playwright": "npm:patchright@latest", "playwright-core": "npm:patchright-core@latest"}}' > package.json \
 && npm install --ignore-scripts --no-audit --no-fund \
 && node node_modules/@playwright/mcp/cli.js --version

RUN curl -fsSL https://claude.ai/install.sh -o /tmp/claude-install.sh \
 && HOME=/tmp/claude-install bash /tmp/claude-install.sh \
 && install -m 755 "$(readlink -f /tmp/claude-install/.local/bin/claude)" /usr/local/bin/claude \
 && rm -rf /tmp/claude-install /tmp/claude-install.sh

RUN usermod -d "$HOST_HOME" node \
 && install -d -o node -g node -m 700 /run/user/1000 \
 && mkdir -p /opt/homebrew/bin \
 && ln -s /usr/bin/gpg /opt/homebrew/bin/gpg \
 && ln -sfn "$HOST_HOME/dotfiles/macos/usr/local/etc/nanorc" /usr/local/etc/nanorc \
 && mkdir -p /etc/claude-code \
 && ln -sfn "$HOST_HOME/.config/claude-docker/CLAUDE.md" /etc/claude-code/CLAUDE.md

COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /usr/local/bin/
COPY bin/ /usr/local/bin/
RUN cd /usr/local/bin \
 && for n in xdg-open open pbcopy pbpaste xclip xsel wl-copy wl-paste; do ln -sf claude-docker-host "$n"; done

ENV BROWSER=xdg-open CLAUDE_DOCKER=1 DISABLE_AUTOUPDATER=1 DISPLAY=:0 XDG_RUNTIME_DIR=/run/user/1000 \
    DOCKER_HOST=unix:///var/run/docker.sock \
    SSH_AUTH_SOCK=/run/user/1000/ssh-agent.sock GNUPGHOME=/home/node/.gnupg-bridge \
    NPM_CONFIG_PREFIX=/home/node/.npm-global PYTHONUSERBASE=/home/node/.local \
    GOPATH=/home/node/go CARGO_HOME=/home/node/.cargo RUSTUP_HOME=/home/node/.rustup \
    TMPDIR=/var/tmp CLAUDE_CODE_TMPDIR=/tmp \
    UV_CACHE_DIR=/home/node/.cache/uv UV_PYTHON_INSTALL_DIR=/home/node/.local/share/uv/python \
    UV_PYTHON_BIN_DIR=/home/node/.local/bin UV_TOOL_DIR=/home/node/.local/share/uv/tools \
    UV_TOOL_BIN_DIR=/home/node/.local/bin UV_LINK_MODE=copy \
    PATH=/home/node/.npm-global/bin:/home/node/.local/bin:/home/node/go/bin:/home/node/.cargo/bin:$PATH
CMD ["/usr/local/bin/claude-docker-init"]
