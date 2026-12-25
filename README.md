# tbnet-ring

A one-line change to Linux's `thunderbolt_net` driver: rings of 1,024 frames, not 256. On our two boxes the counted
frame loss went to 0 with the USB4 links between them running fast in both directions. The line sets the receive ring,
which is the one we were after, and the send ring too.

This is optional and unofficial. You build a kernel module yourself and rebuild it after every kernel update.

## Do you need it?

Only if your link is fast and loses frames. On our pair nothing was lost at 16 Gb/s a cable in both directions; loss
appeared somewhere above that. Our boxes only got that far with AMD's USB4 host-to-host setting on: in a separate test,
one cable carried about 11.5 Gb/s without it.

To check, start a server on box A and count there:

```bash
iperf3 -s -D
./loss.sh thunderbolt0 sleep 15
```

and at the same moment, on box B, send both ways (`A` is box A's address on that cable):

```bash
./loss.sh thunderbolt0 iperf3 -c A -t 10 --bidir
```

Both must show many Gb/s received; if one shows almost none, the traffic took another way and the count says nothing.
With two cables, load both at once; the second needs its own server on another port (`iperf3 -s -D -p 5202`, and `-p
5202` on box B).

If the error frames stay at or near 0, you have nothing to fix here.

## What we measured

Two Minisforum MS-S1 MAX (Ryzen AI Max+ 395), two direct USB4 cables, Linux 7.2.7, MTU 1500, December 2026. Both cables
busy in both directions, no speed limit, 6 seconds a run:

| | 256 frames (stock) | 1,024 frames |
|---|---:|---:|
| Error frames per million packets | 582–975 | 0 |
| Mean speed, each cable and direction | 18.3 Gb/s | 22.7 Gb/s |
| TCP segments resent in a run | 4,400–9,000 | 0–306 |
| Round trip, 64 B / 20 KB / 61 KB | about 15 / 33 / 66 µs | 14.7 / 33 / 66 µs |

The last column is from seven runs, one of them limited to 22 Gb/s. TCP still resent a few segments in some of them.

What this does not show:

- It is one pair of boxes and one kernel version.
- Why it helps isn't proven. Of 243 loss events we traced with the small ring, 99 came within 1 ms of a full receive
  ring; for the others we saw no full ring. With the larger ring there were none to trace.
- What it does to the speed of [StrixFold](https://github.com/Shoestring-dev/StrixFold), which runs a model across two
  such boxes, is not measured.

## Build

You need the headers of exactly the kernel you run, a compiler, `patch`, and `drivers/net/thunderbolt` from **the same
kernel version's** source. For a kernel.org version:

```bash
V=7.2.7   # uname -r, without your distribution's suffix
mkdir -p src && for f in main.c trace.c trace.h; do
  curl -fsSo src/$f "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/plain/drivers/net/thunderbolt/$f?h=v$V"
done
./build.sh src
```

If your distribution patches its kernel, take the three files from its source package. `build.sh` stops if the patch
does not apply.

With Secure Boot on, sign `build/thunderbolt_net.ko` with a key your machine trusts, or it will not load and the links
stay down.

## Install

On both boxes:

```bash
sudo ./tbnet-ring on
sudo ./tbnet-ring status
```

If your initramfs holds the driver, it must be rebuilt too, or the old one is loaded at the start. Ours did not hold it.
To look, and to rebuild it only if you see `thunderbolt_net` there:

| | Look | Rebuild |
|---|---|---|
| Debian, Ubuntu | `sudo lsinitramfs /boot/initrd.img-$(uname -r) \| grep thunderbolt_net` | `sudo update-initramfs -u -k $(uname -r)` |
| Fedora | `sudo lsinitrd \| grep thunderbolt_net` | `sudo dracut -f` |

Then restart both. Do not reload the driver on a running box: that drops every link. After the start, `status` should
show the same srcversion twice. (A kernel built without srcversions shows none.)

The module goes to `/lib/modules/<version>/updates/`, and the kernel's own file stays where it was.

## Undo

```bash
sudo ./tbnet-ring off
```

Rebuild the initramfs as above if it holds the driver, then restart. If the links do not come up after an install, this
is the way back: it needs no network.

## After a kernel update

A new kernel starts with its own driver and the 256-frame ring. Links work, only slower under load. Build and install
again for the new version.

## What we tested

Our boxes have run this module since 24 December 2026, installed with an earlier version of the script. This version we
tested in a scratch folder: install, undo, a foreign file in the way, a failed `depmod` and a module for another kernel.
A fresh build with the steps above also worked for Ubuntu's 7.0 kernel, but we did not load that one.

## Related work

A patch with a larger ring (2,048) was
[posted to netdev in April 2026](https://ratatoskr.run/netdev/2026/04/3532661/t). It was not in the mainline source when
we looked on 24 December 2026. The proper place for this change is the kernel; once it is there, this repository has no
use.

## License

GPL-2.0, as the driver it changes. See [COPYING](COPYING).
