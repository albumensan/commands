# commands

個人用のコマンド置き場。`bin/` 直下の実行可能ファイルを、`install.sh` で PATH の通った
場所（既定 `/usr/local/bin`）へ配置して使う。

## インストール

```bash
git clone git@github.com:albumensan/commands.git
cd commands
./install.sh --dry-run      # 何が入るか確認
sudo ./install.sh           # /usr/local/bin へ symlink（root 所有なので sudo が必要）
```

sudo を使いたくない場合は、PATH の通った自分のディレクトリへ入れる。

```bash
./install.sh --prefix "$HOME/.local/bin"
```

既定は **symlink**。このリポジトリで直せばそのまま反映される。固定したコピーが欲しいときは
`--copy`。取り外しは `./install.sh --uninstall`（このリポジトリ由来のものだけ消す）。
冪等なので、コマンドを足したら再実行すればよい。

| オプション | 意味 |
| --- | --- |
| `--prefix <dir>` | 配置先（既定 `/usr/local/bin`） |
| `--copy` | symlink ではなくコピーで配置 |
| `--uninstall` | 取り外す（別物は残す。消すなら `--force`） |
| `--dry-run` / `-n` | 何をするかだけ表示 |
| `--force` / `-f` | 配置先の別ファイルを上書きする |

## コマンド

### cleanup-merged-branches

マージ済みのリモートブランチを掃除する。**既定は dry-run** で、`--apply` を付けたときだけ削除する。

```bash
cleanup-merged-branches                    # 削除候補の表示のみ
cleanup-merged-branches --dry-run          # 同上（明示指定。-n も可）
cleanup-merged-branches --apply            # リモートから削除
cleanup-merged-branches --apply --local    # ローカル追跡ブランチも削除
cleanup-merged-branches -C ../other-repo   # 別リポジトリを対象に
cleanup-merged-branches --stale --days 90  # 未マージで放置されたものを列挙
```

- **dry-run は一切の書き換えをしない。** fetch にも `--prune` を付けない。`--prune` が消すのは
  ローカルの remote-tracking ref（`refs/remotes/origin/*`）だけだが、リモート側で既に消えている
  ブランチが `git branch -r` から一斉に消えるため、リモートを削除したように見えてしまう。
  `--prune` は `--apply` のときだけ実行する。
- 既定ブランチは `origin/HEAD` → `git remote show origin` の順で解決する（`main` / `master`
  混在に対応）。`--base <branch>` で明示もできる。
- 保護するのは、既定ブランチ・`main` / `master` / `develop` ・`release-*` / `hotfix-*`、
  そして**ローカルの worktree がチェックアウト中のブランチ**。`--protect '<glob>'` で追加できる。
- マージ判定は到達可能性（ancestry）なので、**squash / rebase でマージされたブランチは
  検出できない**。推測せずに残し、`--stale` で「未マージのまま放置されているもの」として
  候補だけ挙げる。

## コマンドを足すとき

1. `bin/<コマンド名>` に置く（拡張子なし。それがそのままコマンド名になる）
2. `chmod +x bin/<コマンド名>`（実行ビットが無いと `install.sh` が skip する）
3. `shellcheck bin/<コマンド名>` を通す
4. `./install.sh` を再実行（symlink なら 2 回目以降は `[ok]` だけ）

macOS 標準の bash は 3.2 なので、`mapfile` / 連想配列 / `${var,,}` は使えない。
日本語が直後に続く変数展開は `${var}` と括る（`$var（…` は bash 3.2 で変数名の解釈が壊れる）。
