{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation {
  pname = "whisper-model-small-en-q5_1";
  version = "1.8.3";

  src = fetchurl {
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.en-q5_1.bin";
    hash = "sha256-v9/0iU3Ldrv2R9ViY+oqlmRUI/FmkXb0hEob+OR4rTA=";
  };

  dontUnpack = true;
  dontBuild = true;
  dontConfigure = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/whisper-models
    cp $src $out/share/whisper-models/ggml-small.en-q5_1.bin
    runHook postInstall
  '';

  meta = with lib; {
    description = "Whisper small.en (quantised) speech recognition model for whisper.cpp";
    homepage = "https://huggingface.co/ggerganov/whisper.cpp";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
