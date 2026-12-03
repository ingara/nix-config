# Personal Zsh session authority and host mutation; the Zsh counterpart of
# fish-session-personal.nix.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.myOptions) executionIdentity hasGui;
in
{
  assertions = [
    {
      assertion = executionIdentity == "personal";
      message = ''
        zsh-session-personal.nix contains personal-only session integrations
        and requires executionIdentity = "personal"
      '';
    }
  ];

  # After the portable .zshenv options.
  programs.zsh.envExtra = lib.mkOrder 1100 ''
    ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      # The system zshrc already runs this for interactive shells.
      [[ -o interactive ]] || eval "$(/opt/homebrew/bin/brew shellenv zsh)"
    ''}
    ${lib.optionalString (!hasGui) ''
      # Keep SSH agent forwarding working in long-lived multiplexer panes.
      # On SSH login the forwarded socket is saved to a stable symlink, and
      # every shell points at that symlink. A nested shell inherits the
      # symlink itself as SSH_AUTH_SOCK, so only a live socket elsewhere is
      # linked; a broken link is removed so clients report no agent instead
      # of a symlink loop.
      () {
        local stable=~/.ssh/agent.sock
        if [[ -n ''${SSH_AUTH_SOCK-} && $SSH_AUTH_SOCK != $stable && -S $SSH_AUTH_SOCK && -z ''${TMUX-} ]]; then
          ln -sf $SSH_AUTH_SOCK $stable
        elif [[ -L $stable && ! -e $stable ]]; then
          rm $stable
        fi
        export SSH_AUTH_SOCK=$stable
      }
    ''}
  '';
}
