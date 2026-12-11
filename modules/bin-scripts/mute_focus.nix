{ pkgs, ... }:

let
  mute_focus = pkgs.writeShellApplication {
    name = "mute_focus";
    runtimeInputs = with pkgs; [
      coreutils
      hyprland
      jq
      procps
      pulseaudio
      sway
    ];
    text = ''
      set -euo pipefail

      focused_window() {
        case "''${XDG_CURRENT_DESKTOP:-}" in
          *[Ss]way*)
            swaymsg -t get_tree | jq -r '
              first(.. | select(.type? and .focused?))
              | [.pid // "", .name // "", (.app_id // "")]
              | @tsv
            '
            ;;
          *[Hh]yprland*)
            hyprctl activewindow -j | jq -r '[.pid // "", .title // "", .class // ""] | @tsv'
            ;;
          *)
            return 1
            ;;
        esac
      }

      process_tree_pids() {
        local root="$1"
        printf '%s\n' "$root"
        pgrep -P "$root" 2>/dev/null || true
      }

      read_comm() {
        local target_pid="$1"
        local comm_file="/proc/$target_pid/comm"
        [[ -r "$comm_file" ]] && tr '[:upper:]' '[:lower:]' < "$comm_file" | tr -d '\n' || true
      }

      find_target_sink_inputs() {
        local pids_csv="$1"
        local comm="$2"
        local win_meta="$3"

        pactl -f json list sink-inputs 2>/dev/null | jq -r \
          --arg pids "$pids_csv" \
          --arg comm "$comm" \
          --arg meta "$win_meta" '
          ($pids | split(",") | map(select(length > 0))) as $pid_set
          | ($comm | ascii_downcase) as $comm_l
          | ($meta | ascii_downcase) as $meta_l
          | .[]
          | (.properties["application.process.id"] // "" | tostring) as $spid
          | ((.properties["application.name"] // "") | ascii_downcase) as $app
          | (
              [
                $app,
                ((.properties["application.process.binary"] // "") | ascii_downcase),
                ((.name // "") | ascii_downcase)
              ] | join(" ")
            ) as $stream_meta
          | select(
              if $spid != "" then
                ($pid_set | index($spid)) != null
              else
                ($comm_l != "" and ($stream_meta | contains($comm_l)))
                or ($app != "" and ($meta_l | contains($app)))
              end
            )
          | .index
        ' || true
      }

      IFS=$'\t' read -r pid win_title win_class < <(focused_window)
      [[ "$pid" =~ ^[0-9]+$ ]] || exit 0

      pids_csv="$(process_tree_pids "$pid" | paste -sd ',' -)"
      comm="$(read_comm "$pid")"
      win_meta="$win_title $win_class"

      while IFS= read -r idx; do
        [[ -n "$idx" ]] && pactl set-sink-input-mute "$idx" toggle
      done < <(find_target_sink_inputs "$pids_csv" "$comm" "$win_meta")
    '';
  };
in
{
  environment.systemPackages = [ mute_focus ];
}
