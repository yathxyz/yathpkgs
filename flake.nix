{
  description = "Personal packages and NixOS modules pinned to upstream releases";

  inputs = {
    brain.url = "github:yathxyz/brain/v0.29.0";
    brain.inputs.nixpkgs.follows = "nixpkgs";
    edwin.url = "github:yathxyz/edwin/v0.40.1";
    workbench.url = "github:yathxyz/workbench/v0.2.51";
    workbench.inputs.edwin.follows = "edwin";
    workbench.inputs.nixpkgs.follows = "nixpkgs";
    # Private repositories: whoever uses one of these attributes needs access to it. Nobody else
    # does, since Nix fetches an input only when something of it is used.
    # On its own nixpkgs, for its newer Go.
    second-brain.url = "git+ssh://git@github.com/yathxyz/second-brain?ref=refs/tags/v0.1.0";
    router-portfw.url = "git+ssh://git@github.com/yathxyz/router-portfw?ref=refs/tags/v0.1.0";
    router-portfw.inputs.nixpkgs.follows = "nixpkgs";
    # On its own nixpkgs, for a current browser.
    stream-guard.url = "git+ssh://git@github.com/yathxyz/stream-guard?ref=refs/tags/v0.1.0";
    voice-dictate.url = "git+ssh://git@github.com/yathxyz/voice-dictate?ref=refs/tags/v0.1.0";
    voice-dictate.inputs.nixpkgs.follows = "nixpkgs";
    yath-remote-mcp.url = "git+ssh://git@github.com/yathxyz/yath-remote-mcp?ref=refs/tags/v0.1.0";
    yath-remote-mcp.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.follows = "edwin/nixpkgs";
  };

  outputs =
    {
      self,
      brain,
      edwin,
      workbench,
      second-brain,
      router-portfw,
      stream-guard,
      voice-dictate,
      yath-remote-mcp,
      nixpkgs,
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      # Other people's programs and models, which nixpkgs does not have or not like this: pkgs/.
      recipes = builtins.mapAttrs (name: _: pkgs.callPackage (./pkgs + "/${name}") { }) (
        builtins.readDir ./pkgs
      );
      private = {
        second-brain = second-brain.packages.${system}.default;
        router-portfw = router-portfw.packages.${system}.default;
        stream-guard = stream-guard.packages.${system}.default;
        voice-dictate = voice-dictate.packages.${system}.default;
        yath-remote-mcp = yath-remote-mcp.packages.${system}.default;
      };
      # My own programs that anybody can build.
      public =
        removeAttrs edwin.packages.${system} [ "default" ]
        // removeAttrs workbench.packages.${system} [ "default" ]
        // {
          brain = brain.packages.${system}.default;
          inherit (brain.packages.${system}) brain-anki-publish;
        };
    in
    {
      packages.${system} = public // recipes // private;

      overlays.default = _final: prev: self.packages.${prev.stdenv.hostPlatform.system} or { };

      nixosModules = {
        brain-server = brain.nixosModules.server;
        brain-client = brain.nixosModules.client;
        second-brain-server = second-brain.nixosModules.server;
        second-brain-client = second-brain.nixosModules.client;
        stream-guard = stream-guard.nixosModules.default;
        inherit (edwin.nixosModules) edwin;
        inherit (workbench.nixosModules) workbench;
        # Edwin v0.1.2 exports its desktop module under both names.
        edwind = import (edwin.outPath + "/nix/edwind-module.nix") edwin;
      };

      checks.${system} = self.packages.${system} // {
        brain-tests = brain.checks.${system}.tests;
        second-brain-tests = second-brain.checks.${system}.tests;
        yath-remote-mcp-tests = yath-remote-mcp.checks.${system}.tests;
        # For scripts/update, which runs on GitHub's machines without access to the private repositories.
        # It must not get any: what that job builds goes into a cache that a stranger's pull request can
        # read. Without pkgs/ too: that job changes none of it, and Proton's part takes long.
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
