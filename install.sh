#!/usr/bin/env bash
#
# install.sh — bin/ のコマンドを PATH の通った場所へ配置する
#
# 既定は /usr/local/bin への symlink。symlink にするのは、このリポジトリで
# スクリプトを直せばそのまま反映され、コピーの取り残しが起きないため。
# 配布物として固定したい場合は --copy を使う。
#
# /usr/local/bin は root 所有（drwxr-xr-x）なので、通常 sudo が必要になる。
# このスクリプトは自分で sudo を呼ばない。書き込めなければ、sudo を付けた
# 再実行を案内して止まる（何に昇格が要るのかを隠さないため）。
#
# 冪等。既に同じ内容が入っていれば [ok] と表示して何もしない。
#
# 使い方:
#   ./install.sh                       # /usr/local/bin へ symlink（sudo が必要なら案内）
#   sudo ./install.sh                  # 実際に配置
#   ./install.sh --prefix ~/.local/bin # sudo 不要な場所へ入れる
#   ./install.sh --copy                # symlink ではなくコピーで配置
#   ./install.sh --uninstall           # このリポジトリ由来のものだけ取り外す
#   ./install.sh --dry-run             # 何をするかだけ表示
#
set -uo pipefail

SRC_DIR="$(cd "$(dirname "$0")" && pwd)/bin"
PREFIX="/usr/local/bin"
MODE="link"
UNINSTALL=0
DRY=0
FORCE=0
ORIG_ARGS="$*"   # 権限不足時の再実行案内で、渡された引数をそのまま見せるため

usage() { sed -n '3,22p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while [ "$#" -gt 0 ]; do
  case "$1" in
    --prefix)    shift; PREFIX="${1:-}" ;;
    --copy)      MODE="copy" ;;
    --uninstall) UNINSTALL=1 ;;
    --dry-run|-n) DRY=1 ;;
    --force|-f)  FORCE=1 ;;
    -h|--help)   usage 0 ;;
    *) echo "不明な引数: $1" >&2; usage 1 ;;
  esac
  shift
done

[ -d "$SRC_DIR" ] || { echo "エラー: $SRC_DIR がありません" >&2; exit 1; }

# 配置対象（bin/ 直下の実行可能ファイル）
cmds=()
for f in "$SRC_DIR"/*; do
  [ -f "$f" ] || continue
  [ -x "$f" ] || { echo "  [skip]    $(basename "$f")（実行ビットなし。chmod +x が必要）"; continue; }
  cmds+=("$(basename "$f")")
done
if [ "${#cmds[@]}" -eq 0 ]; then
  echo "配置できるコマンドがありません（$SRC_DIR）"
  exit 0
fi

echo "==> ${SRC_DIR} → ${PREFIX}"
if [ "$UNINSTALL" -eq 1 ]; then
  echo "    モード: uninstall"
elif [ "$DRY" -eq 1 ]; then
  echo "    モード: dry-run（--dry-run を外すと実行）/ ${MODE}"
else
  echo "    モード: ${MODE}"
fi

# 書き込み可否の事前チェック（1 件ごとに失敗させず、最初にまとめて案内する）
if [ "$DRY" -eq 0 ]; then
  if [ ! -d "$PREFIX" ]; then
    mkdir -p "$PREFIX" 2>/dev/null || {
      echo "エラー: ${PREFIX} を作成できません。sudo ./install.sh か --prefix を使ってください" >&2
      exit 1
    }
  fi
  if [ ! -w "$PREFIX" ]; then
    echo "エラー: ${PREFIX} へ書き込めません（root 所有）。次のどちらかで実行してください:" >&2
    if [ -n "$ORIG_ARGS" ]; then
      echo "  sudo $0 $ORIG_ARGS" >&2
    else
      echo "  sudo $0" >&2
    fi
    echo "  $0 --prefix \"\$HOME/.local/bin\"" >&2
    exit 1
  fi
fi

# このリポジトリ由来かを判定する（uninstall / 上書きの安全確認に使う）
is_ours() {
  local dest="$1" name="$2"
  if [ -L "$dest" ]; then
    [ "$(readlink "$dest")" = "$SRC_DIR/$name" ] && return 0
    return 1
  fi
  [ -f "$dest" ] && cmp -s "$dest" "$SRC_DIR/$name" && return 0
  return 1
}

done_n=0
skipped=0

for name in "${cmds[@]}"; do
  dest="$PREFIX/$name"

  if [ "$UNINSTALL" -eq 1 ]; then
    if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
      echo "  [none]    ${name}"
      continue
    fi
    if ! is_ours "$dest" "$name" && [ "$FORCE" -eq 0 ]; then
      echo "  [keep]    ${name}（このリポジトリ由来ではないため残す。消すなら --force）"
      skipped=$((skipped + 1))
      continue
    fi
    if [ "$DRY" -eq 1 ]; then echo "  [remove]  ${name}"; done_n=$((done_n + 1)); continue; fi
    if rm -f "$dest"; then
      echo "  [remove]  $name"
      done_n=$((done_n + 1))
    else
      echo "  [fail]    ${name}（削除できません）" >&2
      skipped=$((skipped + 1))
    fi
    continue
  fi

  # 既に同じ状態なら何もしない（冪等）
  if [ "$MODE" = "link" ] && [ -L "$dest" ] && [ "$(readlink "$dest")" = "$SRC_DIR/$name" ]; then
    echo "  [ok]      ${name}（既に配置済み）"
    continue
  fi
  if [ "$MODE" = "copy" ] && [ -f "$dest" ] && [ ! -L "$dest" ] && cmp -s "$dest" "$SRC_DIR/$name"; then
    echo "  [ok]      ${name}（既に配置済み）"
    continue
  fi

  # 別物が既にある場合は勝手に壊さない
  if { [ -e "$dest" ] || [ -L "$dest" ]; } && ! is_ours "$dest" "$name" && [ "$FORCE" -eq 0 ]; then
    echo "  [skip]    ${name}（${dest} に別のファイルがあります。上書きするなら --force）"
    skipped=$((skipped + 1))
    continue
  fi

  if [ "$DRY" -eq 1 ]; then
    echo "  [${MODE}]    ${name}"
    done_n=$((done_n + 1))
    continue
  fi

  rm -f "$dest"
  if [ "$MODE" = "link" ]; then
    ln -s "$SRC_DIR/$name" "$dest" || { echo "  [fail]    $name" >&2; skipped=$((skipped + 1)); continue; }
  else
    if ! cp "$SRC_DIR/$name" "$dest"; then
      echo "  [fail]    $name" >&2
      skipped=$((skipped + 1))
      continue
    fi
    chmod 755 "$dest"
  fi
  echo "  [${MODE}]    $name"
  done_n=$((done_n + 1))
done

echo
echo "対象 ${#cmds[@]} 件 / 実行 ${done_n} 件 / 見送り ${skipped} 件"

# PATH の確認（配置したのに使えない、を防ぐ）
if [ "$UNINSTALL" -eq 0 ]; then
  case ":$PATH:" in
    *":$PREFIX:"*) ;;
    *)
      echo
      echo "注意: ${PREFIX} が PATH に含まれていません。シェルの設定に次を足してください:"
      echo "  export PATH=\"${PREFIX}:\$PATH\""
      ;;
  esac
fi
