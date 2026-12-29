{ config, pkgs, hostName, lib, ... }:
let
  # ACP autogenerates only single-output profiles. The Arc exposes HDMI and DP
  # as separate PCMs, so add a profile that makes both sinks available at once.
  cardProfiles = pkgs.runCommand "alsa-card-profile-default.conf" { } ''
    install -Dm644 ${config.services.pipewire.package}/share/alsa-card-profile/mixer/profile-sets/default.conf $out
    cat >> $out <<'EOF'

[Profile output:hdmi-stereo+output:hdmi-stereo-extra1]
description = Digital Stereo (HDMI + DisplayPort)
output-mappings = hdmi-stereo hdmi-stereo-extra1
EOF
  '';
in
{
  environment.etc = lib.mkIf (hostName == "dt0") {
    "alsa-card-profile/mixer/profile-sets/default.conf".source = cardProfiles;
  };

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    audio.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber = {
      enable = true;
      extraConfig = lib.mkIf (hostName == "dt0") {
        "51-arc-hdmi" = {
          "monitor.alsa.rules" = [
            {
              matches = [ { "node.name" = "alsa_output.pci-0000_0a_00.0.hdmi-stereo"; } ];
              actions.update-props."node.description" = "HDA Intel PCH (HDMI)";
            }
            {
              matches = [ { "node.name" = "alsa_output.pci-0000_0a_00.0.hdmi-stereo-extra1"; } ];
              actions.update-props."node.description" = "HDA Intel PCH (DisplayPort)";
            }
          ];
        };
      };
    };
    jack.enable = true;
  };
}
