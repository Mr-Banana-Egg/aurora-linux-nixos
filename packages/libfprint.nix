{
  lib,
  libfprint,
  omarchy-pkgs,
}:

let
  dir = "${omarchy-pkgs}/pkgbuilds/libfprint-git";
  auroraPatches = map (n: "${dir}/${n}") [
    "aurora-apple-sep.patch"
    "aurora-touchid-retry.patch"
    "aurora-touchid-lid-switch.patch"
    "aurora-touchid-bound-enrolment.patch"
    "aurora-touchid-v4-and-v5.patch"
    "aurora-touchid-finger-lift-lockout.patch"
    "aurora-touchid-retry-causes.patch"
    "aurora-touchid-suspend-close.patch"
  ];
in
libfprint.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ auroraPatches;
})
