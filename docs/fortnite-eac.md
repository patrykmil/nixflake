# Fortnite / Easy Anti-Cheat profile

`modules/fortnite.nix` adds `specialisation.fortnite-direct` to every
`hostClass = "desktop"` host. The normal system keeps the unstable kernel and Limine; the specialisation
boots the prebuilt CachyOS EAC kernel through the CachyOS-signed systemd-boot,
which is what Easy Anti-Cheat verifies.

Why a second bootloader: EAC requires Secure Boot to verify the boot files with
the CachyOS certificate, and Limine entries are signed with the local sbctl key.
The specialisation therefore gets its own systemd-boot binary on the ESP plus its
own UEFI entry. Limine remains the default. The two systemd-boot binaries on
`dt0` share `/boot/loader/loader.conf`, so the helper leaves that file alone.

## What the module does

- Unpacks the pinned CachyOS packages from `mirror.cachyos.org` and exposes the
  signed kernel as a NixOS `boot.kernelPackages` (never rebuilt, EAC rejects
  local signatures).
- Copies the following only when you run `fortnite-eac-boot` (with or without
  `--prepare`, or through the auto entry), after verifying the EFI System
  Partition (ESP) is mounted:
  - the EAC kernel and initramfs to `/boot/<machine-id>/linux-cachyos-eac/`,
  - the signed systemd-boot to `/boot/EFI/cachyos-eac/systemd-bootx64.efi`,
  - `/boot/loader/entries/00-cachyos-eac.conf` (with the specialisation's kernel
    parameters and `init=`).
- Installs three helpers: `eac-status` (CachyOS verifier), `fortnite-eac-enroll`
  (adds the CachyOS CA to the Secure Boot db once) and `fortnite-eac-boot`
  (stages the files, selects the CachyOS bootloader and the EAC entry, and
  reboots).
- Adds a **Fortnite (auto reboot)** Limine entry. It boots normal NixOS once
  with `fortnite-eac.auto=1`; the `fortnite-eac-auto` oneshot then runs
  `fortnite-eac-boot`, so selecting the entry needs no shell command.
- In the specialisation: EAC kernel parameters, `kexec_load_disabled`, and
  `virtualbox`/`vmware`/`it87` disabled, because their modules are unsigned and
  `module.sig_enforce=1` refuses to load them.

## One-time manual steps

1. Back up the Linux ESP and keep a known-good NixOS generation and recovery
   USB. Rebuild with `sudo nixos-rebuild boot --flake .#dt0`, then reboot into
   the normal Limine entry. The rebuild doesn't run either EAC helper.

2. Before enrolling the CA, check BitLocker from an Administrator terminal in
   Windows: `manage-bde -status C:`. If the volume is **Fully Decrypted** and
   protection is **Off**, no BitLocker action is needed. Otherwise confirm you
   can retrieve the [48-digit recovery key](https://aka.ms/myrecoverykey) from
   another device. If protection is on, run
   `manage-bde -protectors -disable C: -rebootcount 1` before returning to Linux
   to enroll. The Secure Boot database change can trigger recovery.

3. Back in normal NixOS, enroll the CachyOS CA and check the setup:

   ```sh
   sudo fortnite-eac-enroll
   sudo eac-status
   ```

   `eac-status` only checks the running kernel in the EAC boot. Enrollment
   requires Secure Boot on, Setup Mode off, and existing sbctl keys. It adds
   trust in the CachyOS CA for the whole machine. It preserves the current
   Secure Boot keys and skips enrollment if this exact CA is already present. A
   NixOS rollback doesn't remove the CA. If you suspended BitLocker, boot
   Windows via your usual entry and verify protection is back on before testing
   EAC.

4. From normal NixOS, select **Fortnite (auto reboot)** in Limine and let it
   finish. It boots normal NixOS once with `fortnite-eac.auto=1`; the
   `fortnite-eac-auto` oneshot then runs `fortnite-eac-boot`, which refreshes
   the files, runs `eac-status`, sets firmware `BootNext` to the CachyOS loader
   and systemd-boot's one-time entry to EAC, and reboots. The helper leaves
   firmware `BootOrder` and the shared `/boot/loader/loader.conf` alone.

   `sudo fortnite-eac-boot` does the same from a shell, and
   `sudo fortnite-eac-boot --prepare` only stages the files without rebooting.
   Selecting **CachyOS EAC** directly in the firmware menu can boot an older
   entry from the ESP; use the Limine entry or the helper instead.

5. In the EAC boot, verify the running kernel:

   ```sh
   sudo eac-status
   ```

   All checks must pass. Reboot normally to return to Limine.

6. Firmware requirements: Secure Boot on, Setup Mode off, TPM 2.0 with a
   SHA-256 PCR bank, and IOMMU enabled. If the checks pass, no firmware setup
   changes are needed. Do not clear the TPM or reset Secure Boot keys.

7. Install and launch the Fortnite Linux beta with the new Epic Games Launcher,
   per [Epic's instructions](https://www.epicgames.com/help/c-34254770/c-33726977/can-i-play-fortnite-on-linux-a22610900).
   Passing `eac-status` verifies boot requirements; this NixOS setup isn't
   among Epic's tested distributions.

## Notes and limits

- The specialisation also appears in Limine as the nested `fortnite-direct`
  entry. It boots the EAC kernel through Limine, which does not satisfy EAC
  (Limine is not the CachyOS-signed systemd-boot), and it does not run the auto
  service. Use the top-level **Fortnite (auto reboot)** entry or
  `fortnite-eac-boot`.
- The `fortnite-eac-auto` service only runs when the kernel command line has
  `fortnite-eac.auto=1`, so it never runs on a normal boot or in the
  specialisation. It is skipped if `/boot` is not mounted.

- Do not run `bootctl install` and do not re-sign the copied kernel or
  systemd-boot with sbctl. EAC rejects files with more than one signature.
- To update the kernel, bump `eacVersion`, `eacModDirVersion` and the four
  hashes in `modules/fortnite.nix`, then rebuild and repeat step 4. Check
  <https://wiki.cachyos.org/configuration/easy_anti_cheat/> for the version
  that still passes `eac-status`.
- If the EAC boot fails, pick **Limine** in the firmware boot menu. Revert to a
  known-good NixOS generation from Limine if needed.
- Removing the specialisation doesn't remove its ESP files or firmware entry.
  For cleanup, remove only `/boot/EFI/cachyos-eac/`,
  `/boot/<machine-id>/linux-cachyos-eac/`, and
  `/boot/loader/entries/00-cachyos-eac.conf`. Use `efibootmgr -v` to identify
  the `CachyOS EAC` entry by its EFI path before deleting that entry with
  `efibootmgr -b <num> -B`. Leave the shared `/boot/loader` directory in place.
