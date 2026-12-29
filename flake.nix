{
  description = "Personal packages and NixOS modules pinned to upstream releases";

  inputs = {
    brain.url = "github:yathxyz/brain/v0.29.0";
    brain.inputs.nixpkgs.follows = "nixpkgs";
    edwin.url = "github:yathxyz/edwin/v0.39.1";
    workbench.url = "github:yathxyz/workbench/v0.2.51";
    workbench.inputs.edwin.follows = "edwin";
    workbench.inputs.nixpkgs.follows = "nixpkgs";
    # A private repository: whoever uses this attribute needs access to it. Nobody else does, since
    # Nix fetches an input only when something of it is used. On its own nixpkgs, for its newer Go.
    second-brain.url = "git+ssh://git@github.com/yathxyz/second-brain?ref=refs/tags/v0.1.0";
    nixpkgs.follows = "edwin/nixpkgs";
  };

  outputs =
    {
      self,
      brain,
      edwin,
      workbench,
      second-brain,
      nixpkgs,
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      # What anybody can build.
      public =
        removeAttrs edwin.packages.${system} [ "default" ]
        // removeAttrs workbench.packages.${system} [ "default" ]
        // {
          brain = brain.packages.${system}.default;
          inherit (brain.packages.${system}) brain-anki-publish;
        };
    in
    {
      packages.${system} = public // {
        second-brain = second-brain.packages.${system}.default;
      };

      overlays.default = _final: prev: self.packages.${prev.stdenv.hostPlatform.system} or { };

      nixosModules = {
        brain-server = brain.nixosModules.server;
        brain-client = brain.nixosModules.client;
        second-brain-server = second-brain.nixosModules.server;
        second-brain-client = second-brain.nixosModules.client;
        inherit (edwin.nixosModules) edwin;
        inherit (workbench.nixosModules) workbench;
        # Edwin v0.1.2 exports its desktop module under both names.
        edwind = import (edwin.outPath + "/nix/edwind-module.nix") edwin;
      };

      checks.${system} = public // {
        brain-tests = brain.checks.${system}.tests;
        second-brain-tests = second-brain.checks.${system}.tests;
        # For scripts/update, which runs on GitHub's machines without access to second-brain. It must
        # not get any: what that job builds goes into a cache that a stranger's pull request can read.
        public = pkgs.linkFarm "public-checks" (public // { brain-tests = brain.checks.${system}.tests; });
      };
      formatter.${system} = pkgs.nixfmt;
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.git
          pkgs.nix
          pkgs.python3
        ];
      };
    };
}
