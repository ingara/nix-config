{
  config,
  lib,
  pkgs,
  ...
}:

let
  # The kubectl alias runs kubecolor, which forwards kubectl's own __complete
  # protocol. Carapace claims `kubectl`, so the module's `compdef
  # kubecolor=kubectl` would copy a completer that does not know kubecolor;
  # bind kubectl's native completion after carapace loads (1000) instead.
  zshCompletion = "compdef _kubectl kubecolor";
in
{
  programs.kubecolor = {
    enable = true;
    enableAlias = true;
    enableZshIntegration = false;
  };
  programs.zsh.initContent = lib.mkOrder 1050 zshCompletion;
  stylix.targets.kubecolor.enable = true;

  home.packages = [ pkgs.kubectl ];

  myOptions.developerEnvironmentParity = {
    packages = {
      kubecolor = {
        package = config.programs.kubecolor.package;
        commands = [ "kubecolor" ];
      };
      kubectl = {
        package = pkgs.kubectl;
        commands = [ "kubectl" ];
      };
    };
    aliases.kubectl = lib.getExe config.programs.kubecolor.package;
    surfaces.cliKubecolor = {
      inherit (config.programs.kubecolor)
        enable
        enableAlias
        enableZshIntegration
        settings
        ;
      stylixTarget = config.stylix.targets.kubecolor.enable;
      inherit zshCompletion;
    };
  };
}
