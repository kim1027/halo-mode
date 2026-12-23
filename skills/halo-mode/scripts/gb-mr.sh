#!/usr/bin/env bash
# gb-mr 指令的 glab 入口：装了私钥就用共享 token，没装就用本机 glab 自己的登录。
#
#   gb-mr.sh setup <私钥文件>           使用者：保存私钥，没有 glab 时自动安装（每台机器一次）
#   gb-mr.sh seal <host> [--new-key]    管理员：在仓库里加密 GitLab 地址和 token，首次会生成密钥对
#   gb-mr.sh mr ... / api ...           agent：执行 playbooks/gb-mr.md 里的命令
#
# 仓库里只有公钥 gb-mr.pub 与密文 gb-mr.enc；私钥在 skill 目录之外，由管理员私下分发。
# 仓库是公开的，所以 GitLab 地址也在密文里，不以明文出现在任何文件中。
# 本地存私钥而不是解密后的 token：硬盘上没有明文 token，换 token 时使用者只需更新 skill。
# token 只经环境变量传给这一次 glab，不改用户自己的 glab 登录。
#
# 注意：这里的主机与子命令限制只防 agent 误用。持有私钥的人能自己解出 token，
# 真正的权限边界是 token 本身能访问哪些项目。
set -euo pipefail

# 变量后面紧跟中文或全角标点时必须写 ${VAR}：macOS 自带的 bash 3.2 会把它们当成变量名的一部分。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PUBLIC_KEY="$SCRIPT_DIR/gb-mr.pub"
SEALED="$SCRIPT_DIR/gb-mr.enc"
PRIVATE_KEY="${HALO_GB_MR_KEY_FILE:-$HOME/.config/halo-mode/gb-mr.pem}"
# 加解密两端必须一致；显式写 sha256，不依赖 OpenSSL 与 LibreSSL 各自的默认值。
OAEP=(-pkeyopt rsa_padding_mode:oaep -pkeyopt rsa_oaep_md:sha256)

die() { echo "gb-mr: $1" >&2; exit 2; }

# 用指定私钥解密，输出两行：GitLab 域名、token。
unseal() { openssl base64 -d -A -in "$SEALED" | openssl pkeyutl -decrypt -inkey "$1" "${OAEP[@]}" 2>/dev/null; }

# 没有 glab 就用 Homebrew 装。输出全部走 stderr：调用方会解析 glab 的 stdout（JSON）。
ensure_glab() {
  # agent 启动的 shell 不一定加载用户的 profile，brew 与它装的 glab 可能不在 PATH 里。
  # 追加在末尾，不改变用户已有命令的优先级。
  local dir
  for dir in ${HALO_BREW_DIRS:-/opt/homebrew/bin /usr/local/bin /home/linuxbrew/.linuxbrew/bin}; do
    [ -x "$dir/brew" ] && PATH="$PATH:$dir"
  done
  command -v glab >/dev/null && return
  command -v brew >/dev/null || die "没有 glab，也没有 Homebrew 可以自动安装。请先手动安装 glab：https://gitlab.com/gitlab-org/cli#installation"
  echo "gb-mr: 没有 glab，正在用 Homebrew 安装……" >&2
  # 跳过 brew 自身的更新：它可能要几分钟，会超过 agent 单条命令的时限。
  HOMEBREW_NO_AUTO_UPDATE=1 brew install glab >&2 </dev/null || die "glab 自动安装失败，请手动执行 brew install glab 后重试"
  hash -r
  command -v glab >/dev/null || die "glab 已安装但找不到，请重开终端后重试"
}

setup() {
  [ -f "${1:-}" ] || die "用法：gb-mr.sh setup <私钥文件>"
  [ -s "$SEALED" ] || die "skill 里没有 gb-mr.enc，请先更新 skill"
  unseal "$1" >/dev/null || die "这个私钥解不开 gb-mr.enc，请向管理员确认私钥与 skill 都是最新的"
  mkdir -p "$(dirname "$PRIVATE_KEY")"
  (umask 077; cat "$1" >"$PRIVATE_KEY.tmp")
  mv -f "$PRIVATE_KEY.tmp" "$PRIVATE_KEY"
  echo "私钥已保存到 ${PRIVATE_KEY}，可以删除原文件 $1"
  ensure_glab
  echo "glab 已就绪"
}

