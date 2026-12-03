# Compatibility aggregator for the personal Zsh session. The portable UX
# lives in ./zsh-portable.nix (imported by the CLI UX bundle).
{ config, ... }:

{
  imports = [
    ./zsh-session-personal.nix
  ];

  programs.zsh = {
    cdpath = [ "${config.home.homeDirectory}/.local/share/src" ];
    shellAliases = import ./aliases.nix { };
  };
}
