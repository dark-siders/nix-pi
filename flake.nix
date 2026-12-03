{
  description = "NixOS для Orange Pi Lite v1.1 (H3, armv7l)";

  inputs = {
    # Только стабильная ветка: 26.11 (не unstable).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, ... }@inputs:
    let
      homeModules = [
        home-manager.nixosModules.home-manager
        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "bak";
            users.darkside = import ./home/default.nix;
          };
        }
      ];

      # Кросс-конфигурация для удалённой сборки.
      # Сборка идёт на x86_64, результат — для целевой платы.
      mkCrossNixos = hostPlatform: boardModules: extraModules:
        nixpkgs.lib.nixosSystem {
          system = null;
          specialArgs = { inherit inputs; };
          modules = boardModules ++ homeModules ++ extraModules ++ [
            {
              nixpkgs.hostPlatform = hostPlatform;
              nixpkgs.buildPlatform = "x86_64-linux";
            }
          ];
        };

      # Кросс-оценка SD-образа: сборка идёт на x86_64, результат — для платы.
      mkSdImage = hostPlatform: boardModules: imageModule: firmwareModule:
        (nixpkgs.lib.nixosSystem {
          system = null;
          specialArgs = { inherit inputs; };
          modules = boardModules ++ homeModules ++ [
            imageModule
            firmwareModule
            {
              nixpkgs.hostPlatform = hostPlatform;
              nixpkgs.buildPlatform = "x86_64-linux";
            }
          ];
        }).config.system.build.sdImage;

      liteModules = [ ./hosts/opi-lite ];
    in
    {
      # Целевая конфигурация платы: Orange Pi Lite v1.1 (H3, armv7l).
      nixosConfigurations.opi-lite = mkCrossNixos "armv7l-linux" liteModules [ ];

      # Основной образ — для реальной платы владельца (Orange Pi Lite v1.1).
      packages.x86_64-linux.sd-image = mkSdImage
        "armv7l-linux"
        liteModules
        (nixpkgs + "/nixos/modules/installer/sd-card/sd-image-armv7l-multiplatform.nix")
        ./hosts/opi-lite/sd-image.nix;
    };
}
