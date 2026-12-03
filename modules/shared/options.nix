{
  config,
  lib,
  ...
}:
let
  # Selectable window managers (darwin: omniwm; linux: hyprland/niri),
  # partitioned by class in _wm-names.nix — the single source for the
  # windowManager `enabled`/`default` enums below and the per-class validity
  # assertion in home/default.nix, so adding a WM is one edit there.
  wmClasses = import ./_wm-names.nix;
  wmNames = wmClasses.darwin ++ wmClasses.linux;
  gitAuthorType = lib.types.submodule {
    options = {
      name = lib.mkOption { type = lib.types.str; };
      email = lib.mkOption { type = lib.types.str; };
    };
  };
  personalGitAuthor = {
    name = config.myOptions.user.fullName;
    email = config.myOptions.user.email;
  };
  agentGitAuthor = personalGitAuthor // {
    name = "${config.myOptions.user.fullName} (agent)";
  };
  developerEnvironmentPackageType = lib.types.submodule {
    options = {
      package = lib.mkOption {
        type = lib.types.package;
        description = "Package that realizes this developer-environment capability.";
      };
      commands = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Commands provided by the capability for runtime parity probes.";
      };
    };
  };
  developerEnvironmentSurfaceType = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };
  remoteMcpServerType = lib.types.submodule {
    options = {
      url = lib.mkOption {
        type = lib.types.addCheck lib.types.str (
          url: builtins.match "https?://[^/[:space:]][^[:space:]]*" url != null
        );
        description = "Absolute HTTP(S) endpoint for a hosted MCP server.";
      };
      enabled = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether this server is emitted into client configuration.";
      };
      bearerTokenFiles = lib.mkOption {
        type = lib.types.submodule {
          options =
            lib.genAttrs
              [
                "personal"
                "agent"
              ]
              (
                _:
                lib.mkOption {
                  type = lib.types.nullOr (lib.types.addCheck lib.types.str (path: lib.hasPrefix "/" path));
                  default = null;
                  description = "Absolute runtime path to this identity's bearer token file.";
                }
              );
        };
        default = { };
        description = ''
          Protected runtime bearer-token files by execution identity. When both
          entries are null, projection remains credential-free. Paths may be rendered
          into generated configuration; token contents must not enter the Nix
          store.
        '';
      };
    };
  };
