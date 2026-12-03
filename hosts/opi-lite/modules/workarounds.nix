{ lib, ... }:

# Обходные правки пакетов nixpkgs под armv7l и CMake 4 (NixOS 26.11).
{
  nixpkgs.overlays = [
    (final: prev: {
      # libmad 0.16.5 содержит if(ASO and FALSE). CMake 4.5 больше не
      # принимает логические операторы в нижнем регистре и падает с
      # «Unknown arguments specified». Ветка всё равно отключена (FALSE),
      # поэтому замена and -> AND ничего не меняет по смыслу.
      libmad = prev.libmad.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace CMakeLists.txt \
            --replace 'if(ASO and FALSE)' 'if(ASO AND FALSE)'
        '';
      });
    })
  ];
}
