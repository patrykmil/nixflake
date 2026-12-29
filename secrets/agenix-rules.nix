let
  user_dt0 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBnkr8RTeJDcfUyi3jld5sFnAwcjs5c8UezSWBzQLPVl ptrk@dt0";
  user_lt0 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHJUMPAJC9cxo2yUj98/XKa0poNKnWvT1TQL5GGoXPpz ptrk@lt0";
  user_lt1 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHbHakx2giTXZg1xJAbscomAS7yY/zNxs7wYYB6C9zIY ptrk@lt1";

  userKeys = [ user_dt0 user_lt0 user_lt1 ];
in
{
  "gitconfig.age".publicKeys = userKeys;
  "jjconfig.age".publicKeys = userKeys;

  "opencode/groq-key.age".publicKeys = userKeys;
  "opencode/openrouter-key.age".publicKeys = userKeys;
  "opencode/cerebras-key.age".publicKeys = userKeys;
  "opencode/modal-key.age".publicKeys = userKeys;
  "opencode/orcarouter-key.age".publicKeys = userKeys;
  "opencode/azure-key.age".publicKeys = userKeys;
  "opencode/amd-key.age".publicKeys = userKeys;
}
