#!/bin/bash
# OTLAB - make the working kernel 7.0.0-31 the default boot entry of GRFICS-Lab (CL-46, 13 Dec 2026).
# Reason: kernel 7.0.0-44 (installed by Ubuntu updates, first booted 12 Dec) shows a black screen / frozen logo in this VM.
# Kernel 7.0.0-44 stays installed; only the GRUB default changes. Backup: /etc/default/grub.bak_cl46
# Run in the GRFICS-Lab VM:  sudo bash /media/sf_otlab/demo/set_default_kernel.sh
[ "$(id -u)" = 0 ] || { echo "Run it with sudo:  sudo bash $0"; exit 1; }
OUT="/media/sf_otlab/demo/logs/set_default_kernel_$(date +%Y%m%d_%H%M%S).txt"
exec > >(tee "$OUT") 2>&1
K='Advanced options for Ubuntu>Ubuntu, with Linux 7.0.0-31-generic'
echo "== $(date '+%F %T %z')  set GRUB default -> $K"
[ -f /boot/vmlinuz-7.0.0-31-generic ] || { echo "kernel 7.0.0-31 not found - nothing changed"; exit 1; }
[ -f /etc/default/grub.bak_cl46 ] || cp /etc/default/grub /etc/default/grub.bak_cl46
echo "== before:"; grep -n '^GRUB_DEFAULT' /etc/default/grub
sed -i "s|^GRUB_DEFAULT=.*|GRUB_DEFAULT=\"$K\"|" /etc/default/grub
echo "== after:";  grep -n '^GRUB_DEFAULT' /etc/default/grub
update-grub 2>&1 | tail -4
echo "== check grub.cfg:"
grep -q "submenu 'Advanced options for Ubuntu'" /boot/grub/grub.cfg && echo "   submenu found" || echo "   WARNING: submenu title not found"
grep -q "menuentry 'Ubuntu, with Linux 7.0.0-31-generic'" /boot/grub/grub.cfg && echo "   kernel 7.0.0-31 entry found" || echo "   WARNING: 7.0.0-31 entry not found"
echo "== done $(date '+%T'). Undo: sudo cp /etc/default/grub.bak_cl46 /etc/default/grub && sudo update-grub"
