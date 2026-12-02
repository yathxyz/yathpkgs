# yathpkgs

Packages and NixOS modules for my own software, each pinned to a release.

The package set is `x86_64-linux` only: Edwin, Workbench and brain. Use a named
package, e.g. `nix build .#edwin`. There is no `default` package: upstream's
two defaults already have the names `edwin` and `workbench`.

## Layout and pins

- `flake.nix`: release tag URLs, package exports, overlay, modules, and checks.
- `flake.lock`: Nix's record of the exact revisions and hashes.
- `scripts/update`: release tag lookup, lock refresh, and build verification.

We use tagged upstream flake inputs so the packages and modules come from
upstream without copying their build logic.
brain gives the `brain` package, the modules `brain-server` and `brain-client`,
and its tests as the check `brain-tests`.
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

To add a program, add a `name.url = "github:owner/repo/vX.Y.Z";` line to
`inputs`, wire any dependency follows, and add the upstream named packages
and modules to `outputs`. Run `nix flake lock` and `nix flake check`.

## Scoop (Windows)

```powershell
scoop bucket add yath https://github.com/yathxyz/yathpkgs
scoop install yath/edwin
```

Edwin is Windows x64 only and cannot be installed until its first Windows
release replaces the `0.0.0` placeholder. Scoop pulls in `nodejs` from the
main bucket. `edwind.cmd` checks for Node.js 24 or newer on `PATH` at run time.

The scheduled pin workflow also runs `python3 scripts/update_scoop.py`. For
each manifest with `checkver.github`, it reads GitHub's latest release. A
newer numeric `vVERSION` replaces the version, download URL and SHA-256 from
the published `.sha256` asset. If GitHub has no release, the manifest is
left alone. The workflow checks and commits changed manifests alongside any
Nix pin changes. `nix flake check` validates the manifests and tests the
updater with offline fixtures.
