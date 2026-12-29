# Loads HID-BPF report-descriptor fixups on device plug. Not in nixpkgs.
# Pass bpfFilter to install only the programs a host needs; the loader only
# looks in this package's own firmware directory.
{
  lib,
  stdenv,
  fetchFromGitLab,
  rustPlatform,
  meson,
  ninja,
  pkg-config,
  cargo,
  rustc,
  llvmPackages_21,
  bpftools,
  python3,
  libbpf,
  elfutils,
  zlib,
  udev,
  bpfFilter ? [],
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "udev-hid-bpf";
  version = "2.3.0-20260703";

  src = fetchFromGitLab {
    domain = "gitlab.freedesktop.org";
    owner = "libevdev";
    repo = "udev-hid-bpf";
    tag = finalAttrs.version;
    hash = "sha256-MfAiOCOE2UeS0MGyWgwJ2GW3qO2fo6TPrB9W1MT0NWQ=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) pname version src;
    hash = "sha256-Jje8326ESCBI/vnyv6HIKu7R2hfG7uE0d/orx15yQ/Q=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    cargo
    rustc
    rustPlatform.cargoSetupHook
    # clang 23 makes a real memcpy call in one of the programs, and the kernel has none.
    llvmPackages_21.clang
    bpftools
    python3
  ];

  # clang rejects -fzero-call-used-regs for the bpf target.
  hardeningDisable = ["zerocallusedregs"];

  buildInputs = [
    libbpf
    elfutils
    zlib
    udev
  ];

  mesonFlags =
    [
      (lib.mesonOption "udevdir" "${placeholder "out"}/lib/udev")
      (lib.mesonOption "bpfs" "stable")
      (lib.mesonOption "bpfdirs" "PREFIXED_BPFDIR")
      # struct_ops objects only; the fmod_ret variant is for kernels < 6.11.
      (lib.mesonBool "bpf-tracing" false)
      (lib.mesonEnable "tests" false)
    ]
    ++ lib.optional (bpfFilter != []) (lib.mesonOption "bpf-filter" (lib.concatStringsSep "," bpfFilter));

  postPatch = ''
    patchShebangs tools
  '';

  # bpf-filter only limits the installed objects; the generated hwdb still
  # matches every supported device. Rebuild it from what was installed.
  postInstall = ''
    rm "$out"/lib/udev/hwdb.d/*.hwdb
    "$out/bin/udev-hid-bpf" inspect "$out"/lib/firmware/hid/bpf/*.bpf.o \
      | ../tools/generate-hwdb.py --prefix HID_BPF_ \
      > "$out/lib/udev/hwdb.d/81-hid-bpf.hwdb"
  '';

  meta = {
    description = "Automatic HID-BPF loader for udev";
    homepage = "https://gitlab.freedesktop.org/libevdev/udev-hid-bpf";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
    mainProgram = "udev-hid-bpf";
  };
})
