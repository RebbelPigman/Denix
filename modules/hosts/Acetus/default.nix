{ self, inputs, ... }: {

  flake.nixosConfigurations.Acetus = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      self.nixosModules.acetusConfiguration
    ];
  };

}
