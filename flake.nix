{
  description = "Vigil - tmux attention router for Claude Code sessions";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
    in
    {
      packages = nixpkgs.lib.genAttrs systems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.tmuxPlugins.mkTmuxPlugin {
            pluginName = "vigil";
            version = self.rev or "dev";
            src = self;
            dontCheckForBrokenSymlinks = true;
          };
        }
      );

      devShells = nixpkgs.lib.genAttrs systems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            buildInputs = [
              pkgs.bash
              pkgs.jq
              pkgs.util-linux
              pkgs.bats
              pkgs.shellcheck
              pkgs.shfmt
              pkgs.tmux
              pkgs.gh
            ];
          };
        }
      );

      checks = nixpkgs.lib.genAttrs systems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          results = import ./test/nix/tree-eval.nix { inherit pkgs self; };
        in
        {
          tree =
            pkgs.runCommand "vigil-tree-check"
              {
                nativeBuildInputs = [ pkgs.jq ];
                results = builtins.toJSON results;
                passAsFile = [ "results" ];
                flakeSrc = ./flake.nix;
              }
              ''
                fail=0
                for n in $(jq -r 'to_entries[] | select(.value != true) | .key' "$resultsPath"); do
                  echo "FALSE: $n"; fail=1
                done
                if grep -v '^ *#' "$flakeSrc" | grep -q "shmulcod[e]"; then
                  echo "FALSE: flake.nix mentions the forbidden sibling flake"; fail=1
                fi
                [ "$fail" = 0 ] || exit 1
                touch $out
              '';
        }
      );

      homeManagerModules.default = import ./home-manager.nix { inherit self; };
    };
}
