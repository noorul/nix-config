{
  pkgs,
  config,
  username,
  agentPackages,
  ...
}@args:

let
  packages = import ./packages.nix args;
in
{
  imports = [ ./git.nix ];

  # nix-darwin's programs.zsh.enable (config/darwin.nix) only sets zsh as the
  # system default shell -- it doesn't hook home-manager's session variables
  # (home.sessionVariables, e.g. ASPELL_CONF/EDITOR/CLICOLOR below) into shell
  # startup. Without home-manager's own programs.zsh managing ~/.zshenv,
  # nothing sources /etc/profiles/per-user/${username}/etc/profile.d/hm-session-vars.sh,
  # so those variables are generated but never actually exported anywhere.
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
  };

  home.username = username;
  home.homeDirectory = "/Users/${username}";
  home.stateVersion = "24.11";

  # Package list lives in its own file (packages.nix) rather than inlined here.
  home.packages = packages.package-list;

  # Homebrew's own bin dirs, so brew-installed binaries are on PATH without
  # needing an imperative `eval "$(brew shellenv)"` in ~/.zprofile -- which
  # home-manager would overwrite anyway, since it manages that file once
  # programs.zsh.enable is on.
  home.sessionPath = [
    "/opt/homebrew/bin"
    "/opt/homebrew/sbin"
    # Where `npm install -g` puts its binaries; see NPM_CONFIG_PREFIX below.
    "${config.home.homeDirectory}/.npm-global/bin"
    "${config.home.homeDirectory}/github.com/noorul/notebook/bin"
  ];

  home.sessionVariables = {
    EDITOR = "emacsclient";
    CLICOLOR = 1;
    # aspell and aspellDicts.en are separate Nix packages that don't know
    # about each other by default; point aspell at an explicit config file
    # that wires the dictionary in, or Flyspell fails with "No word lists
    # can be found for the language en_US".
    ASPELL_CONF = "conf ${config.xdg.configHome}/aspell/config;";
    # npm's default global prefix is node's own install prefix, which for
    # nixpkgs' nodejs is a read-only /nix/store path, so `npm install -g`
    # fails with EACCES. Redirect it to a writable dir in $HOME. Set via env
    # rather than a home-manager-managed ~/.npmrc so that file stays
    # writable for `npm login` / `npm config set`.
    NPM_CONFIG_PREFIX = "${config.home.homeDirectory}/.npm-global";
  };

  xdg.configFile."aspell/config".text = ''
    local-data-dir ${pkgs.aspell}/lib/aspell
    data-dir ${pkgs.aspellDicts.en}/lib/aspell
    personal ${config.xdg.configHome}/aspell/en_US.personal
    repl ${config.xdg.configHome}/aspell/en_US.repl
  '';

  xdg.configFile."ledger/ledgerrc".text = ''
    --file ${config.home.homeDirectory}/github.com/noorul/notebook/finance/accounts.dat
    --price-db ${config.home.homeDirectory}/github.com/noorul/notebook/finance/pricedb.dat
  '';

  # Nix-native replacement for the mactex Homebrew cask -- scheme-full is
  # the same scope as MacTeX itself, not a lighter substitute. Emits a
  # deprecation warning (texlive.combine -> texliveSmall.withPackages, removed
  # in nixpkgs 27.05) since home-manager hasn't migrated this module yet -- harmless
  # for now, revisit once upstream updates it.
  programs.texlive = {
    enable = true;
    extraPackages = tpkgs: {
      inherit (tpkgs) scheme-full texdoc latex2e-help-texinfo;
    };
  };

  programs.uv.enable = true;

  # Shell integrations. Each module hooks itself into programs.zsh (above) by
  # default, so no enableZshIntegration is needed.
  #
  # No nerd-font-symbols preset for starship: fonts.packages (config/darwin.nix)
  # has no Nerd Font to render those glyphs.
  programs.starship = {
    enable = true;
    settings = {
      add_newline = true;
      scan_timeout = 50;
      follow_symlinks = false;
      command_timeout = 1000;

      # Modules on their own line, then directory and prompt character.
      format = "($all\n)$directory$character";

      line_break.disabled = true;

      git_status.disabled = true;
    };
  };

  programs.fzf = {
    enable = true;
    defaultOptions = [
      "--height 40%"
      "--layout=reverse"
      "--info=inline"
      "--border"
      "--exact"
    ];
  };

  programs.zoxide.enable = true;
}
