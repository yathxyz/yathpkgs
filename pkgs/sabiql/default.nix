{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  postgresql,
}:
rustPlatform.buildRustPackage {
  pname = "sabiql";
  version = "1.9.1";

  src = fetchFromGitHub {
    owner = "riii111";
    repo = "sabiql";
    rev = "v1.9.1";
    hash = "sha256-X0fUeFwyHJz37PC85kh2ubDrWEaAWM2B0Rfd5wuUpCQ=";
  };

  cargoHash = "sha256-k6f6ZvH8aRpSaVuTPJFTksF21I+0FC+MhoA/QLv35fQ=";

  nativeBuildInputs = [makeWrapper];

  # self-update feature is unnecessary under Nix
  buildNoDefaultFeatures = true;

  doCheck = false;

  postInstall = ''
    wrapProgram $out/bin/sabiql \
      --prefix PATH : ${lib.makeBinPath [postgresql]}
  '';

  meta = {
    description = "Terminal UI for PostgreSQL database browsing and editing";
    homepage = "https://github.com/riii111/sabiql";
    license = lib.licenses.mit;
    mainProgram = "sabiql";
  };
}
