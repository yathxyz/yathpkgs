# yathpkgs

Packages and NixOS modules: my own software, each pinned to a release, and a few
programs and models of others.

The package set is `x86_64-linux` only. Use a named
package, e.g. `nix build .#edwin`. There is no `default` package: upstream's
two defaults already have the names `edwin` and `workbench`.

## Layout and pins

- `flake.nix`: release tag URLs, package exports, overlay, modules, and checks.
- `pkgs/`: how to build programs and models of others that nixpkgs does not have, or
  not like this. Every folder there is a package of that name.
- `flake.lock`: Nix's record of the exact revisions and hashes.
- `scripts/update`: release tag lookup, lock refresh, and build verification.

Every program of mine has a repository of its own. We use tagged upstream flake inputs so the packages and modules come from
upstream without copying their build logic.
brain gives the `brain` package, the modules `brain-server` and `brain-client`,
and its tests as the check `brain-tests`.
second-brain gives the `second-brain` package, the modules `second-brain-server`
and `second-brain-client`, and its tests as the check `second-brain-tests`. It
keeps its own nixpkgs, for its newer Go.
`router-portfw`, `stream-guard` (with a module), `voice-dictate` and
`yath-remote-mcp` (with its tests) are small programs of mine.
These five repositories are private, so only somebody with access can build them;
everything else here works without.
Workbench follows our Edwin pin, and both use the nixpkgs locked by Edwin.
Nix records the resolved revisions and hashes and fetches the inputs directly,
without building sources during evaluation.

Edwin v0.1.2 exports the desktop module under both names, so we import its
shipped system module directly for `nixosModules.edwind`.

## Updating

```sh
nix develop -c scripts/update edwin
nix develop -c scripts/update brain
nix develop -c scripts/update --all
```

The script picks the highest version-sorted `v*` tag on GitHub, checks the
candidate before replacing the tag and lock, and never commits. An unchanged
tag leaves both files alone.

It leaves the private repositories alone: the job that runs it has no access to
them. For a new release of one, change the tag in `flake.nix` and run
`nix flake lock` and `nix flake check` on a machine with access. It does not build
`pkgs/` either: `nix flake check` does.

To add a program, add a `name.url = "github:owner/repo/vX.Y.Z";` line to
`inputs`, wire any dependency follows, and add the upstream named packages
and modules to `outputs`. Run `nix flake lock` and `nix flake check`.
