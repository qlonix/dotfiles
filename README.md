# dotfiles
## 最初にやること

```sh
git clone https://github.com/qlonix/dotfiles ~/dotfiles
~/dotfiles/install.sh
```

`.tmux.conf` が `~/dotfiles/scripts/` を見に行くので、ここに clone して下さい。

`install.sh` は以下のことをやります。何度実行しても大丈夫です。

- `$HOME` に dotfiles のシンボリックリンクを張ります。もともとあったファイルなどは `~/.dotfiles-backup/<日時>/` に退避します。
- デスクトップ環境では Oh My Zsh を `~/.oh-my-zsh` に clone します。テーマは agnoster で、Powerline 対応フォントが必要です。ヘッドレス環境では `.zshrc` の手書き設定を使います。
- macOS では tmux の天気表示用に現在地を取得するアプリをビルドします。
- Linux のデスクトップ環境では `apt-get` があれば GeoClue のデモツールをインストールします。GeoClue の設定がサービス終了した Mozilla の初期設定のままなら、問い合わせ先を BeaconDB に変更します。どちらも `sudo` を使います。
- tmux が動いていれば設定を読み直します。

更新するときはこれでどうぞ。

```sh
cd ~/dotfiles && git pull && ./install.sh
```

`scripts/tmux_known_place.py` で作る `~/.config/tmux_daemon/known_places.json` はマシンごとのプライベートな位置情報なので、リポジトリには入れていません。

## 設定ファイルの構成

`$HOME` にリンクした `.zshenv`、`.zshrc`、`.vimrc` は、リンク先の `zsh/`、`vim/` から設定を読み込みます。`.tmux.conf` は共通設定を持ち、`~/dotfiles/tmux/` からクリップボード設定を読み込みます。
OS 別のファイル名には `uname -s` の結果を小文字にした名前（`linux`、`darwin`、`freebsd`）を使います。

マシン固有の設定はリポジトリに入れず、`~/.zshrc.local`、`~/.zshenv.local`、`~/.vimrc.local` に書いて下さい。それぞれの最後に読み込まれます。

## はじめに
おおつねさんに怒られたので dotfiles のバックアップがてらここに公開します。

## おねがい
「ここがダサい」とかあれば [@qlo](https://x.com/qlo) とかで教えて下さい。

## ありがとう
この dotfiles のほとんどは Web 上で公開されている情報のコピペでできています。
