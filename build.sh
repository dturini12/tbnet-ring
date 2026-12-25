#!/bin/bash
# SPDX-License-Identifier: GPL-2.0
# build.sh SOURCE_DIR: thunderbolt_net with a 1,024-frame receive ring, built for one kernel into build/.
#   SOURCE_DIR  drivers/net/thunderbolt from the source of the kernel you run (main.c, trace.c, trace.h); it is only read
#   KDIR=DIR    the kernel's build files (default: /lib/modules/$(uname -r)/build)
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
SRC=${1:?usage: build.sh SOURCE_DIR (drivers/net/thunderbolt of your kernel)}
KDIR=${KDIR:-/lib/modules/$(uname -r)/build}
[ -e "$KDIR/Makefile" ] || { echo "no kernel headers at $KDIR" >&2; exit 1; }
for f in main.c trace.c trace.h; do [ -f "$SRC/$f" ] || { echo "$SRC/$f is missing" >&2; exit 1; }; done
[ ! "$SRC" -ef build ] || { echo "SOURCE_DIR cannot be build/" >&2; exit 1; }
T=$(mktemp -d "$PWD/build.XXXXXX"); trap 'rm -rf "$T"' EXIT   # build/ is replaced only by a finished build
cp "$SRC"/{main.c,trace.c,trace.h} "$T"/
patch -s -d "$T" -p4 < tbnet-ring1024.patch
cat > "$T/Makefile" <<'M'
# SPDX-License-Identifier: GPL-2.0
obj-m := thunderbolt_net.o
thunderbolt_net-objs := main.o trace.o
CFLAGS_trace.o := -I$(src)
ccflags-y += -I$(src)
M
make -C "$KDIR" M="$T" modules
[ -f "$T/thunderbolt_net.ko" ] || { echo "no module was built" >&2; exit 1; }
[ ! -e build ] || mv build "$T.old"
mv "$T" build; chmod 755 build; rm -rf "$T.old"
echo "built build/thunderbolt_net.ko for $(modinfo -F vermagic build/thunderbolt_net.ko | cut -d' ' -f1), srcversion $(modinfo -F srcversion build/thunderbolt_net.ko)"
