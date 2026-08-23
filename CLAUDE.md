# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

個人用のシェルコマンド置き場。`bin/` 直下の実行可能ファイルを `install.sh` で PATH 上へ配置する。
使い方とオプションは README.md にある（重複させないこと）。

## 検証コマンド

テストフレームワークはない。変更したら次を通す。

```bash
bash -n bin/<コマンド名>            # 構文チェック
shellcheck bin/<コマンド名>          # README のコマンド追加手順で必須
./install.sh --dry-run              # 配置対象に入るかの確認（実行ビット漏れがここで出る）
bin/<コマンド名> --help             # ヘッダーコメントの切り出しが崩れていないか
```

`cleanup-merged-branches` の実挙動は、任意のリポジトリを `-C` で指すと安全に試せる
（既定が dry-run なので `--apply` を付けない限り何も壊れない）。

## 構造上の要点

- **`--help` はヘッダーコメントを `sed` で切り出している。** 各スクリプトの `usage()` が
  `sed -n '<開始>,<終了>p' "$0"` で自分自身の行番号を指す（`install.sh` は `3,22p`、
  `bin/cleanup-merged-branches` は `3,37p`）。**ヘッダーの行数が変わったら sed の範囲も直す。**
  忘れると `set -uo pipefail` などが `--help` に混ざる（実際に一度やらかしている: a948405）。
- **配置は既定で symlink。** リポジトリを編集すればインストール済みコマンドへ即反映される。
  `--copy` を選んだときだけコピー。`is_ours()` が symlink 先 or `cmp` の一致でこのリポジトリ由来を
  判定し、それ以外は uninstall でも上書きでも触らない（`--force` が要る）。
- **git 上の実行ビットが配置条件。** `100644` のファイルは `install.sh` が `[skip]` する。
  新規コマンドは `git update-index --chmod=+x bin/<名前>` で `100755` にする。
- **破壊的操作は既定 dry-run、明示フラグでのみ実行する。** `cleanup-merged-branches` の
  `--apply`、`install.sh` の `--force`。新しいコマンドもこの流儀に合わせる。
- **`install.sh` は自分で `sudo` を呼ばない。** 書き込めなければ、渡された引数込みの再実行コマンドを
  表示して止まる（何に昇格が必要かを隠さないため）。この方針は変えない。

## シェルの制約

macOS 標準の bash 3.2 で動くこと。`mapfile` / 連想配列 / `${var,,}` は使えない。
配列は `arr+=()` と `"${arr[@]}"`、行の読み込みは `while IFS= read -r ... done < <(...)` で書く。

日本語が直後に続く変数展開は必ず `${var}` と括る。`$var（…` は bash 3.2 が変数名の一部と
解釈して壊れる。既存コードが `${branch}（…` のように書いているのはこのため。

## 言語

コメント・メッセージ・ドキュメントはすべて日本語。エラーメッセージは「何が起きたか」に加えて
「どうすればよいか」（`sudo` を付ける / `--force` を付ける / `--base` で指定する）まで書く。
