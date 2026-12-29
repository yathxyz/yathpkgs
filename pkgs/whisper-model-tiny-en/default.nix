{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation {
  pname = "whisper-model-tiny-en";
  version = "1.8.3";

  src = fetchurl {
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.en.bin";
    hash = "sha256-kh5M+Ghv3Zk9zQgaXaW2w2W/3hFi5ysI11rHUomSCx8=";
  };

  dontUnpack = true;
  dontBuild = true;
  dontConfigure = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/whisper-models
    cp $src $out/share/whisper-models/ggml-tiny.en.bin
    runHook postInstall
  '';

  meta = with lib; {
    description = "Whisper tiny.en speech recognition model for whisper.cpp";
    homepage = "https://huggingface.co/ggerganov/whisper.cpp";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
