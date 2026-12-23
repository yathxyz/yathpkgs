{
  description = "Personal packages and NixOS modules pinned to upstream releases";

  inputs = {
    brain.url = "github:yathxyz/brain/v0.22.0";
    brain.inputs.nixpkgs.follows = "nixpkgs";
    edwin.url = "github:yathxyz/edwin/v0.23.0";
    workbench.url = "github:yathxyz/workbench/v0.2.24";
    workbench.inputs.edwin.follows = "edwin";
    workbench.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.follows = "edwin/nixpkgs";
  };

  outputs =
    {
      self,
      brain,
      edwin,
      workbench,
      nixpkgs,
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      edwinManifest = builtins.fromJSON (builtins.readFile ./bucket/edwin.json);
    in
    {
      packages.${system} =
        removeAttrs edwin.packages.${system} [ "default" ]
        // removeAttrs workbench.packages.${system} [ "default" ]
        // {
          brain = brain.packages.${system}.default;
          inherit (brain.packages.${system}) brain-anki-publish;
        };

      overlays.default = _final: prev: self.packages.${prev.stdenv.hostPlatform.system} or { };

      nixosModules = {
        brain-server = brain.nixosModules.server;
        brain-client = brain.nixosModules.client;
        inherit (edwin.nixosModules) edwin;
        inherit (workbench.nixosModules) workbench;
        # Edwin v0.1.2 exports its desktop module under both names.
        edwind = import (edwin.outPath + "/nix/edwind-module.nix") edwin;
      };

      checks.${system} = self.packages.${system} // {
        brain-tests = brain.checks.${system}.tests;
        scoop = pkgs.lib.warnIf ((edwinManifest.version or null) == "0.0.0")
          "Scoop: Edwin 0.0.0 is reserved for the unreleased manifest."
          (pkgs.runCommand "scoop-bucket-check" { nativeBuildInputs = [ pkgs.python3 ]; } ''
            python3 -B ${./scripts}/check_scoop.py ${./bucket}
            SCOOP_BUCKET=${./bucket} python3 -B -m unittest discover -s ${./scripts} -p test_scoop.py
            touch "$out"
          '');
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
