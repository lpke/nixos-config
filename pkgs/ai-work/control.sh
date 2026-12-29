# Development invocations always stay in the checkout.
set -eu
app="$HOME/.local/src/ai-work/bin/ai-work"
if [[ -n ${AI_WORK_CONFIG:-} ]]; then exec "$app" "$@"; fi
# Match actual options only. A prompt, log or title may mention --port.
for arg in "$@"; do
    case "$arg" in
        --) break ;;
        --port|--port=*) exec "$app" "$@" ;;
    esac
done
# Never retry a failed hosted operation in the local workspace.
vps="$HOME/.local/bin/ai-work-vps"
case "${1:-}" in
    local) shift ;;
    vps) shift; exec "$vps" "$@" ;;
    start|stop|serve|restart|access|logs|skills|setup) ;;
    open) if [[ ${2:-} != skills ]]; then exec "$vps" "$@"; fi ;;
    *) exec "$vps" "$@" ;;
esac
unit=ai-work.service
# Don't open the local database on every tray poll while it is offline.
if [[ $* == "tray-status" ]]; then
    if ! systemctl --user is-active --quiet "$unit"; then
        jq -nc --arg icon "$HOME/.local/src/ai-work/dist/tray-linux.svg" \
          '{contract:1,app:{name:"AI Work",icon:$icon},level:"stopped",server:{state:"stopped"},access:{lan:{enabled:false},remote:{available:true,enabled:false}}}'
        exit 0
    fi
    set -- status --json
fi
case "$*" in
    ""|serve|start|open|"open settings"|"open skills"|"open skills "*|restart)
        verb=start
        if [[ ${1:-} == restart ]]; then verb=restart; fi
        systemctl --user "$verb" "$unit"
        for ((i=0; i<120; i++)); do
            if "$app" status --json 2>/dev/null | jq -e '.server.state == "running"' >/dev/null; then
                if [[ ${1:-} == open ]]; then exec "$app" "$@"; fi
                echo 'http://127.0.0.1:7100/'
                exit 0
            fi
            systemctl --user is-active --quiet "$unit" || break
            sleep 0.5
        done
        echo 'AI Work did not start. Check ai-work local logs.' >&2
        exit 1 ;;
    stop) exec systemctl --user stop "$unit" ;;
    logs|"logs --follow") exec journalctl --user -u "$unit" -u ai-work-lan -u ai-work-remote -n 60 "${@:2}" ;;
    "access lan on"|"access remote on")
        share="ai-work-$2.service"
        systemctl --user start "$share"
        for ((i=0; i<50; i++)); do
            if [[ -s "$XDG_RUNTIME_DIR/ai-work-$2/url" ]]; then
                if [[ $2 == lan ]] || "$0" local status --json | jq -e '.access.remote.ready' >/dev/null; then
                    cat "$XDG_RUNTIME_DIR/ai-work-$2/url"
                    echo
                    exit 0
                fi
            fi
            systemctl --user is-active --quiet "$share" || break
            sleep 0.2
        done
        systemctl --user stop "$share"
        echo "Could not enable $2 access. Check ai-work local logs." >&2
        exit 1 ;;
    "access lan off"|"access remote off") exec systemctl --user stop "ai-work-$2.service" ;;
    "status --json")
        status=$("$app" status --json)
        read_url() { cat "$XDG_RUNTIME_DIR/ai-work-$1/url" 2>/dev/null || true; }
        # Keep the off switch available while a bridge waits for its network.
        enabled() {
            if [[ -n $2 ]]; then echo true; return; fi
            case $(systemctl --user show "ai-work-$1.service" -p ActiveState --value) in
                active|activating) echo true ;;
                *) echo false ;;
            esac
        }
        lan=$(read_url lan)
        remote=$(read_url remote)
        ready=false
        if [[ -n $remote ]] && tailscale serve status --json 2>/dev/null | jq -e --arg socket "unix:$XDG_RUNTIME_DIR/ai-work-remote/app.sock" 'any(.Foreground[]?.Web[]?.Handlers["/"].Proxy; . == $socket)' >/dev/null; then
            ready=true
        fi
        jq --arg lan "$lan" --arg remote "$remote" --argjson ready "$ready" \
          --argjson lanOn "$(enabled lan "$lan")" --argjson remoteOn "$(enabled remote "$remote")" '
          .access={lan:{enabled:$lanOn},remote:{available:true,enabled:$remoteOn,ready:$ready}}
          | .addresses += [($lan|split("\n")[]) | {kind:"lan",url:.}]
          | if $ready then .addresses += [{kind:"remote",url:$remote}] else . end' <<<"$status" ;;
    *) exec "$app" "$@" ;;
esac
