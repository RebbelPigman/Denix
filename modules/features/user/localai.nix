{ self, ... }:
{
  # Local-AI umbrella: llama.cpp chats, ComfyUI, and training venvs, sharing one
  # GPU lock. Adds nothing itself. Import once from a host home module (unisonHome),
  # never from agents or agentgarden:
  #   imports = [ self.homeModules.localAi ];
  # Hardware and Garden values go in the host's denix.localai block. A host that
  # wants one piece imports llamaCpp, comfyui, or training directly (all keyed).
  flake.homeModules.localAi = {
    key = "denix-localai";
    imports = [
      self.homeModules.localAiOptions
      self.homeModules.llamaCpp
      self.homeModules.comfyui
      self.homeModules.training
    ];
  };
}
