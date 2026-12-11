{
  lib,
  callPackage,
  linuxPackagesFor,
  _kernelPatches ? [ ],
  aurora-kernel,
}@args:

let
  extraArgs = lib.removeAttrs args [
    "lib"
    "callPackage"
    "linuxPackagesFor"
    "_kernelPatches"
  ];

  linux-asahi-pkg =
    {
      stdenv,
      lib,
      fetchFromGitHub,
      buildLinux,
      runCommand,
      ...
    }:
    let
      # bindgen drops efi_guid_t's typedef __aligned(__alignof__(u32)):
      # Rust align 1 vs C align 4 -> E0080 overflow in bindings_generated.rs
      # layout assert for efi_signature_data_t. Make it opaque so bindgen
      # takes size/align from clang. Generated against the pinned src.
      bindgenEfiOpaque = runCommand "bindgen-efi-opaque.patch" { } ''
        mkdir -p a/rust b/rust
        cp ${aurora-kernel}/rust/bindgen_parameters a/rust/
        cp ${aurora-kernel}/rust/bindgen_parameters b/rust/
        chmod u+w b/rust/bindgen_parameters
        if ! grep -q 'opaque-type efi_signature_data_t' b/rust/bindgen_parameters; then
          printf '\n# bindgen drops efi_guid_t typedef __aligned(4)\n--opaque-type efi_signature_data_t\n' \
            >> b/rust/bindgen_parameters
        fi
        diff -u a/rust/bindgen_parameters b/rust/bindgen_parameters > $out || true
      '';
    in
    buildLinux (
      lib.recursiveUpdate rec {
        inherit stdenv lib;

        pname = "linux-asahi";
        version = "7.3.0";
        modDirVersion = version;
        extraMeta.branch = "7.3";

        # fail the build if a requested option is dropped
        ignoreConfigErrors = false;

        src = aurora-kernel;

        kernelPatches = [
          {
            name = "Asahi config";
            patch = null;
            structuredExtraConfig = with lib.kernel; {
              # Needed for GPU
              ARM64_16K_PAGES = yes;

              ARM64_MEMORY_MODEL_CONTROL = yes;
              ARM64_ACTLR_STATE = yes;

              # Might lead to the machine rebooting if not loaded soon enough
              APPLE_WATCHDOG = yes;

              # Can not be built as a module, defaults to no
              APPLE_M1_CPU_PMU = yes;

              # Defaults to 'y', but we want to allow the user to set options in modprobe.d
              HID_APPLE = module;

              APPLE_PMGR_MISC = yes;
              APPLE_PMGR_PWRSTATE = yes;

              # Defaults to 'n', but needed to prevent bluetooth stuttering
              BT_BRCMEXT = yes;

              # user4k deps: VA/PA must be 48-bit; LPA2 then drops out by itself
              ARM64_VA_BITS_48 = lib.mkForce yes;
              ARM64_PA_BITS_48 = lib.mkForce yes;

              # user4k (also needs user4k=on in boot.kernelParams)
              ARM64_USER4K_EXPERIMENTAL = yes;
            };
            features.rust = true;
          }
          {
            name = "bindgen-efi-opaque";
            patch = bindgenEfiOpaque;
          }
        ]
        ++ _kernelPatches;
      } extraArgs
    );

  linux-asahi = callPackage linux-asahi-pkg { };
in
lib.recurseIntoAttrs (linuxPackagesFor linux-asahi)
