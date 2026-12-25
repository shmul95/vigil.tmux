# Eval-level tests for the vigil home-manager module. Returns an attrset of
# named booleans; every value must be true.
{ pkgs, self }:
let
  inherit (pkgs) lib;
  mod = import ../../home-manager.nix { inherit self; };

  commonStub = {
    options = {
      warnings = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
      assertions = lib.mkOption { type = lib.types.listOf lib.types.unspecified; default = [ ]; };
    };
  };
  tshmuxStub = {
    options.programs.tshmux = {
      enable = lib.mkEnableOption "tshmux stub";
      extraConfig = lib.mkOption { type = lib.types.lines; default = ""; };
    };
  };
  # A parent that declares only its vigil switch is not tshmux.
  tshmuxVigilOnlyStub = {
    options.programs.tshmux.vigil.enable = lib.mkEnableOption "stub";
  };
  agentStub = {
    options.programs.agentConfig = {
      settings = lib.mkOption { type = lib.types.attrsOf lib.types.attrs; default = { }; };
      mergeKeys = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
    };
  };

  ev = mods: lib.evalModules {
    modules = [ mod commonStub { _module.args.pkgs = pkgs; } ] ++ mods;
  };
  # evalModules with programs.* declared only by the given stubs plus vigil.
  vigilOn = { programs."vigil-tmux".enable = true; };
  hooksOn = { programs."vigil-tmux".claudeHooks.enable = true; };

  hasLine = c: lib.hasInfix "vigil.tmux" c.config.programs.tshmux.extraConfig;
  clean = c: c.config.warnings == [ ] && c.config.assertions == [ ];

  t1 = ev [ tshmuxStub vigilOn { programs.tshmux.enable = true; } ];
  t2 = ev [ tshmuxStub vigilOn { programs.tshmux.enable = false; } ];
  t3 = ev [ vigilOn ];
  t3b = ev [ tshmuxVigilOnlyStub vigilOn ];
  h1 = ev [ agentStub vigilOn hooksOn ];
  h0 = ev [ agentStub vigilOn ];
  hDis = ev [ agentStub hooksOn ];
  hAbsent = ev [ vigilOn hooksOn ];
  hk = h1.config.programs.agentConfig.settings.vigil.hooks;
  pkgPath = "${h1.config.programs."vigil-tmux".package}/share/tmux-plugins/vigil/scripts/";
  cmds = lib.concatMap (e: map (h: h.command) e.hooks) (lib.concatLists (lib.attrValues hk));
  opts = (ev [ ]).options.programs."vigil-tmux";
in
{
  positive-control = hasLine t1;
  cascade-tshmux-disabled = !(hasLine t2) && t2.config.programs.tshmux.extraConfig == "";
  absent-parent-clean = clean t3;
  vigil-only-parent-clean = clean t3b;
  hooks-events = lib.sort (a: b: a < b) (lib.attrNames hk) == [ "Notification" "PreToolUse" "SessionStart" "Stop" "SubagentStop" "UserPromptSubmit" ];
  hooks-commands-in-package = cmds != [ ] && lib.all (c: lib.hasPrefix pkgPath c) cmds;
  hooks-mergekeys = h1.config.programs.agentConfig.mergeKeys == [ "hooks" ];
  hooks-default-off = h0.config.programs.agentConfig.settings == { } && h0.config.programs.agentConfig.mergeKeys == [ ];
  hooks-vigil-disabled = hDis.config.programs.agentConfig.settings == { } && hDis.config.programs.agentConfig.mergeKeys == [ ];
  hooks-composer-absent-clean = clean hAbsent;
  compat-enable-type = opts.enable.type.name == "bool";
  compat-package-type = opts.package.type.name == "package";
  compat-default-off = !(ev [ ]).config.programs."vigil-tmux".enable && !(ev [ ]).config.programs."vigil-tmux".claudeHooks.enable;
}
