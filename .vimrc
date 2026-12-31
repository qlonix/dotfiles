" リンク先の共通設定とプラグイン設定を読み込み、最後にマシン固有の設定を適用する。
let s:dir = fnamemodify(resolve(expand('<sfile>:p')), ':h')
for s:file in [s:dir . '/vim/common.vim', s:dir . '/vim/plugins.vim', expand('~/.vimrc.local')]
  if filereadable(s:file)
    execute 'source ' . fnameescape(s:file)
  endif
endfor
