{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation {
  pname = "whisper-model-base-en";
  version = "1.8.3";

  src = fetchurl {
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin";
    hash = "sha256-oDd5yG3zMjB19eeWyyzlAp8A7Ihp7uP9+4l6/jbG0AI=";
  };

  dontUnpack = true;
  dontBuild = true;
  dontConfigure = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/whisper-models
    cp $src $out/share/whisper-models/ggml-base.en.bin
    runHook postInstall
  '';

  meta = with lib; {
    description = "Whisper base.en speech recognition model for whisper.cpp";
    homepage = "https://huggingface.co/ggerganov/whisper.cpp";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
