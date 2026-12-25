{ self }:
{ config, lib, pkgs, options, ... }:
let
  inherit (lib) mkEnableOption mkIf mkAfter mkOption optionalAttrs types;
  cfg = config.programs."vigil-tmux";

  # A parent that only declares programs.tshmux.vigil.* must not count as tshmux.
  tshmuxPresent = options.programs ? tshmux && options.programs.tshmux ? extraConfig;
  tshmuxOn = tshmuxPresent && config.programs.tshmux.enable;

  # Hook stanza exactly as documented in docs/claude-code-settings.md,
  # with <VIGIL_REPO> replaced by the package's own store path.
  scriptsDir = "${cfg.package}/share/tmux-plugins/vigil/scripts";
  hook = script: [
    {
      matcher = "";
      hooks = [
        {
          type = "command";
          command = "${scriptsDir}/${script}";
        }
      ];
    }
  ];
  # vigil-hook-subagent keeps the per-pane running-subagent count, so Stop does
  # not enqueue a pane whose main thread is only waiting on a subagent.
  subagent = matcher: action: [
    ({
      hooks = [
        {
          type = "command";
          command = "${scriptsDir}/vigil-hook-subagent ${action}";
        }
      ];
    } // optionalAttrs (matcher != null) { inherit matcher; })
  ];
  hooksStanza = {
    Stop = hook "vigil-hook-stop";
    Notification = hook "vigil-hook-notification";
    UserPromptSubmit = hook "vigil-hook-userpromptsubmit";
    SessionStart = subagent null "reset";
    PreToolUse = subagent "Task|Agent" "start";
    SubagentStop = subagent null "stop";
  };
in
{
  options.programs."vigil-tmux" = {
    enable = mkEnableOption "vigil.tmux tmux attention router";

    package = mkOption {
      type = types.package;
      default = pkgs.tmuxPlugins.mkTmuxPlugin {
        pluginName = "vigil";
        version = self.rev or "dev";
        src = self;
        dontCheckForBrokenSymlinks = true;
      };
      description = "The vigil.tmux plugin derivation injected into tshmux's extraConfig.";
    };

    claudeHooks.enable = mkEnableOption ''
      registration of vigil's documented Claude Code hooks (Stop, Notification,
      UserPromptSubmit, and the subagent counter on SessionStart,
      PreToolUse(Task|Agent) and SubagentStop) through the settings composer (programs.agentConfig);
      no effect when that composer is not present'';
  };

  config = lib.mkMerge [
    # Cascade lives here: vigil only wires into tshmux while tshmux is enabled.
    (optionalAttrs tshmuxPresent {
      programs.tshmux.extraConfig = mkIf (cfg.enable && tshmuxOn) (mkAfter ''
        run-shell "${cfg.package}/share/tmux-plugins/vigil/vigil.tmux"
      '');
    })
    # Existing hooks registered through the settings composer, opt-in.
    (optionalAttrs (options.programs ? agentConfig) {
      programs.agentConfig = mkIf (cfg.enable && cfg.claudeHooks.enable) {
        settings.vigil.hooks = hooksStanza;
        mergeKeys = [ "hooks" ];
      };
    })
  ];
}
