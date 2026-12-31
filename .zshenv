# 共通設定、OS 別設定の順に読み込み、最後に .local でマシン固有の設定を上書きする。
_dotfiles_dir="${${(%):-%x}:A:h}"
case "$(uname -s)" in
    Darwin) _dotfiles_os=darwin ;;
    Linux) _dotfiles_os=linux ;;
    FreeBSD) _dotfiles_os=freebsd ;;
    *) _dotfiles_os= ;;
esac

if [[ -f "$_dotfiles_dir/zsh/env-common.zsh" ]]; then
    source "$_dotfiles_dir/zsh/env-common.zsh"
fi
if [[ -n "$_dotfiles_os" && -f "$_dotfiles_dir/zsh/env-$_dotfiles_os.zsh" ]]; then
    source "$_dotfiles_dir/zsh/env-$_dotfiles_os.zsh"
fi

if [[ -f "$HOME/.zshenv.local" ]]; then
    source "$HOME/.zshenv.local"
fi
unset _dotfiles_dir _dotfiles_os