in
{
  options.myOptions = {
    executionIdentity = lib.mkOption {
      type = lib.types.enum [
        "personal"
        "agent"
      ];
      default = "personal";
      description = ''
        Execution identity whose authority policy is composed with the shared
        developer environment.
      '';
    };
    developerEnvironmentParity = {
      packages = lib.mkOption {
        type = lib.types.attrsOf developerEnvironmentPackageType;
        default = { };
        internal = true;
        description = ''
          Owner-maintained registry of credential-free developer packages and
          the commands each capability exposes.
        '';
      };
      aliases = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        internal = true;
        description = "Portable shell aliases included in developer-environment parity checks.";
      };
      surfaces = lib.mkOption {
        type = lib.types.attrsOf developerEnvironmentSurfaceType;
        default = { };
        internal = true;
        description = ''
          Credential-free, JSON-safe configuration surfaces registered beside
          their owning modules for developer-environment parity checks.
        '';
      };
      projection = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        readOnly = true;
        internal = true;
        description = "Normalized developer-environment projection produced by the owning composition.";
      };
    };
    user = {
      username = lib.mkOption {
        type = lib.types.str;
        default = "user";
      };
      fullName = lib.mkOption {
        type = lib.types.str;
        default = "Nix User";
      };
      email = lib.mkOption {
        type = lib.types.str;
        default = "user@example.com";
      };
      signingKey = lib.mkOption {
        type = lib.types.str;
        default = "";
      };
    };
    gitAuthors = {
      personal = lib.mkOption {
        type = gitAuthorType;
        default = personalGitAuthor;
        description = "Git author used by the personal execution identity.";
      };
      agent = lib.mkOption {
        type = gitAuthorType;
        default = agentGitAuthor;
        description = "Git author used by the agent execution identity.";
      };
    };
    dotfiles = {
      repoRoot = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Root path of the nix-config repo, used for dotfile symlinks";
      };
    };
    opencode = {
      hostClass = lib.mkOption {
        type = lib.types.enum [
          "workstation"
          "server"
        ];
        default = "workstation";
        description = ''
          Selects which opencode permission profile is symlinked to
          ~/.config/opencode/opencode.json. "server" adds outbound
          network/exec denies (ssh/scp/rsync/nc) and shutdown/reboot denies
          on top of the workstation profile.
        '';
      };
    };
    mcp.servers = lib.mkOption {
      type = lib.types.attrsOf remoteMcpServerType;
      default = { };
      description = ''
        Hosted MCP servers projected into supported clients. Bearer token
        contents remain mutable protected state; only their runtime paths are
        represented here.
      '';
    };
    hasGui = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    windowManager = {
      # Set+default model. `enabled` = which WMs are installed and configured;
      # `default` = the WM a session starts (e.g. a Linux greeter's session).
      # Both scopes (system + HM) on both platforms read this; per-platform
      # modules gate on `elem` membership. The per-class validity rule (no
      # darwin WM in `enabled` on Linux, and `default ∈ enabled`) is enforced
      # by assertions in shared/home/default.nix, not by type narrowing.
      enabled = lib.mkOption {
        type = lib.types.listOf (lib.types.enum wmNames);
        default = [ ];
        description = ''
          Window managers to install and configure. Each WM module self-gates
          on membership here; multiple may be installed at once, with `default`
          selecting the active one.
        '';
      };
      default = lib.mkOption {
        type = lib.types.enum (wmNames ++ [ "none" ]);
        default = "none";
        description = ''
          The active/login window manager (must be "none" or a member of
          `enabled`).
        '';
      };
      omniwm.routing.arrangements = lib.mkOption {
        type = lib.types.listOf (
          lib.types.submodule {
            options = {
              id = lib.mkOption { type = lib.types.str; };
              monitors = lib.mkOption {
                type = lib.types.listOf (
                  lib.types.submodule {
                    options = {
                      monitorName = lib.mkOption { type = lib.types.str; };
                      monitorDisplayUUID = lib.mkOption { type = lib.types.str; };
                      gridColumn = lib.mkOption { type = lib.types.int; };
                      gridRow = lib.mkOption { type = lib.types.int; };
                    };
                  }
                );
              };
            };
          }
        );
        default = [ ];
        description = "UUID-keyed OmniWM routing grids; an empty list follows the macOS arrangement.";
      };
    };
    mutableDotfiles = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    sshSignProgram = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    gitCredentialHelper = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    # Consumed by system/ai/agent-git.nix. Declared here because the whole
    # myOptions tree is forwarded into home-manager, so a system-only
    # declaration breaks HM's copy.
    agentGit = {
      enable = lib.mkEnableOption ''
        the agent gitconfig: HTTPS-only GitHub transport with credentials from
        the agent account's own gh login
      '';

      signingKeyFile = lib.mkOption {
        type = lib.types.str;
        default = "";
        internal = true;
        description = "Private SSH signing key used by the rendered agent gitconfig.";
      };

      allowedSignersFile = lib.mkOption {
        type = lib.types.str;
        default = "";
        internal = true;
        description = "SSH allowed-signers file used by the rendered agent gitconfig.";
      };

      gitconfigPath = lib.mkOption {
        type = lib.types.str;
        default = "";
        internal = true;
        description = "Rendered agent gitconfig; consumed by the agent harness modules.";
      };
    };
    claudeCode = {
      extraManagedSettings = lib.mkOption {
        type = lib.types.attrs;
        default = { };
        description = ''
          Per-host / private additions merged (via lib.recursiveUpdate)
          into the Nix-baked Claude Code managed-settings.json. The public
          module sets generic policy + stable preference scalars; private
          or host-specific keys (enabledPlugins, extraKnownMarketplaces,
          statusLine, autoMode trust hints, claudeMd) are injected here so
          they stay out of the public module. Highest-precedence scope:
          keys set here cannot be overridden by Claude's in-app UI.
        '';
      };
    };
    codex = {
      linkedWorktreeGitWrite = lib.mkEnableOption ''
        writable Git metadata for linked worktrees. The Codex launcher adds
        only the current worktree's common Git directory as an extra workspace
        root; the main checkout remains outside the sandbox's write roots
      '';

      allowFullAccess = lib.mkEnableOption ''
        `danger-full-access` and `approval_policy = never` in the
        /etc/codex/requirements.toml ceiling, for every user on the host.
        Codex refuses full access while the requirements carry any
        `deny_read`, so `protectedReadPaths` leaves the ceiling. This module
        does not enforce them elsewhere: the host must, for example as `deny`
        entries in the default permission profile, which a session can leave
      '';

      protectedReadPaths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        # OS-level (Seatbelt/Landlock) read denial. As requirements deny_read it
        # is re-applied across profile swaps so a session can't shed it. `~`
        # expands to the invoking user's home at parse time. A path with no glob
        # metacharacter denies it and its whole subtree; globs MUST be anchored
        # with `~/` or `/` (a bare `**/.env` silently anchors to /etc/codex and
        # protects nothing).
        #
        # Deliberately narrow: the denial is enforced against every process in the
        # sandbox, including the CLIs Codex runs, so it lists only paths no
        # legitimate tool needs. NOT here, and why:
        #   ~/.aws, ~/.config/gcloud — the aws/gcloud CLIs read their own config and
        #     SSO/token cache from these; denying breaks agent cloud work. Scoping
        #     that belongs with the Identity Center agent profiles, not a blunt deny.
        #   ~/.ssh — keys live in the 1Password agent, not on disk here; denying only
        #     risks breaking git-over-SSH (config, known_hosts).
        #   **/.env, **/*.pem — would break dev servers loading .env and Python's
        #     certifi CA bundle (cacert.pem).
        # The sops age keys and GPG are the safe, high-value entries: nothing an
        # agent legitimately runs reads them, and denying the age key is an
        # OS-level hard stop on `sops -d` — stronger than a shell-command deny.
        default = [
          "~/.config/sops"
          "~/Library/Application Support/sops"
          "~/.gnupg"
        ];
        description = ''
          Paths Codex's sandbox denies reading. Enforced as the requirements
          `deny_read` unless `allowFullAccess` is set.
        '';
      };

      extraSystemConfig = lib.mkOption {
        type = lib.types.attrs;
        default = { };
        description = ''
          Per-host / private additions merged (via lib.recursiveUpdate) into
          the Nix-baked /etc/codex/config.toml. The public module sets generic
          policy; permission profiles are injected here, since a profile
          encodes which paths one workflow needs to write.

          A profile set here MUST define `extends`. Codex accepts a profile
          table without one, then aborts — SIGABRT, exit 134, nothing on
          stdout or stderr — the moment that profile is selected.
        '';
      };
    };
    theme = {
      scheme = lib.mkOption {
        type = lib.types.enum [
          "rose-pine"
          "rose-pine-moon"
          "rose-pine-dawn"
          "tokyo-night-dark"
          "tokyo-night-storm"
          "tokyo-night-moon"
          "tokyo-night-light"
          "kanagawa"
          "kanagawa-dragon"
          "oxocarbon-dark"
          "catppuccin-mocha"
        ];
        default = "catppuccin-mocha";
        description = ''
          Active base16 color scheme. Drives Stylix across every themed
          surface (terminals, editors, status bars, GTK/Qt, KDE Plasma,
          cursors). Scheme names map 1:1 to YAML files in
          inputs.tinted-schemes/base16/<name>.yaml.
        '';
      };
      polarity = lib.mkOption {
        type = lib.types.enum [
          "light"
          "dark"
          "either"
        ];
        default = "dark";
        description = ''
          Forces light or dark variants where the target app supports
          both, or "either" to let Stylix pick.
        '';
      };
    };
  };
}