seal() {
  local host="${1:-}" token payload
  [[ "$host" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*(:[0-9]+)?$ ]] || die "用法：gb-mr.sh seal <GitLab 域名，不带 https://> [--new-key]"
  # 先关回显再出提示：用 read -s 时，提示出现到回显关闭之间粘贴的内容会显示出来。
  trap 'stty echo </dev/tty' EXIT
  stty -echo </dev/tty
  printf '粘贴要加密的 token（不会显示）: '
  read -r token </dev/tty
  echo
  [ -n "$token" ] || die "token 为空，未做任何改动"
  payload="$host"$'\n'"$token"

  if [ "${2:-}" = "--new-key" ] || [ ! -f "$PUBLIC_KEY" ]; then
    mkdir -p "$(dirname "$PRIVATE_KEY")"
    (umask 077; openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$PRIVATE_KEY.tmp" 2>/dev/null)
    mv -f "$PRIVATE_KEY.tmp" "$PRIVATE_KEY"
    openssl pkey -in "$PRIVATE_KEY" -pubout -out "$PUBLIC_KEY"
    echo "已生成新密钥对，私钥：${PRIVATE_KEY}（私下分发，不要提交）"
  fi

  printf '%s' "$payload" | openssl pkeyutl -encrypt -pubin -inkey "$PUBLIC_KEY" "${OAEP[@]}" | openssl base64 -A >"$SEALED.tmp"
  mv -f "$SEALED.tmp" "$SEALED"
  echo "已写入 $SEALED"
  if [ ! -f "$PRIVATE_KEY" ]; then
    echo "本机没有私钥，跳过解密校验"
    return
  fi
  [ "$(unseal "$PRIVATE_KEY")" = "$payload" ] || die "校验失败：本机私钥解不开刚写入的密文"
  echo "解密校验通过"
}

case "${1:-}" in
  setup) setup "${2:-}"; exit 0 ;;
  seal) seal "${2:-}" "${3:-}"; exit 0 ;;
esac

ensure_glab
[ -f "$PRIVATE_KEY" ] || exec glab "$@"

payload="$(unseal "$PRIVATE_KEY")" || die "私钥解不开 gb-mr.enc：请更新 skill，仍失败就向管理员要新私钥后重跑 setup"
HOST="${payload%%$'\n'*}"
TOKEN="${payload#*$'\n'}"

case "${1:-} ${2:-}" in
  "mr view" | "mr approve" | "mr merge") ;;
  "api projects/"*"/approvals")
    # glab api 带 -F / -f / -X 就会变成写请求，所以参数形状固定为只读查询这一种。
    [ "$#" -eq 4 ] && [ "$3" = "--hostname" ] || die "approvals 只支持只读查询：api <path> --hostname <host>"
    ;;
  *) die "共享 token 只用于 mr view / mr approve / mr merge / 查询 approvals" ;;
esac

# token 会发给 glab 连接的任意主机，所以 --hostname 与带 URL 的参数都必须指向 HOST。
# URL 按开头匹配：只看「包含」会放过 https://evil.example/x://HOST/ 这种写法。
prev=""
for arg in "$@"; do
  if [ "$prev" = "--hostname" ] && [ "$arg" != "$HOST" ]; then
    die "共享 token 只能用于 $HOST"
  fi
  prev="$arg"
  case "$arg" in
    "https://$HOST/"* | "--repo=https://$HOST/"*) ;;
    *://* | *@*:*) die "共享 token 只能用于 $HOST" ;;
  esac
done

GITLAB_HOST="$HOST" GITLAB_TOKEN="$TOKEN" exec glab "$@"
