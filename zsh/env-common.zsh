## PATH
PATH=$HOME/bin:$PATH
export PATH

## EDITOR
if command -v vim >/dev/null 2>&1; then
	EDITOR=vim
elif [ -x /usr/local/bin/vim ]; then
	EDITOR=/usr/local/bin/vim
else
	EDITOR=vi
fi
export EDITOR

## LANG
export LANG=ja_JP.UTF-8

## LISTMAX
export LISTMAX=0

## rustup
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"

## ~/.local/bin
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) PATH="$HOME/.local/bin:$PATH" ;;
esac
export PATH
