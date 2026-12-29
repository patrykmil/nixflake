{ config, ... }:
{
  programs.git = {
    enable = true;
    settings = {
      include.path = config.age.secrets.gitconfig.path;
      user = {
        name = "patrykmil";
        "url \"git@github.com:\"" = {
          insteadOf = "https://github.com/";
        };
      };
      core.editor = "code --wait";
      pull.rebase = "true";
      init.defaultBranch = "main";
      alias = {
        amend = "commit --amend --no-edit";
        graph = "log --graph --all";
        myclone = "!f() { git clone git@github.com:patrykmil/$1.git; }; f";
        unadd = "restore --staged";
        wdiff = "diff -w --word-diff=color --ignore-space-at-eol";
        com = "!f() { git add . && git commit -m \"$1\"; }; f";
      };
    };
  };
}
