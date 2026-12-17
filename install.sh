#!/bin/bash
DOTFILES=~/.dotfiles

# OS guard: macOS vs generic Linux (Synology, etc.)
case "$(uname -s)" in
Darwin) IS_MACOS=1 ;;
*) IS_MACOS=0 ;;
esac

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

ok() { echo -e "  ${GREEN}✔${NC} $1"; }
fail() { echo -e "  ${RED}✘${NC} $1"; }

function dotlink() {
	if [ ! -e "$DOTFILES/$1" ]; then
		return 0
	fi
	if ln -sfn "$DOTFILES/$1" "$2" 2>/dev/null; then
		ok "link $2"
	else
		fail "link $2"
	fi
}

# Go-based CLI tools: keep a full working clone in $GO_TOOLS_SRC (so it can be
# hacked on / contributed to), then build+install from it. Binaries land in
# $GOPATH/bin = ~/.local/share/go/bin, already on PATH via zshrc.
# To rebuild after local changes: cd $GO_TOOLS_SRC/<tool> && go install .
GO_TOOLS_SRC="$HOME/src"
function go_clone_install() {
	local cmd="$1" repo="$2"
	local dest="$GO_TOOLS_SRC/$cmd"
	if [ ! -d "$dest" ]; then
		if ! GIT_TERMINAL_PROMPT=0 git clone --quiet "$repo" "$dest" 2>/dev/null; then
			fail "$cmd (clone $repo)"
			return
		fi
	fi
	if command -v "$cmd" >/dev/null 2>&1; then
		ok "$cmd (installed; src in $dest)"
	elif (cd "$dest" && go install .) >/dev/null 2>&1; then
		ok "$cmd ← built from $dest"
	else
		fail "$cmd (go install in $dest)"
	fi
}

function clone_if_missing() {
	local repo="$1" dest="$2" label="$3"
	if [ -d "$dest" ]; then
		ok "$label (already installed)"
	elif GIT_TERMINAL_PROMPT=0 git clone "$repo" "$dest" --quiet --depth 1 2>/dev/null; then
		ok "$label"
	else
		fail "$label"
	fi
}

echo "Symlinks:"
dotlink .env ~/.zshenv
dotlink zsh/zshrc ~/.zshrc
dotlink nvim/ ~/.config/nvim
dotlink tmux/tmux.conf ~/.tmux.conf
mkdir -p ~/.config/tmux
dotlink tmux/tmux-nerd-font-window-name.yml ~/.config/tmux/tmux-nerd-font-window-name.yml
mkdir -p ~/.tmux
dotlink tmux/pane-format.sh ~/.tmux/pane-format.sh
# herdr (replaced tmux as the multiplexer). Link config.toml only -
# ~/.config/herdr also holds runtime state (sockets, logs, session.json).
mkdir -p ~/.config/herdr
dotlink herdr/config.toml ~/.config/herdr/config.toml
dotlink alacritty/ ~/.config/alacritty
dotlink lf/ ~/.config/lf
dotlink sesh/ ~/.config/sesh
dotlink lsd/ ~/.config/lsd
dotlink .gitconfig ~/.gitconfig
dotlink .gitignore_system ~/.gitignore
dotlink .ideavimrc ~/.ideavimrc
# Linux/Synology: no chsh — ~/.profile execs zsh on interactive login
if [ "$IS_MACOS" = 0 ]; then
	dotlink zsh/profile ~/.profile
fi
# lazygit (macOS keeps config in ~/Library, Linux follows XDG)
if [ "$IS_MACOS" = 1 ]; then
	dotlink karabiner/ ~/.config/karabiner
	dotlink lazygit/config.yml ~/Library/Application\ Support/lazygit/config.yml
	dotlink lazygit/state.yml ~/Library/Application\ Support/lazygit/state.yml
else
	mkdir -p ~/.config/lazygit
	dotlink lazygit/config.yml ~/.config/lazygit/config.yml
	dotlink lazygit/state.yml ~/.config/lazygit/state.yml
fi
# claude
echo ""
echo "Claude:"
dotlink claude/skills ~/.claude/skills
dotlink claude/statusline-command.sh ~/.claude/statusline-command.sh
dotlink claude/CLAUDE.md ~/.claude/CLAUDE.md
dotlink claude/commands ~/.claude/commands
dotlink claude/agents ~/.claude/agents
dotlink claude/output-styles ~/.claude/output-styles
dotlink claude/hooks ~/.claude/hooks
dotlink claude/keybindings.json ~/.claude/keybindings.json

# pi
mkdir -p ~/.pi/agent
echo ""
echo "Pi:"
dotlink pi/agent/settings.json ~/.pi/agent/settings.json
dotlink pi/agent/extensions ~/.pi/agent/extensions
dotlink pi/agent/themes ~/.pi/agent/themes
dotlink pi/agent/agents ~/.pi/agent/agents
dotlink pi/agent/prompts ~/.pi/agent/prompts

