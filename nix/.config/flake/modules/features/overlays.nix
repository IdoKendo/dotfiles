{
  flake.modules.darwin.overlays = {
    nixpkgs.overlays = [
      (_: prev: {
        # IOSurfaceRef already includes the pointer in its typedef.
        gfxstream = prev.gfxstream.overrideAttrs (old:
          prev.lib.optionalAttrs (old.version == "0.1.2") {
            postPatch = old.postPatch + ''
              substituteInPlace host/gl/glestranslator/EGL/MacNative.m \
                --replace-fail 'IOSurfaceRef* surface = (IOSurfaceRef*)iosurface;' \
                               'IOSurfaceRef surface = (IOSurfaceRef)iosurface;'
            '';
          }
        );

        # GSL's tests treat Clang's lifetime annotation suggestions as errors.
        microsoft-gsl = prev.microsoft-gsl.overrideAttrs (old:
          prev.lib.optionalAttrs (old.version == "4.2.2") {
            env = old.env // {
              NIX_CFLAGS_COMPILE = old.env.NIX_CFLAGS_COMPILE
                + " -Wno-error=lifetime-safety-intra-tu-constructor-suggestions"
                + " -Wno-error=lifetime-safety-intra-tu-suggestions";
            };
          }
        );
      })
    ];
  };
}
