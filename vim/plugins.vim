if filereadable(expand('~/.vim/bundle/Vundle.vim/autoload/vundle.vim'))
  " vundle
  " ------
  set nocompatible               " be iMproved
  filetype off                   " required!

  set rtp+=~/.vim/bundle/Vundle.vim
  call vundle#begin()

  " let Vundle manage Vundle
  " required!
  Bundle 'gmarik/vundle'

  " My Bundles here:
  "
  " original repos on github
  Bundle 'tpope/vim-fugitive'
  Bundle 'Lokaltog/vim-easymotion'
  Bundle 'rstacruz/sparkup', {'rtp': 'vim/'}
  Bundle 'tpope/vim-rails.git'
  Bundle 'tpope/vim-surround'
  " vim-scripts repos
  Bundle 'L9'
  Bundle 'FuzzyFinder'
  " non github repos
  Bundle 'git://git.wincent.com/command-t.git'
  Bundle 'Shougo/neocomplcache'
  Bundle 'altercation/vim-colors-solarized'
  Bundle 'motemen/hatena-vim'
  " ...

  call vundle#end()
  filetype plugin indent on     " required!

  "
  " Brief help
  " :BundleList          - list configured bundles
  " :BundleInstall(!)    - install(update) bundles
  " :BundleSearch(!) foo - search(or refresh cache first) for foo
  " :BundleClean(!)      - confirm(or auto-approve) removal of unused bundles
  "
  " see :h vundle for more details or wiki for FAQ
  " NOTE: comments after Bundle command are not allowed..

  " NeoComplCache
  " -------------
  let g:neocomplcache_enable_at_startup = 1
endif
