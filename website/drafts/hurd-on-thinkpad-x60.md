title: Guix/Hurd on Thinkpad X60
date: 2024-11-06 12:00
author: Janneke Nieuwenhuizen
slug: hurd-on-thinkpad
tags: GNU/Hurd
---

A lot has happened since our [Childhurds and GNU/Hurd
Substitutes](https://guix.gnu.org/en/blog/2020/childhurds-and-substitutes/)
post, a new GlibC 2.39 (XXX LINK?), lots of locale work and most
notably driver support that makes running on actual hardware much more
feasible.

# NetDDE and Rumpdisk support

Back in 2020, Ricardo Wurmus [added the NetDDE
package](https://git.savannah.gnu.org/cgit/guix.git/commit/?id=d30d3e3f60df511e484adb3e459625b3251b0917)
that provides Linux 2.6 network drivers.  At the time we didn't get to
integrate and use it though and meanwhile it bitrotted.

After we [resurrected the NetDDE
build](https://lists.gnu.org/archive/html/bug-hurd/2023-05//msg00449.html),
and with [kind help of the Hurd
developers](https://lists.gnu.org/archive/html/bug-hurd/2023-05//msg00455.html)
we finaly managed to [support NetDDE for the
Hurd.](https://git.savannah.gnu.org/cgit/guix.git/commit/?id=9c1957921a1f53973c9b4b895f6d6d5fa63fe2dd).
This allows the usage of the Intel 82573L Gigabit Ethernet Controller
of the Thinkpad X60.  Instead of using the builtin kernel driver in
GNU Mach it would be running as a userland driver.

What sparked this development was upstream's NetBSD rumpdisk support
that would allow using modern hard disks such as SSDs, again running
as a userland driver.  The harddisk support builtin in GNU Mach was
once considered to be a nice hack but it only supported disks up to
128GiB.

First, we needed to [fix the cross build on
Guix](https://lists.gnu.org/archive/html/bug-hurd/2023-05//msg00400.html).

After the [Initial attempt at rumpdisk support for the
Hurd](https://lists.gnu.org/archive/html/guix-patches/2023-05/msg00633.html)
it [took
(v2)](https://lists.gnu.org/archive/html/guix-patches/2023-05/msg00659.html)
[some
(v3)](https://lists.gnu.org/archive/html/guix-patches/2023-05/msg00746.html)
[work
(v4)](https://lists.gnu.org/archive/html/guix-patches/2023-05/msg00755.html)
to finally arrive at [rumpdisk support for the Hurd, really, `*`really`*`
(v5)](https://lists.gnu.org/archive/html/guix-patches/2023-05/msg01049.html)

Sadly when actually using them, booting hangs:
```
start: pci.arbiter:
```

What did not really help is that upstream's rumpkernel archive [was
ridiculously
large](https://lists.gnu.org/archive/html/bug-hurd/2023-06/msg00099.html).
We managed to work with upstream to remove unused bits from the
archive.  Upstream created a new archive that instead of 1.8GiB now
only measures 670MiB.

Anyway, after a lot of building, rebuilding, and debugging and some
more [kind upstream
help(https://lists.gnu.org/archive/html/bug-hurd/2023-05//msg00271.html)
we finally got Rumpdisk and NetDDE [to run in a
Childhurd](https://toot.aquilenet.fr/@civodul/110848429561223704).

![NetDDE and Rumpdisk userland processes in a Childhurd](/static/blog/img/netdde-and-rumpdisk-processes.png)

# Initial Guix/Hurd on the Thinkpad X60

Now that the last(!) core-updates merge has finally happened (thanks
everyone!), the recipe of installing Guix/Hurd has been much
simpfilied.  It goes something along these lines.

0) Install Guix/Linux on your X60,

0) Reserve a partition and format it for the Hurd:

    ```
    mke2fs -o hurd -L hurd /dev/sdaX
    ```

0) In your `config.scm`, add some code to add GRUB menuentries for
booting the Hurd, and mount the Hurd partition under `/hurd`:

    ```scheme
    (use-modules (srfi srfi-26)
                 (ice-9 match)
                 (ice-9 rdelim)
                 (ice-9 regex)
                 (gnu build file-systems))
    (define %hurd-menuentry-regex
      "menuentry \"(GNU with the Hurd[^{\"]*)\".*multiboot ([^ \n]*) +([^\n]*)")
    (define (text->hurd-menuentry text)
      (let* ((m (string-match %hurd-menuentry-regex text))
             (label (match:substring m 1))
             (kernel (match:substring m 2))
             (arguments (match:substring m 3))
             (arguments (string-split arguments #\space))
             (root (find (cute string-prefix? "root=" <>) arguments))
             (device-spec (match (string-split root #\=)
                            (("root" device) device)))
             (device (hurd-device-name->device-name device-spec))
             (modules (list-matches "module ([^\n]*)" text))
             (modules (map (cute match:substring <> 1) modules))
             (modules (map (cute string-split <> #\space) modules)))
        (menu-entry
         (label label)
         (device device)
         (multiboot-kernel kernel)
         (multiboot-arguments arguments)
         (multiboot-modules modules))))

    (define %hurd-menuentries-regex
      "menuentry \"(GNU with the Hurd[^{\"]*)\" \\{([^}]|[^\n]\\})*\n\\}")
    (define (grub.cfg->hurd-menuentries grub.cfg)
      (let* ((entries (list-matches %hurd-menuentries-regex grub.cfg))
             (entries (map (cute match:substring <> 0) entries)))
        (map text->hurd-menuentry entries)))

    (define (hurd-menuentries)
      (let ((grub.cfg (with-input-from-file "/hurd/boot/grub/grub.cfg"
                        read-string)))
        (grub.cfg->hurd-menuentries grub.cfg)))

    ...
    (operating-system
       ...
      (bootloader (bootloader-configuration
                   (bootloader grub-bootloader)
                   (targets '("/dev/sda"))
                   (menu-entries (hurd-menuentries))))
      (file-systems (cons* (file-system
                             (device (file-system-label "guix"))
                             (mount-point "/")
                             (type "ext4"))
                           (file-system
                             (device (file-system-label "hurd"))
                             (mount-point "/hurd")
                             (type "ext2"))
                           %base-file-systems))
      ...)
    ```

0) Create a `config.scm` for your Hurd system.  You can get
inspiration from [bare-hurd.tmpl](
https://git.savannah.gnu.org/cgit/guix.git/tree/gnu/system/examples/bare-hurd.tmpl)
and inherit from `%hurd-default-operating-system`.  Use
`grub-minimal-bootloader` and add a `static-networking-service-type`.
Something like:

    ```scheme
    (use-modules (srfi srfi-1) (ice-9 match))
    (use-modules (gnu) (gnu system hurd))

    (operating-system
      (inherit %hurd-default-operating-system)
      (bootloader (bootloader-configuration
                   (bootloader grub-minimal-bootloader)
                   (targets '("/dev/sda"))))
      (kernel-arguments '("noide"))
    ...
      (services
        (cons*
          (service static-networking-service-type
                   (list %loopback-static-networking
                         (static-networking
                          (addresses
                           (list
                            (network-address
                             (device "eth0")
                             (value "192.168.178.37/24"))))
                          (routes
                           (list (network-route
                                  (destination "default")
                                  (gateway "192.168.178.1"))))
                          (requirement '())
                          (provision '(networking))
                          (name-servers '("192.168.178.1")))))
        ...)))
    ```

0) Install the Hurd.  Assuming you have an `ext2` filesystem mounted
on `/hurd`, do something like:

    ```
    guix system build --target=i586-pc-gnu vuurvlieg.hurd --verbosity=1
    sudo -E guix system init --target=i586-pc-gnu --skip-checks \
        vuurvlieg.hurd /hurd
    sudo -E guix system reconfigure vuurvlieg.scm
    ```

0) Reboot and...

Hurray!

We now have [Guix/Hurd running on
Thinkpad](https://todon.nl/@janneke/110451493405777898).

![Guix/Hurd GRUB menu on Thinkpad
X60](/static/blog/img/thinkpad-hurd-bootmenu.jpeg)

![Guix/Hurd running on Thinkpad
X60](/static/blog/img/thinkpad-hurd-login.jpeg)

# Guix/Hurd on the real iron

While the initial manual install on the X60 was a nice milestone, we
can do better.  Just recently, the [installer learnt about the
Hurd](https://lists.gnu.org/archive/html/guix-patches/2024-10/msg01132.html).
On the new `Kernel` page

![Installer Kernel page](/static/blog/img/installer-kernel-page.png)

choose `Hurd`.  Do not choose a desktop environment, that's not
available yet.  On the `Network management` page

![Installer Network management page](/static/blog/img/installer-network-management-page.png)

choose the new `Static networking service`.  In the final
`Configuration file` step, don't forget to edit

![Installer Configuration file page](/static/blog/img/installer-configuration-file-page.png)

and fill-in your `IP` and `GATEWAY`

![Installer Edit static networking](/static/blog/img/installer-nano-edit-static-networking.png)

Good luck, and let us know if it works for you, or why it didn't!

# What's next?

In [an earlier
post](https://guix.gnu.org/en/blog/2020/a-hello-world-virtual-machine-running-the-hurd/)
we tried to answer the question “Why bother with the Hurd anyway?”  An
obvious question because it is [all too easy to get
discouraged](https://xkcd.com/1508), to downplay or underestimate the
potential social impact of GNU and the Hurd.

The most pressing problem is that after a reboot, the Hurd does not
boot.  There are some preliminary patches on the [hurd-team
branch](https://git.savannah.gnu.org/cgit/guix.git/log/?h=hurd-team)
that offer a workaround, if the file system is clean.  Cleaning the
file-system can be done from Guix/Linux.

Upstream now has reasonable support for 64bit (x86_64) [with more bugs
and less
packages](https://lists.gnu.org/archive/html/bug-hurd/2024-07/msg00058.html).
It would be nice to have that in Guix.  Other interesting task for
Guix include:

   * Have `guix system reconfigure` work on the Hurd,
   * Isolated build environment,
   * (using the) Guile guix-daemon on the Hurd?, and
   * Packages, packages, packages!

We tried to make Hurd development as easy and as pleasant as we could.
As you have seen, things start to work pretty nicely and there is
still plenty of work to do in Guix.  In a way this is “merely
packaging” the amazing work of others.  Some of the real work that
needs to be done and which is being discussed and is in progress right
now includes:

   * [audio support](https://nlnet.nl/project/Hurd-Audio/) (this is
     sponsored by [NLnet](https://nlnet.nl), thanks!),
   * [rumpnet](https://lists.gnu.org/archive/html//bug-hurd/2024-05/msg00002.html),
   * [SMP](https://lists.gnu.org/archive/html/bug-hurd/2024-09/msg00053.html),
   * [Aarch64](https://lists.gnu.org/archive/html/bug-hurd/2024-03/msg00114.html).

All these tasks look daunting, and indeed that’s a lot of work ahead.
But the development environment is certainly an advantage.  Take an
example: surely anyone who’s hacked on device drivers or file systems
before would have loved to be able to GDB into the code, restart it, add
breakpoints and so on—that’s exactly the experience that the Hurd
offers.  As for Guix, it will make it easy to test changes to the
micro-kernel and to the Hurd servers, and that too has the potential to
speed up development and make it a very nice experience.

Join `#guix` and `#hurd` on irc.freenode.net or the [mailing
lists](https://guix.gnu.org/en/contact) and get involved!

#### About GNU Guix

[GNU Guix](https://www.gnu.org/software/guix) is a transactional package
manager and an advanced distribution of the GNU system that [respects
user
freedom](https://www.gnu.org/distros/free-system-distribution-guidelines.html).
Guix can be used on top of any system running the Hurd or the Linux
kernel, or it can be used as a standalone operating system distribution
for i686, x86_64, ARMv7, and AArch64 machines.

In addition to standard package management features, Guix supports
transactional upgrades and roll-backs, unprivileged package management,
per-user profiles, and garbage collection.  When used as a standalone
GNU/Linux distribution, Guix offers a declarative, stateless approach to
operating system configuration management.  Guix is highly customizable
and hackable through [Guile](https://www.gnu.org/software/guile)
programming interfaces and extensions to the
[Scheme](http://schemers.org) language.

#### About the GNU Hurd

[The GNU Hurd](https://www.gnu.org/software/hurd) is the GNU project's
replacement for the Unix kernel.  It is a collection of servers that
run on the Mach microkernel to implement file systems, network
protocols, file access control, and other features that are
implemented by the Unix kernel or similar kernels (such as Linux).
[More
info](https://www.gnu.org/software/hurd/hurd/documentation.html).

The [mission of the GNU
Hurd](https://www.gnu.org/software/hurd/community/weblogs/antrik/hurd-mission-statement.html)
project is to create a general-purpose kernel suitable for the GNU
operating system, which is viable for everyday use, and gives users
and programs as much control over their computing environment as
possible.
