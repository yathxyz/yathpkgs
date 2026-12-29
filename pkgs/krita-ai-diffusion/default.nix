{
  stdenvNoCC,
  fetchzip,
  lib,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "krita-ai-diffusion";
  version = "1.52.1";

  src = fetchzip {
    url = "https://github.com/Acly/krita-ai-diffusion/releases/download/v${finalAttrs.version}/krita_ai_diffusion-${finalAttrs.version}.zip";
    sha256 = "0mb97q761x27iigrmabrq49h2dhmsxfck35y7haswd27kmypv7p4";
    stripRoot = false;
  };

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -r . "$out/"
    runHook postInstall
  '';

  meta = {
    description = "Generative AI plugin for Krita (link contents into ~/.local/share/krita/pykrita)";
    homepage = "https://github.com/Acly/krita-ai-diffusion";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.all;
  };
})
