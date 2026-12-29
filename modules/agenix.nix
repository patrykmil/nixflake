{ config, ... }:
{
  age.secretsDir = "${config.home.homeDirectory}/.local/share/agenix";

  age.secrets.gitconfig.file = ../secrets/gitconfig.age;
  age.secrets.jjconfig.file = ../secrets/jjconfig.age;

  age.secrets.opencode-groq-key.file = ../secrets/opencode/groq-key.age;
  age.secrets.opencode-openrouter-key.file = ../secrets/opencode/openrouter-key.age;
  age.secrets.opencode-cerebras-key.file = ../secrets/opencode/cerebras-key.age;
  age.secrets.opencode-modal-key.file = ../secrets/opencode/modal-key.age;
  age.secrets.opencode-orcarouter-key.file = ../secrets/opencode/orcarouter-key.age;
  age.secrets.opencode-azure-key.file = ../secrets/opencode/azure-key.age;
  age.secrets.opencode-amd-key.file = ../secrets/opencode/amd-key.age;
}