echo ""
echo "CLI links:"
mkdir -p ~/.local/bin
if [ "$IS_MACOS" = 1 ]; then
	if ln -sf "/Applications/Sublime Text.app/Contents/SharedSupport/bin/subl" ~/.local/bin/subl 2>/dev/null; then
		ok "subl → ~/.local/bin/subl"
	else
		fail "subl → ~/.local/bin/subl"
	fi
fi

if command -v go >/dev/null 2>&1; then
	if make -C "$DOTFILES/cli" install >/dev/null 2>&1; then
		ok "jira-cli/wiki-cli → ~/.local/bin"
	else
		fail "jira-cli/wiki-cli → ~/.local/bin"
	fi
	if (cd "$DOTFILES/zsh/scripts/lan" && go build -o lan-bin .) >/dev/null 2>&1; then
		ok "lan-bin (zsh/scripts/lan)"
	else
		fail "lan-bin (zsh/scripts/lan)"
	fi
	if [ -d "$DOTFILES/ela/scripts" ]; then
		if (cd "$DOTFILES/ela/scripts" && go build -o ela .) >/dev/null 2>&1; then
			ok "ela (ela/scripts)"
		else
			fail "ela (ela/scripts)"
		fi
	fi
else
	fail "jira-cli/wiki-cli → ~/.local/bin (go not installed)"
	fail "lan-bin (go not installed)"
fi

if [ "$IS_MACOS" = 1 ]; then
	echo ""
	echo "macOS defaults:"
	if ./defaults_write.sh >/dev/null 2>&1; then
		ok "defaults_write.sh"
	else
		fail "defaults_write.sh"
	fi
fi

# Linux: no brew, so build Go-based tools from source (macOS gets them via Brewfile)
if [ "$IS_MACOS" = 0 ] && command -v go >/dev/null 2>&1; then
	echo ""
	echo "Go tools:"
	export GOPATH="${GOPATH:-$HOME/.local/share/go}"
	export PATH="$GOPATH/bin:$PATH"
	mkdir -p "$GO_TOOLS_SRC"
	go_clone_install fzf https://github.com/junegunn/fzf
	go_clone_install sesh https://github.com/joshmedeski/sesh
	go_clone_install lazygit https://github.com/jesseduffield/lazygit
	go_clone_install lf https://github.com/gokcehan/lf
fi

# Fonts: MesloLG Nerd Font (powerlevel10k glyphs, lsd/lf icons)
echo ""
echo "Fonts:"
if [ "$IS_MACOS" = 1 ]; then
	if ls ~/Library/Fonts/MesloLGLNerdFont-*.ttf >/dev/null 2>&1; then
		ok "MesloLG Nerd Font (already installed)"
	elif brew install --cask font-meslo-lg-nerd-font >/dev/null 2>&1; then
		ok "MesloLG Nerd Font"
	else
		fail "MesloLG Nerd Font (brew cask)"
	fi
else
	FONT_DIR="$HOME/.local/share/fonts/MesloLGNerdFont"
	if ls "$FONT_DIR"/MesloLGLNerdFont-*.ttf >/dev/null 2>&1; then
		ok "MesloLG Nerd Font (already installed)"
	else
		mkdir -p "$FONT_DIR"
		tmpzip="$(mktemp)"
		if curl -fsSL -o "$tmpzip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Meslo.zip &&
			unzip -oq "$tmpzip" '*.ttf' -d "$FONT_DIR"; then
			command -v fc-cache >/dev/null 2>&1 && fc-cache -f "$FONT_DIR" >/dev/null 2>&1
			ok "MesloLG Nerd Font → $FONT_DIR"
		else
			fail "MesloLG Nerd Font (download)"
		fi
		rm -f "$tmpzip"
	fi
fi

ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

echo ""
echo "Git hooks:"
if git -C "$DOTFILES" config core.hooksPath git-hooks; then
	ok "core.hooksPath → git-hooks"
else
	fail "core.hooksPath"
fi
chmod +x "$DOTFILES/git-hooks/pre-commit"

echo ""
echo "Git clones:"
clone_if_missing https://github.com/ohmyzsh/ohmyzsh.git \
	~/.oh-my-zsh "oh-my-zsh"
clone_if_missing https://github.com/jimeh/tmuxifier.git \
	~/.tmuxifier "tmuxifier"
clone_if_missing https://github.com/romkatv/powerlevel10k.git \
	"${ZSH_CUSTOM}/themes/powerlevel10k" "powerlevel10k"
clone_if_missing https://github.com/zsh-users/zsh-autosuggestions \
	"${ZSH_CUSTOM}/plugins/zsh-autosuggestions" "zsh-autosuggestions"
clone_if_missing https://github.com/Aloxaf/fzf-tab \
	"${ZSH_CUSTOM}/plugins/fzf-tab" "fzf-tab"
clone_if_missing https://github.com/zsh-users/zsh-syntax-highlighting \
	"${ZSH_CUSTOM}/plugins/zsh-syntax-highlighting" "zsh-syntax-highlighting"
clone_if_missing https://github.com/tmux-plugins/tpm \
	~/.tmux/plugins/tpm "tpm (tmux plugin manager)"
