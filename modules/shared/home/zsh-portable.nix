# Credential-free Zsh UX shared by operator and standalone HM profiles.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  aliases = import ./cli-ux-aliases.nix { inherit pkgs; };

  # Ctrl+R like fish's widget: one row per entry without the event number,
  # and a highlighted preview that opens on multi-line commands. The
  # snippets run under sh, independent of the login shell.
  historyWidgetOptions = [
    "--no-multi-line"
    "--with-nth=2.."
    "--with-shell='sh -c'"
    "--preview='printf \"%s\\n\" {2..} | ${lib.getExe config.programs.bat.package} --color=always --style=plain --paging=never -l zsh'"
    "--preview-window=right,50%,wrap,hidden"
    "--bind='?:toggle-preview'"
    "--bind='focus:bg-transform:test \"$(printf %s {} | wc -l)\" -gt 0 && echo show-preview || echo hide-preview'"
  ];

  # Match bash where agents trip over zsh: an unmatched glob stays literal
  # instead of failing, and a word starting with `=` is not a command lookup.
  # .zshenv is the only file `ssh host 'cmd'` reads; scripts keep zsh's
  # defaults.
  envExtra = ''
    [[ -o interactive || -n ''${ZSH_EXECUTION_STRING-} ]] && setopt NO_NOMATCH NO_EQUALS
  '';

  # A full compinit spends most of its time in compaudit. Reuse the dump with
  # `compinit -C` while the resolved fpath and its directories' mtimes are
  # unchanged; an activation or a new Homebrew completion triggers one full,
  # audited rebuild.
  completionInit = ''
    autoload -Uz compinit
    () {
      local dump=''${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump-$ZSH_VERSION
      zmodload -F zsh/stat b:zstat
      local -a mtimes
      zstat -A mtimes +mtime -- $^fpath(N-/)
      local stamp=$dump.fpath current="''${(j.:.)''${fpath:A}}#''${(j.:.)mtimes}" saved
      [[ -r $stamp ]] && read -r saved < $stamp
      if [[ -s $dump && $saved == "$current" ]]; then
        compinit -C -d $dump
      else
        mkdir -p ''${dump:h}
        compinit -d $dump
        print -r -- $current >| $stamp
      fi
    }
  '';

  # After compinit (570) and before widget-wrapping plugins such as
  # autosuggestions (700), as fzf-tab requires.
  completionUx = ''
    zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
    zstyle ':completion:*' group-name '''
    zstyle ':completion:*:descriptions' format '[%d]'
    zstyle ':completion:*' list-colors '''
    zstyle ':completion:*' use-cache on
    zstyle ':completion:*' cache-path ''${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache
    # fzf-tab replaces the menu; the default menu would swallow the first Tab.
    zstyle ':completion:*' menu no
    zstyle ':completion:*:git-checkout:*' sort false

    source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
    # FZF_DEFAULT_OPTS carries the Stylix colours.
    zstyle ':fzf-tab:*' use-fzf-default-opts yes
    zstyle ':fzf-tab:*' switch-group '<' '>'
    zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always $realpath'
  '';

  # Before zsh-syntax-highlighting (1200), which must load after every widget.
  interactiveInit = ''
    function n() {
      if (( $# == 0 )); then
        nvim .
      else
        nvim "$@"
      fi
    }

    function zi() {
      local result=$(zoxide query -l | fzf --height 40% --reverse --preview 'eza -la {}')
      [[ -n $result ]] && cd "$result"
    }

    # On macOS, Cmd+C without a selection can arrive as Meta+C; leave it
    # unbound (fzf's cd widget, emacs capitalize-word).
    bindkey -r '^[c'

    # Read by fzf's widget at call time; unexported so child shells keep
    # their own Ctrl+R.
    FZF_CTRL_R_OPTS=${lib.escapeShellArg (lib.concatStringsSep " " historyWidgetOptions)}

    # Esc Esc toggles a leading `sudo`, recalling the previous command on an
    # empty line.
    function _zsh_sudo_toggle() {
      [[ -z $BUFFER ]] && zle up-history
      if [[ $BUFFER == 'sudo '* ]]; then
        BUFFER=''${BUFFER#sudo }
        (( CURSOR = CURSOR > 5 ? CURSOR - 5 : 0 ))
      else
        BUFFER="sudo $BUFFER"
        (( CURSOR += 5 ))
      fi
    }
    zle -N _zsh_sudo_toggle
    bindkey '^[^[' _zsh_sudo_toggle

    # Shift+Enter inserts a newline; the terminal sends it in kitty-protocol
    # form (ghostty.nix).
    function _zsh_insert_newline() { LBUFFER+=$'\n' }
    zle -N _zsh_insert_newline
    bindkey '^[[13;2u' _zsh_insert_newline

    # Home, End, Delete and Ctrl+arrows in normal and application cursor mode;
    # zsh binds none of them by default.
    () {
      local key widget
      for key widget in \
        '^[[H' beginning-of-line '^[OH' beginning-of-line '^[[1~' beginning-of-line \
        '^[[F' end-of-line '^[OF' end-of-line '^[[4~' end-of-line \
        '^[[3~' delete-char '^[[3;5~' kill-word \
        '^[[1;5C' forward-word '^[[1;5D' backward-word; do
        bindkey $key $widget
      done
    }
  '';

  # zsh picks the vi keymap when $EDITOR mentions vi; fish-style editing is
  # emacs. Comments must parse at the prompt for pasted and agent commands.
  options = [
    "INTERACTIVE_COMMENTS"
    "NO_FLOW_CONTROL"
    "COMPLETE_IN_WORD"
    "ALWAYS_TO_END"
    "AUTO_PUSHD"
    "PUSHD_IGNORE_DUPS"
    "PUSHD_MINUS"
  ];

  history = {
    size = 100000;
    save = 100000;
    share = true;
    ignoreSpace = true;
    ignoreAllDups = true;
    extended = true;
  };
in
{
  programs.zsh = {
    enable = true;
    dotDir = "${config.xdg.configHome}/zsh";
    autocd = false;
    defaultKeymap = "emacs";
    setOptions = options;
    shellAliases = aliases;
    inherit envExtra completionInit history;
    autosuggestion = {
      enable = true;
      strategy = [
        "history"
        "completion"
      ];
    };
    syntaxHighlighting.enable = true;
    historySubstringSearch = {
      enable = true;
      # Normal and application cursor mode.
      searchUpKey = [
        "^[[A"
        "^[OA"
      ];
      searchDownKey = [
        "^[[B"
        "^[OB"
      ];
    };
    initContent = lib.mkMerge [
      (lib.mkOrder 600 completionUx)
      (lib.mkOrder 1050 interactiveInit)
    ];
  };

  # Flag descriptions for most CLIs; Fish keeps its own completions.
  programs.carapace = {
    enable = true;
    enableZshIntegration = true;
    enableBashIntegration = false;
    enableFishIntegration = false;
    enableNushellIntegration = false;
  };

  myOptions.developerEnvironmentParity.surfaces.cliUx.zsh = {
    inherit
      envExtra
      completionInit
      completionUx
      interactiveInit
      history
      options
      ;
    enable = config.programs.zsh.enable;
    inherit (config.programs.zsh) defaultKeymap;
    carapace = config.programs.carapace.enable;
  };
}
