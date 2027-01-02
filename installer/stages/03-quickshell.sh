# ------------------------------------------------------------------------------
# Stage 03: Compile C Helpers & Deploy Mirai Quickshell Shell
# ------------------------------------------------------------------------------
step_quickshell() {
    echo "==> [03-quickshell] Building C daemons and deploying Quickshell QML files..."
    local lock_src="$REPO_ROOT/src/mirai-lockstate-monitor.c"
    local lock_bin="$BIN_DIR/mirai-lockstate-monitor"
    local bt_src="$REPO_ROOT/src/mirai-bluetooth-agent.c"
    local bt_bin="$BIN_DIR/mirai-bluetooth-agent"

    if [[ $DRY_RUN -eq 1 ]]; then
        echo "[DRY-RUN] Would compile $lock_src & $bt_src into $BIN_DIR and deploy $REPO_ROOT/quickshell/* to $MIRAI_QML_DIR/"
        return 0
    fi

    deploy_runtime shell
}
