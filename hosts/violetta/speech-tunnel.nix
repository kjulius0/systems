# The speech server of the app's text fields (agentnet design/SPRACHEINGABE.md)
# runs on heidi (mlx-audio, Tailscale address only). heidi cannot be reached from
# here, so heidi connects out and leaves its port on violetta's loopback:
#
#   heidi$ ssh -N -R 127.0.0.1:18000:<heidi tailscale ip>:8000 speech-tunnel@violetta
#
# (a launchd agent on heidi, ~/Library/LaunchAgents/law.ultraviolet.speech-tunnel.plist).
# agentnet reads it at SPEECH_URL (./agentnet.nix). The key can do nothing but
# listen on that one loopback port: no shell, no other forwarding.
{ ... }:
{
  users.groups.speech-tunnel = { };
  users.users.speech-tunnel = {
    isSystemUser = true;
    group = "speech-tunnel";
    shell = "/run/current-system/sw/bin/nologin";
    openssh.authorizedKeys.keys = [
      ''restrict,port-forwarding,permitlisten="127.0.0.1:18000" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAA38ihBezsEHCgDo21r7yj0ecm91LN0PkR2lbU6FcOD heidi-speech-tunnel''
    ];
  };

  # a tunnel whose heidi vanished (sleep, no network) must not hold the port for
  # long: the next connect fails with ExitOnForwardFailure until sshd lets go
  services.openssh.extraConfig = ''
    Match User speech-tunnel
      ClientAliveInterval 15
      ClientAliveCountMax 3
  '';
}
