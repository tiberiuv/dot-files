#!/bin/bash
# Checks a built workspace image before CI moves `latest` onto it:
#
#   docker run --rm -v "$PWD/install_scripts/debian:/t:ro" dot-files-workspace bash /t/smoke-test.sh
#
# A missing apt package already fails the build (APT_STRICT); this covers what
# installing cleanly does not prove -- the user, sudo, the locale, and that
# the toolchain actually runs.
set -u

failed=0
check() {
    if "$@" >/dev/null 2>&1; then
        echo "ok   $*"
    else
        echo "FAIL $*"
        failed=1
    fi
}

check test "$(id -un):$(id -u)" = coder:1000
check sudo -n true

# The k8s-kata Coder template's entrypoint and startup scripts.
for cmd in blkid mount mountpoint runuser jq; do
    check command -v "$cmd"
done
check docker --version
check docker buildx version
check docker compose version
check bash -c "locale -a | grep -qiE '^en_US\.utf-?8$'"

for cmd in git zsh mosh-server tmux less ssh ip ss rsync column lsb_release pstree lsof strace file xxd zip bc curl unzip clang lld pkg-config make python3 mysql fc-list ping mtr traceroute tcpdump nmap; do
    check command -v "$cmd"
done

check bash -c 'printf "int main(void){return 0;}" | clang -x c - -o /tmp/smoke && /tmp/smoke'
check python3 -m venv /tmp/smoke-venv
check ping -c 1 -W 2 127.0.0.1
check mtr -r -c 1 127.0.0.1
# Starting, not just being on PATH: it refuses without a UTF-8 locale. The
# timeout makes the detached server exit, as no client ever connects.
check tmux -L smoke new-session -d true
check bash -c 'MOSH_SERVER_NETWORK_TMOUT=1 LANG=en_US.UTF-8 mosh-server new -i 127.0.0.1 | grep -q "^MOSH CONNECT"'

exit "$failed"
