{ inputs, ... }:

{
  imports = [
    ./ai/agent-git.nix
    ./ai/claude-code.nix
    ./ai/codex.nix
    ./ai/mcp.nix
    ../nixpkgs.nix
  ];

  # So each host can report which commit it's running, read with
  # `<platform>-version --configuration-revision`. Drives `just fleet-status`.
  system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;

  nix.settings = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  environment = {
    variables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };
  };
}
