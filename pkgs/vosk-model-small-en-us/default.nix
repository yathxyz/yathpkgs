{
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation rec {
  pname = "vosk-model-small-en-us";
  version = "0.15";

  src = fetchurl {
    url = "https://alphacephei.com/vosk/models/${pname}-${version}.zip";
    hash = "sha256-MPJiQsTrRJ+UjkLLMC3XpobLKaNCOoNn+Z/0F4CUJJg=";
  };

  nativeBuildInputs = [
    unzip
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/vosk-models"
    cp -R . "$out/share/vosk-models/small-en-us"

    runHook postInstall
  '';

  meta = {
    description = "Small English Vosk speech recognition model";
  };
}
