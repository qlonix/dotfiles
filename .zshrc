# 共通設定、OS 別設定の順に読み込み、最後に .local でマシン固有の設定を上書きする。
_dotfiles_dir="${${(%):-%x}:A:h}"
case "$(uname -s)" in
    Darwin) _dotfiles_os=darwin ;;
    Linux) _dotfiles_os=linux ;;
    FreeBSD) _dotfiles_os=freebsd ;;
    *) _dotfiles_os= ;;
esac

# Oh My Zsh があるマシンではそちらを使う。無いマシンでは下の手書き設定。
if [ -d "$HOME/.oh-my-zsh" ]; then
    export ZSH="$HOME/.oh-my-zsh"
    ZSH_THEME="agnoster"
    plugins=(git)
    source "$ZSH/oh-my-zsh.sh"
else
    if [[ -f "$_dotfiles_dir/zsh/rc-common.zsh" ]]; then
        source "$_dotfiles_dir/zsh/rc-common.zsh"
    fi
    if [[ -n "$_dotfiles_os" && -f "$_dotfiles_dir/zsh/rc-$_dotfiles_os.zsh" ]]; then
        source "$_dotfiles_dir/zsh/rc-$_dotfiles_os.zsh"
    fi
fi

if [[ -f "$HOME/.zshrc.local" ]]; then
    source "$HOME/.zshrc.local"
fi
unset _dotfiles_dir _dotfiles_os
