# overlays/emacs.nix
# Purpose: Build Emacs from live upstream trunk (emacs-mirror/emacs) with
#          native compilation enabled. This is a normal optimized build for
#          daily use, not an -O0/--enable-checking debug build for Emacs core
#          development. It does NOT rebuild any third-party Elisp packages as
#          Nix derivations -- package management is left to the user's own
#          dot-emacs config (straight.el/package.el) at runtime.
{ emacs-src }:
final: prev: {
  emacs =
    (prev.emacs31.override {
      withImageMagick = true;
      withNativeCompilation = true;
    }).overrideAttrs
      (attrs: {
        pname = "emacs-head";
        version = "31-git-${builtins.substring 0 8 (emacs-src.rev or "unknown")}";
        src = emacs-src;

        # withNativeCompilation sets NATIVE_FULL_AOT=1 by default, which
        # eagerly native-compiles every bundled .el file (hundreds of them,
        # including things like Org/Gnus/SES) during the build. Drop it so
        # only the preload set needed to bootstrap gets compiled now; the
        # rest natively compiles lazily on first use, same as a normal
        # from-source build.
        env = builtins.removeAttrs attrs.env [ "NATIVE_FULL_AOT" ];

        # Append, don't replace: the base attrs already carry patches
        # nixpkgs applies whenever withNativeCompilation is true (notably
        # native-comp-driver-options-30.patch, which bakes -B paths so
        # libgccjit can find gcc/ld/as at runtime without $PATH). Dropping
        # those causes "error invoking gcc driver" the first time a .el
        # file is natively compiled lazily. Basing on emacs31 (not emacs30)
        # matters here too: emacs30's patch list also carries CVE/compat
        # backports fetched for the exact 30.2 release tarball, which fail
        # to apply against our diverged emacs-31 branch checkout (hunks
        # don't match).
        #
        # emacs31 itself now also carries backports (CVE-*.patch) fetched
        # against the 31.1 release tarball. Our pinned emacs-src revision is
        # a later branch commit that already contains those fixes upstream,
        # so re-applying them fails with "Reversed (or previously applied)
        # patch detected" -- drop them by name.
        patches =
          (builtins.filter (
            p:
            !(builtins.elem (p.name or "") [
              "CVE-2024-53920.patch"
              "CVE-2026-108976.patch"
              "fix-arbitrary-code-execution-in-dot-dir-locals-dot-el-handling.patch"
              "fix-regression-after--fix-arbitrary-code-execution-in-dot-dir-locals-dot-el-handling.patch"
            ])
          ) attrs.patches)
          ++ prev.lib.optionals prev.stdenv.hostPlatform.isDarwin [ ./emacs/patches/nsthread.patch ];

        # Native comp's extra load commands need more headerpad room to
        # relink on Darwin during fixup. Done in postPatch so the base
        # derivation's autoreconfHook (already present, since a raw git
        # checkout has no generated configure script) regenerates configure
        # from the edited configure.ac. --replace-fail so an upstream rename
        # breaks the build instead of silently skipping the bump.
        postPatch = (attrs.postPatch or "") + ''
          substituteInPlace configure.ac \
            --replace-fail 'headerpad_extra=1000' 'headerpad_extra=2000'
        '';
      });
}
