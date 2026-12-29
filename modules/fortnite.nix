{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Pinned CachyOS EAC kernel. EAC only accepts kernels signed by a key Epic
  # trusts, so this is the prebuilt Arch package, never a locally built kernel.
  # Update version + hash together; check https://wiki.cachyos.org/configuration/easy_anti_cheat/
  # for the kernel version that still passes eac-status.
  eacVersion = "7.3.5";
  eacModDirVersion = "7.3.5-2-cachyos-eac";
  eacKernelSrc = pkgs.fetchurl {
    url = "https://mirror.cachyos.org/repo/x86_64/cachyos/linux-cachyos-eac-${eacVersion}-2-x86_64.pkg.tar.zst";
    hash = "sha256-i5PoJSXsbmdX1rHY+yLGG0cJ+7YjmuqZEX6d+ZIHi/k=";
  };
  eacBootloaderSrc = pkgs.fetchurl {
    url = "https://mirror.cachyos.org/repo/x86_64/cachyos/systemd-boot-cachyos-signed-262.2_1-1-x86_64.pkg.tar.zst";
    hash = "sha256-VVOov5qZydkkFEFOmRT7A1YIrr8AnDea8NNnJXqt/KY=";
  };
  eacSettingsSrc = pkgs.fetchurl {
    url = "https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos-settings-1:1.4.5-1-any.pkg.tar.zst";
    hash = "sha256-e3N3p/wehlNNU1CuZaV8Y/h0Gy6i8zk3AQWZGRoR2m8=";
  };
  eacSigningKeySrc = pkgs.fetchurl {
    url = "https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos-eac-signing-key-1-2-any.pkg.tar.zst";
    hash = "sha256-qnr47+0KwggYoPxCMiFQckI3arqzJJusQVJN3ztLxI0=";
  };

  unpackPkg =
    name: src:
    pkgs.runCommand name { nativeBuildInputs = [ pkgs.libarchive ]; } ''
      mkdir -p $out
      bsdtar -xf ${src} -C $out
    '';

  eacKernelPkg = unpackPkg "linux-cachyos-eac-pkg-${eacVersion}" eacKernelSrc;
  eacBootloaderPkg = unpackPkg "systemd-boot-cachyos-signed" eacBootloaderSrc;
  eacSettingsPkg = unpackPkg "cachyos-settings" eacSettingsSrc;
  eacSigningKeyPkg = unpackPkg "cachyos-eac-signing-key" eacSigningKeySrc;

  eacConfigfile =
    pkgs.runCommand "linux-cachyos-eac-config"
      {
        nativeBuildInputs = [ pkgs.python3 ];
      }
      ''
        python3 - ${eacKernelPkg}/usr/lib/modules/${eacModDirVersion}/vmlinuz > $out <<'PY'
        import sys, zlib

        data = open(sys.argv[1], "rb").read()
        start = data.index(b"IKCFG_ST") + len(b"IKCFG_ST")
        sys.stdout.buffer.write(zlib.decompressobj(16 + zlib.MAX_WBITS).decompress(data[start:]))
        PY
      '';

  # NixOS only reads a handful of kernel config values; mirror them because the
  # CachyOS package does not ship a `config` file in the format NixOS validates.
  # shortcut: add entries here if a module starts checking another CONFIG_*.
  eacKernelConfigAttrs = {
    CONFIG_MODULES = "y";
    CONFIG_IA32_EMULATION = "y";
    CONFIG_EFI_STUB = "y";
    CONFIG_IP_NF_MATCH_RPFILTER = "m";
  };

  eacKernelConfig =
    let
      config = eacKernelConfigAttrs;
      cfg = {
        isSet = attr: builtins.hasAttr "CONFIG_${attr}" config;
        getValue = attr: if cfg.isSet attr then builtins.getAttr "CONFIG_${attr}" config else null;
        isYes = attr: cfg.getValue attr == "y";
        isNo = attr: cfg.getValue attr == "n";
        isModule = attr: cfg.getValue attr == "m";
        isEnabled = attr: cfg.isModule attr || cfg.isYes attr;
        isDisabled = attr: !(cfg.isSet attr) || cfg.isNo attr;
      };
    in
    cfg // config;

  eacKernel = lib.makeOverridable (
    _:
    pkgs.stdenvNoCC.mkDerivation {
      pname = "linux-cachyos-eac";
      version = eacVersion;
      dontUnpack = true;
      nativeBuildInputs = [ pkgs.kmod ];
      outputs = [
        "out"
        "modules"
      ];
      installPhase = ''
        mkdir -p $out $modules/lib/modules/${eacModDirVersion}
        ln -s ${eacKernelPkg}/usr/lib/modules/${eacModDirVersion}/vmlinuz $out/bzImage
        # Keep the version directory real and writable, so aggregateModules can run depmod.
        for f in ${eacKernelPkg}/usr/lib/modules/${eacModDirVersion}/*; do
          ln -s "$f" $modules/lib/modules/${eacModDirVersion}/
        done
        # The Arch package ships no depmod output; generate it here because
        # aggregateModules only regenerates it for a writable version directory.
        depmod -b $modules -a ${eacModDirVersion}
      '';
      passthru = {
        version = eacVersion;
        inherit (pkgs) stdenv;
        modDirVersion = eacModDirVersion;
        configfile = eacConfigfile;
        config = eacKernelConfig;
        features = {
          ia32Emulation = true;
          efiBootStub = true;
          netfilterRPFilter = true;
        };
        baseVersion = eacVersion;
        isLTS = false;
        isZen = false;
        kernelOlder = lib.versionOlder eacVersion;
        kernelAtLeast = lib.versionAtLeast eacVersion;
      };
    }
  ) { };

  eacKernelPackages = lib.makeExtensible (self: {
    inherit (eacKernel) kernelOlder kernelAtLeast stdenv;
    kernel = eacKernel;
    isLTS = false;
    isZen = false;
  });

  eacStatusDeps = with pkgs; [
    coreutils
    diffutils
    gawk
    glibc
    gnugrep
    gnused
    gzip
    openssl
    sbctl
    sbsigntool
    systemd
    tpm2-tools
  ];

  eacStatus = pkgs.runCommand "eac-status" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    install -Dm755 ${eacSettingsPkg}/usr/bin/eac-status $out/bin/eac-status
    patchShebangs $out/bin/eac-status
    wrapProgram $out/bin/eac-status \
      --prefix PATH : ${lib.makeBinPath eacStatusDeps} \
      --set EAC_CA ${eacSigningKeyPkg}/usr/share/cachyos-eac/cachyos-eac-ca.crt
  '';

  espMount = config.boot.loader.efi.efiSysMountPoint;
  eacCa = "${eacSigningKeyPkg}/var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der";

  eacBoot = pkgs.writeShellApplication {
    name = "fortnite-eac-boot";
    runtimeInputs = with pkgs; [
      coreutils
      diffutils
      eacStatus
      efibootmgr
      gawk
      systemd
      util-linux
    ];
    text = ''
      die() {
        echo "$*" >&2
        exit 1
      }

      prepare_only=false
      if [ "$#" -eq 1 ] && [ "$1" = --prepare ]; then
        prepare_only=true
      elif [ "$#" -ne 0 ]; then
        die "Usage: sudo fortnite-eac-boot [--prepare]"
      fi
      [ "$(id -u)" -eq 0 ] || die "Run as root: sudo fortnite-eac-boot [--prepare]"

      exec 9>/run/lock/fortnite-eac.lock
      flock -n 9 || die "Another Fortnite EAC operation is running."

      child=$(readlink -e /run/current-system/specialisation/fortnite-direct) \
        || die "Boot the normal dt0 configuration with the fortnite-direct specialisation installed."
      esp=$(bootctl --esp-path=${lib.escapeShellArg espMount} --print-esp-path)
      esp_dev=$(findmnt -n --mountpoint "$esp" -o SOURCE)
      esp_uuid=$(lsblk -dn -o PARTUUID "$esp_dev")
      [ -n "$esp_uuid" ] || die "Could not identify the EFI System Partition."
      machine_id=$(cat /etc/machine-id)
      [[ "$machine_id" =~ ^[0-9a-f]{32}$ ]] || die "Invalid /etc/machine-id."

      # Keep the shared loader.conf intact. Unkeyed, low-sorting ID puts this after normal NixOS entries.
      entry=00-cachyos-eac.conf
      eac_dir="$esp/$machine_id/linux-cachyos-eac"
      efi_dir="$esp/EFI/cachyos-eac"
      tmp=$(mktemp -d "$esp/.fortnite-eac.XXXXXXXX")
      trap 'rm -r -- "$tmp"' EXIT

      params=$(cat "$child/kernel-params")
      printf 'title   CachyOS (EAC)\nlinux   /%s/linux-cachyos-eac/vmlinuz\ninitrd  /%s/linux-cachyos-eac/initramfs\noptions init=%s/init %s\n' \
        "$machine_id" "$machine_id" "$child" "$params" > "$tmp/$entry"

      # Prepare every changed file before replacing any boot file on the ESP.
      for name in vmlinuz initramfs systemd-bootx64.efi; do
        case "$name" in
          vmlinuz) src="$child/kernel"; dest="$eac_dir/$name" ;;
          initramfs) src="$child/initrd"; dest="$eac_dir/$name" ;;
          systemd-bootx64.efi)
            src=${eacBootloaderPkg}/usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed
            dest="$efi_dir/$name"
            ;;
        esac
        if ! cmp -s "$src" "$dest"; then
          install -m644 "$src" "$tmp/$name"
        fi
      done

      mkdir -p "$eac_dir" "$efi_dir" "$esp/loader/entries"
      for name in vmlinuz initramfs; do
        if [ -f "$tmp/$name" ]; then
          mv -fT "$tmp/$name" "$eac_dir/$name"
        fi
      done
      if [ -f "$tmp/systemd-bootx64.efi" ]; then
        mv -fT "$tmp/systemd-bootx64.efi" "$efi_dir/systemd-bootx64.efi"
      fi
      mv -fT "$tmp/$entry" "$esp/loader/entries/$entry"
      sync -f "$esp"

      loader='\EFI\cachyos-eac\systemd-bootx64.efi'
      find_eac_entry() {
        efibootmgr --verbose | EAC_LOADER="$loader" awk -F '\t' -v uuid="$esp_uuid" '
          tolower($1) ~ /^boot[[:xdigit:]]{4}\* cachyos eac$/ {
            n = split(tolower($2), path, "/")
            if (!bootnum && index(path[1], ",gpt," tolower(uuid) ",") &&
                n == 2 && path[2] == tolower(ENVIRON["EAC_LOADER"]))
              bootnum = substr($1, 5, 4)
          }
          END { if (bootnum) print bootnum }
        '
      }

      bootnum=$(find_eac_entry)
      if [ -z "$bootnum" ]; then
        esp_disk=$(lsblk -dn -o PKNAME "$esp_dev")
        esp_part=$(cat "/sys/class/block/$(basename "$esp_dev")/partition")
        [ -n "$esp_disk" ] && [ -n "$esp_part" ] || die "Could not map $esp_dev to its disk and partition."
        efibootmgr --create-only --disk "/dev/$esp_disk" --part "$esp_part" \
          --label "CachyOS EAC" --loader "$loader"
        bootnum=$(find_eac_entry)
        [ -n "$bootnum" ] || die "Could not find the CachyOS EAC firmware entry for $esp_dev."
      fi

      if "$prepare_only"; then
        echo "Fortnite EAC files are staged on $esp; firmware entry Boot$bootnum is ready."
        exit 0
      fi

      eac-status

      if compgen -G '/sys/firmware/efi/efivars/BootNext-*' >/dev/null ||
         compgen -G '/sys/firmware/efi/efivars/LoaderEntryOneShot-*' >/dev/null; then
        die "A one-time boot is already scheduled; reboot or clear it first."
      fi

      # The running loader is Limine; explicitly allow writing the systemd-boot one-shot variable.
      bootctl --variables=yes set-oneshot "$entry"
      if ! efibootmgr --bootnext "$bootnum"; then
        bootctl --variables=yes set-oneshot ""
        exit 1
      fi
      if ! SYSTEMCTL_SKIP_AUTO_KEXEC=1 SYSTEMCTL_SKIP_AUTO_SOFT_REBOOT=1 systemctl reboot; then
        efibootmgr --delete-bootnext || echo "Could not clear firmware BootNext." >&2
        bootctl --variables=yes set-oneshot ""
        exit 1
      fi
    '';
  };

  eacEnroll = pkgs.writeShellApplication {
    name = "fortnite-eac-enroll";
    runtimeInputs = with pkgs; [
      coreutils
      diffutils
      jq
      sbctl
      util-linux
    ];
    text = ''
      if [ "$(id -u)" -ne 0 ]; then
        echo "Run as root: sudo fortnite-eac-enroll" >&2
        exit 1
      fi

      exec 9>/run/lock/fortnite-eac.lock
      if ! flock -n 9; then
        echo "Another Fortnite EAC operation is running." >&2
        exit 1
      fi

      if ! sbctl --disable-landlock status --json \
          | jq -e '.installed and .secure_boot and (.setup_mode == false)' >/dev/null; then
        echo "Enrollment requires existing sbctl keys, Secure Boot enabled, and Setup Mode disabled." >&2
        exit 1
      fi

      tmp=$(mktemp -d)
      trap 'rm -r -- "$tmp"' EXIT
      ca_is_enrolled() {
        local db="$1" cert
        for cert in "$db"/DB/*.der; do
          if cmp -s ${eacCa} "$cert"; then
            return 0
          fi
        done
        return 1
      }

      sbctl --disable-landlock --quiet export-enrolled-keys --dir "$tmp/before"
      if ca_is_enrolled "$tmp/before"; then
        echo "CachyOS EAC CA is already enrolled."
        exit 0
      fi

      install -Dm644 ${eacCa} /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der
      sbctl --disable-landlock enroll-keys --append --partial db --custom --ignore-immutable
      sbctl --disable-landlock --quiet export-enrolled-keys --dir "$tmp/after"
      if ! ca_is_enrolled "$tmp/after"; then
        echo "CachyOS EAC CA was not found in the Secure Boot database after enrollment." >&2
        exit 1
      fi
      echo "CachyOS EAC CA is enrolled."
    '';
  };

  # Limine cannot start the EAC kernel itself: only the firmware-verified CachyOS
  # systemd-boot satisfies PCR 7. This entry boots normal NixOS once, schedules the
  # EAC boot with fortnite-eac-boot and reboots, so no manual command is needed.
  limineKernel = "${config.system.build.kernel}/bzImage";
  limineInitrd = "${config.system.build.initialRamdisk}/initrd";
  # Limine requires a BLAKE2b hash on every file URI when Secure Boot is active.
  # Nix has no BLAKE2b builtin, so compute it and read the digest during evaluation.
  blake2b =
    path:
    lib.removeSuffix "\n" (
      builtins.readFile (
        pkgs.runCommand "limine-blake2b" { nativeBuildInputs = [ pkgs.coreutils ]; } ''
          b2sum ${path} | cut -d' ' -f1 > $out
        ''
      )
    );
  limineCopy =
    path: "boot():/limine/kernels/${baseNameOf (dirOf path)}-${baseNameOf path}#${blake2b path}";

in
{
  boot.loader.limine.extraEntries = lib.mkIf (!config.isSpecialisation) (
    lib.mkBefore ''
      /Fortnite (auto reboot)
      protocol: linux
      comment: Boots NixOS once to schedule the CachyOS EAC boot, then reboots
      kernel_path: ${limineCopy limineKernel}
      module_path: ${limineCopy limineInitrd}
      # The profile path avoids a self-reference in the Limine config.
      cmdline: init=/nix/var/nix/profiles/system/init ${lib.concatStringsSep " " config.boot.kernelParams} fortnite-eac.auto=1
    ''
  );

  systemd.services.fortnite-eac-auto = lib.mkIf (!config.isSpecialisation) {
    description = "Schedule the Fortnite EAC boot and reboot";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    before = [ "display-manager.service" ];
    unitConfig = {
      ConditionKernelCommandLine = "fortnite-eac.auto=1";
      ConditionPathIsMountPoint = espMount;
    };
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${eacBoot}/bin/fortnite-eac-boot";
    };
  };

  environment.systemPackages = [
    eacStatus
  ]
  ++ lib.optionals (!config.isSpecialisation) [
    eacBoot
    eacEnroll
  ];

  specialisation.fortnite-direct.configuration = {
    # A different kernel is allowed here: NixOS bootspec records the child's
    # own kernel and initrd. Limine will also show an entry for this kernel,
    # but booting it through Limine does not pass EAC; use the Fortnite (auto
    # reboot) entry or fortnite-eac-boot.
    boot.kernelPackages = lib.mkForce eacKernelPackages;

    # The native EAC installer runs via host systemd, outside the AppImage environment.
    programs.nix-ld.enable = true;

    # Epic creates its drop-in directory under /usr/lib/systemd/system and copies its binary to /usr/local/bin.
    systemd.tmpfiles.rules = [
      "d /usr/lib/systemd/system 0755 root root -"
      "d /usr/local/bin 0755 root root -"
    ];

    # Keep the base command line from the running system and replace lsm=.
    boot.kernelParams = lib.mkForce [
      "psi=1"
      "root=fstab"
      "loglevel=4"
      "lockdown=integrity"
      "lsm=landlock,lockdown,yama,integrity,bpf"
      "iommu.passthrough=0"
      # Match CachyOS's EAC boot recipe; AMD-Vi still handles IOMMU on AMD.
      "intel_iommu=on"
      "module.sig_enforce=1"
      "sysctl.kernel.kexec_load_disabled=1"
    ];

    # it87 and the VirtualBox/VMware modules are unsigned and cannot load.
    boot.extraModulePackages = lib.mkForce [ ];
    boot.kernelModules = lib.mkForce [ "kvm-amd" ];
    virtualisation.virtualbox.host.enable = lib.mkForce false;
    virtualisation.vmware.host.enable = lib.mkForce false;

    # eac-status checks the sysctl, while its command line check is what
    # proves the EAC entry was the one that booted.
    boot.kernel.sysctl."kernel.kexec_load_disabled" = 1;
  };
}
