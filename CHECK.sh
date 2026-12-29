#!/bin/bash
set -e
# Individual tests and steps are guarded by run_test/run_step; failures are aggregated at the end.
# Shell tests are physically grouped under tests/<subsystem>/; category paths stay explicit here.
ROOT="$(cd "$(dirname "$0")" && pwd)"
CHECK_STARTED=$SECONDS
CHECK_TOTAL="$(grep -E '^[[:space:]]*run_test[[:space:]]+' "$0" | grep -oE 'tests/[A-Za-z0-9_./-]+\.sh' | sort -u | wc -l | tr -d ' ')"
CHECK_CURRENT=0
CHECK_PASSED=0
CHECK_FAILED=0
CHECK_STEP_TOTAL=0
CHECK_STEP_PASSED=0
CHECK_STEP_FAILED=0
CHECK_FAILED_TEST_NAMES=()
CHECK_FAILED_STEP_NAMES=()
CHECK_LOG="$(mktemp)"
CHECK_TIMINGS_FILE="$(mktemp)"

# Emit ANSI colors only to interactive terminals. Respect NO_COLOR and dumb terminals.
CHECK_CYAN_OUT=''
CHECK_GREEN_OUT=''
CHECK_RED_OUT=''
CHECK_RESET_OUT=''
CHECK_CYAN_ERR=''
CHECK_GREEN_ERR=''
CHECK_RED_ERR=''
CHECK_RESET_ERR=''
if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-}" != "dumb" ]]; then
    CHECK_CYAN_OUT=$'\033[36m'
    CHECK_GREEN_OUT=$'\033[32m'
    CHECK_RED_OUT=$'\033[31m'
    CHECK_RESET_OUT=$'\033[0m'
fi
if [[ -t 2 && -z "${NO_COLOR:-}" && "${TERM:-}" != "dumb" ]]; then
    CHECK_CYAN_ERR=$'\033[36m'
    CHECK_GREEN_ERR=$'\033[32m'
    CHECK_RED_ERR=$'\033[31m'
    CHECK_RESET_ERR=$'\033[0m'
fi

finish_check() {
    local status=$?
    trap - EXIT
    local elapsed=$((SECONDS - CHECK_STARTED))
    if [[ -s "$CHECK_TIMINGS_FILE" ]]; then
        printf '\nSlowest tests (top 10 of %s):\n' "$CHECK_CURRENT"
        sort -nr "$CHECK_TIMINGS_FILE" | head -n 10 | awk -F '\t' '{
            printf "  %2d. %-58s %7.3fs\n", NR, $2, $1 / 1000000
        }'
    fi
    rm -f -- "$CHECK_LOG" "$CHECK_TIMINGS_FILE"
    if ((status == 0)); then
        printf '\n%sCHECK COMPLETE%s: %s%s/%s tests passed%s, %s%s failed%s | steps %s/%s passed, %s failed | %ss\n' \
            "$CHECK_CYAN_OUT" "$CHECK_RESET_OUT" "$CHECK_GREEN_OUT" "$CHECK_PASSED" "$CHECK_TOTAL" \
            "$CHECK_RESET_OUT" "$CHECK_RED_OUT" "$CHECK_FAILED" "$CHECK_RESET_OUT" \
            "$CHECK_STEP_PASSED" "$CHECK_STEP_TOTAL" "$CHECK_STEP_FAILED" "$elapsed"
    elif ((status == 130 || status == 143)); then
        printf '\n%sCHECK INTERRUPTED%s: %s%s/%s tests passed%s, %s%s failed%s | steps %s/%s passed, %s failed | stopped after %ss (exit %s)\n' \
            "$CHECK_CYAN_ERR" "$CHECK_RESET_ERR" "$CHECK_GREEN_ERR" "$CHECK_PASSED" "$CHECK_TOTAL" \
            "$CHECK_RESET_ERR" "$CHECK_RED_ERR" "$CHECK_FAILED" "$CHECK_RESET_ERR" \
            "$CHECK_STEP_PASSED" "$CHECK_STEP_TOTAL" "$CHECK_STEP_FAILED" "$elapsed" "$status" >&2
    else
        printf '\n%sCHECK FAILED%s: %s%s/%s tests passed%s, %s%s failed%s | steps %s/%s passed, %s failed | %ss (exit %s)\n' \
            "$CHECK_RED_ERR" "$CHECK_RESET_ERR" "$CHECK_GREEN_ERR" "$CHECK_PASSED" "$CHECK_TOTAL" \
            "$CHECK_RESET_ERR" "$CHECK_RED_ERR" "$CHECK_FAILED" "$CHECK_RESET_ERR" \
            "$CHECK_STEP_PASSED" "$CHECK_STEP_TOTAL" "$CHECK_STEP_FAILED" "$elapsed" "$status" >&2
    fi

    if ((${#CHECK_FAILED_TEST_NAMES[@]})); then
        printf '\nFailed tests:\n' >&2
        printf '  - %s\n' "${CHECK_FAILED_TEST_NAMES[@]}" >&2
    fi
    if ((${#CHECK_FAILED_STEP_NAMES[@]})); then
        printf '\nFailed steps:\n' >&2
        printf '  - %s\n' "${CHECK_FAILED_STEP_NAMES[@]}" >&2
    fi
}
trap finish_check EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

check_now_us() {
    # Read EPOCHREALTIME exactly once: it is a special variable whose value
    # changes on every expansion. Reading seconds and fraction separately can
    # combine two different instants at a second boundary and corrupt timings.
    local raw seconds fraction now_ns
    raw="${EPOCHREALTIME:-}"
    if [[ -n "$raw" && "$raw" == *.* ]]; then
        seconds="${raw%%.*}"
        fraction="${raw#*.}000000"
        fraction="${fraction:0:6}"
        CHECK_NOW_US="${seconds}${fraction}"
    else
        # GNU date fallback. Keep the first 16 digits (epoch seconds + usec)
        # without arithmetic on the full nanosecond timestamp.
        now_ns="$(date +%s%N)"
        if [[ "$now_ns" =~ ^[0-9]{19}$ ]]; then
            CHECK_NOW_US="${now_ns:0:16}"
        else
            seconds="$(date +%s)"
            CHECK_NOW_US="${seconds}000000"
        fi
    fi
}

run_test() {
    local script="$1" name="${1##*/}" show_success_output="${2:-false}" status start_us end_us elapsed_us
    CHECK_CURRENT=$((CHECK_CURRENT + 1))
    check_now_us
    start_us="$CHECK_NOW_US"
    if "$BASH" "$script" >"$CHECK_LOG" 2>&1; then
        CHECK_PASSED=$((CHECK_PASSED + 1))
        printf '[%03d/%03d] %sPASS%s %s\n' \
            "$CHECK_CURRENT" "$CHECK_TOTAL" "$CHECK_GREEN_OUT" "$CHECK_RESET_OUT" "$name"
        if [[ "$show_success_output" == "true" && -s "$CHECK_LOG" ]]; then
            sed 's/^/  /' "$CHECK_LOG"
        fi
    else
        status=$?
        CHECK_FAILED=$((CHECK_FAILED + 1))
        CHECK_FAILED_TEST_NAMES+=("$name (exit $status)")
        printf '[%03d/%03d] %sFAIL%s %s (exit %s) — continuing\n' \
            "$CHECK_CURRENT" "$CHECK_TOTAL" "$CHECK_RED_ERR" "$CHECK_RESET_ERR" "$name" "$status" >&2
        if [[ -s "$CHECK_LOG" ]]; then
            cat "$CHECK_LOG" >&2
        else
            printf '  (test produced no output)\n' >&2
        fi
    fi
    check_now_us
    end_us="$CHECK_NOW_US"
    elapsed_us=$((10#$end_us - 10#$start_us))
    ((elapsed_us < 0)) && elapsed_us=0
    printf '%s\t%s\n' "$elapsed_us" "$name" >>"$CHECK_TIMINGS_FILE"
}

run_step() {
    local name="$1"; shift
    local status
    CHECK_STEP_TOTAL=$((CHECK_STEP_TOTAL + 1))
    if "$@" >"$CHECK_LOG" 2>&1; then
        CHECK_STEP_PASSED=$((CHECK_STEP_PASSED + 1))
        printf '%s[STEP]%s %sPASS%s %s\n' \
            "$CHECK_CYAN_OUT" "$CHECK_RESET_OUT" "$CHECK_GREEN_OUT" "$CHECK_RESET_OUT" "$name"
    else
        status=$?
        CHECK_STEP_FAILED=$((CHECK_STEP_FAILED + 1))
        CHECK_FAILED_STEP_NAMES+=("$name (exit $status)")
        printf '%s[STEP]%s %sFAIL %s (exit %s) — continuing%s\n' \
            "$CHECK_CYAN_ERR" "$CHECK_RESET_ERR" "$CHECK_RED_ERR" "$name" "$status" "$CHECK_RESET_ERR" >&2
        if [[ -s "$CHECK_LOG" ]]; then
            cat "$CHECK_LOG" >&2
        else
            printf '  (step produced no output)\n' >&2
        fi
    fi
}
run_test "$ROOT/tests/runtime/test_env_source_fastpath.sh"
run_test "$ROOT/tests/runtime/test_env_project_root_builtin.sh"
run_test "$ROOT/tests/infrastructure/test_check_timing_report.sh"
run_test "$ROOT/tests/infrastructure/test_test_audit_inventory.sh"
run_test "$ROOT/tests/shared-ui/test_unused_move_arrow_primitive_removed.sh"
run_test "$ROOT/tests/shared-ui/test_bottom_shared_surface_z_order.sh"
run_test "$ROOT/tests/shared-ui/test_module_visibility_and_geometry_motion.sh"
run_test "$ROOT/tests/infrastructure/test_module_presentation_contract_qml_suite.sh"

# Notifications
QML_COUNT="$(find "$ROOT" -type f -name '*.qml' | wc -l | tr -d ' ')"
printf '%sCHECK%s: %s QML files, %s shell tests\n' \
    "$CHECK_CYAN_OUT" "$CHECK_RESET_OUT" "$QML_COUNT" "$CHECK_TOTAL"
run_test "$ROOT/tests/notifications/test_notifications_config_and_null_safety.sh"
run_test "$ROOT/tests/notifications/test_notifications_app_name_visibility.sh"
run_test "$ROOT/tests/notifications/test_notifications_timeout_units.sh"
run_test "$ROOT/tests/notifications/test_notifications_default_timeout.sh"
run_test "$ROOT/tests/notifications/test_notifications_background_timeout_indicator.sh"
run_test "$ROOT/tests/notifications/test_notifications_hover_timeout_pause.sh"
run_test "$ROOT/tests/notifications/test_notifications_timeout_scheduler.sh"
run_test "$ROOT/tests/notifications/test_notifications_progress_hint.sh"
run_test "$ROOT/tests/notifications/test_notifications_default_action_click.sh"
run_test "$ROOT/tests/notifications/test_notifications_sender_activation.sh"
run_test "$ROOT/tests/notifications/test_notifications_kwin_window_activation.sh"
run_test "$ROOT/tests/infrastructure/test_notifications_sender_activation_qml_suite.sh"
run_test "$ROOT/tests/notifications/test_notifications_text_copy_no_action_buttons.sh"
run_test "$ROOT/tests/notifications/test_notifications_text_keyboard_focus.sh"
run_test "$ROOT/tests/notifications/test_notifications_right_click_dismiss.sh"
run_test "$ROOT/tests/notifications/test_notifications_markup_links.sh"
run_test "$ROOT/tests/notifications/test_notifications_kde_html_tags.sh"
run_test "$ROOT/tests/notifications/test_notifications_span_markup.sh"
run_test "$ROOT/tests/notifications/test_notifications_literal_html_characters.sh"
run_test "$ROOT/tests/notifications/test_notifications_app_icon.sh"
run_test "$ROOT/tests/notifications/test_notifications_app_icon_fallback.sh"
run_test "$ROOT/tests/notifications/test_notifications_image_hint.sh"
run_test "$ROOT/tests/notifications/test_notifications_messenger_avatar.sh"
run_test "$ROOT/tests/notifications/test_notifications_square_image_leading_icon.sh"
run_test "$ROOT/tests/notifications/test_notifications_uniform_leading_visual.sh"
run_test "$ROOT/tests/notifications/test_notifications_module_frame_toggle.sh"
run_test "$ROOT/tests/notifications/test_notifications_invalid_body_image_fallback.sh"
run_test "$ROOT/tests/notifications/test_notifications_adaptive_body_height.sh"
run_test "$ROOT/tests/notifications/test_notifications_long_summary_wrap.sh"
run_test "$ROOT/tests/notifications/test_notifications_height_binding_loop.sh"
run_test "$ROOT/tests/notifications/test_notifications_empty_body_compact.sh"
run_test "$ROOT/tests/notifications/test_notifications_empty_summary_compact.sh"
run_test "$ROOT/tests/notifications/test_notifications_short_body_compact.sh"
run_test "$ROOT/tests/notifications/test_notifications_scrollable_queue.sh"
run_test "$ROOT/tests/notifications/test_notifications_hidden_queue_timeout.sh"
run_test "$ROOT/tests/notifications/test_notifications_animation_diagnostics_cleanup.sh"
run_test "$ROOT/tests/notifications/test_notifications_animation_closed_signal.sh"
run_test "$ROOT/tests/notifications/test_notifications_panel_mapping.sh"
run_test "$ROOT/tests/notifications/test_notifications_dnd_behavior_location.sh"
run_test "$ROOT/tests/notifications/test_notifications_known_applications_policy.sh"
run_test "$ROOT/tests/notifications/test_notifications_history_ui.sh"
run_test "$ROOT/tests/notifications/test_notifications_history_batching.sh"
run_test "$ROOT/tests/notifications/test_notifications_timer_retention.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_history_filter_popup_overlay_guard.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_history_filter_popup_scale_alignment.sh"
run_test "$ROOT/tests/notifications/test_notifications_history_limit_settings.sh"
run_test "$ROOT/tests/notifications/test_notifications_server_lifecycle.sh"
run_test "$ROOT/tests/notifications/test_notifications_kde_server_guidance.sh"
run_test "$ROOT/tests/notifications/test_notifications_dbus_reconnect_watchdog.sh"
run_test "$ROOT/tests/notifications/test_notifications_dbus_readiness.sh"
run_test "$ROOT/tests/notifications/test_notifications_lifecycle.sh"
run_test "$ROOT/tests/notifications/test_notifications_timer_integrated_recovery.sh"

# Launcher and CI/release checks
run_test "$ROOT/tests/launcher/test_launcher_integration.sh"
run_test "$ROOT/tests/launcher/test_launcher_async_warmup.sh"
run_test "$ROOT/tests/launcher/test_launcher_module_entry.sh"
run_test "$ROOT/tests/launcher/test_launcher_settings_folder_and_hint_panel.sh"
run_test "$ROOT/tests/launcher/test_launcher_apps_enter_activation.sh"
run_test "$ROOT/tests/launcher/test_launcher_action_prefix.sh"
run_test "$ROOT/tests/launcher/test_launcher_action_metadata.sh"
run_test "$ROOT/tests/launcher/test_launcher_custom_action_prefix.sh"
run_test "$ROOT/tests/launcher/test_launcher_custom_action_command_commit.sh"
run_test "$ROOT/tests/launcher/test_launcher_wallpaper_restore.sh"
run_test "$ROOT/tests/launcher/test_launcher_wallpaper_screen_identity.sh"
run_test "$ROOT/tests/launcher/test_launcher_wallpaper_directory_overrides_settings.sh"
run_test "$ROOT/tests/launcher/test_launcher_screen_resolution.sh"
run_test "$ROOT/tests/launcher/test_launcher_wallpaper_scripts.sh"
run_test "$ROOT/tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_launcher_screen_resolution_qml_suite.sh"
run_test "$ROOT/tests/launcher/test_launcher_dynamic_scheme_notifications.sh"
run_test "$ROOT/tests/launcher/test_launcher_preferences_hover.sh"
run_test "$ROOT/tests/launcher/test_launcher_tab_label_icon_customization.sh"
run_test "$ROOT/tests/launcher/test_launcher_appearance_settings.sh"
run_test "$ROOT/tests/launcher/test_launcher_animation_settings.sh"
run_test "$ROOT/tests/launcher/test_launcher_audit_contract.sh"
run_test "$ROOT/tests/launcher/test_launcher_vim_keybinds.sh"
run_test "$ROOT/tests/launcher/test_launcher_navigation_hints_visibility.sh"
run_test "$ROOT/tests/launcher/test_launcher_keyboard_selection_and_focus_recovery.sh"
run_test "$ROOT/tests/launcher/test_launcher_title_position_color.sh"
run_test "$ROOT/tests/launcher/test_launcher_text_style_unification.sh"
run_test "$ROOT/tests/launcher/test_launcher_explicit_frame_headings.sh"
run_test "$ROOT/tests/launcher/test_launcher_item_radius_and_search_clear.sh"
run_test "$ROOT/tests/launcher/test_launcher_async_focus_close_race.sh"
run_test "$ROOT/tests/launcher/test_launcher_async_search_race.sh"
run_test "$ROOT/tests/launcher/test_launcher_async_tab_data_races.sh"
run_test "$ROOT/tests/launcher/test_launcher_projects_highlight.sh"
run_test "$ROOT/tests/infrastructure/test_ci_test_coverage.sh"
run_test "$ROOT/tests/infrastructure/test_check_output_format.sh"
run_test "$ROOT/tests/infrastructure/test_check_continue_after_failure.sh"
run_test "$ROOT/tests/infrastructure/test_check_output_colors.sh"
run_test "$ROOT/tests/infrastructure/test_github_actions_ci_workflow.sh"
run_test "$ROOT/tests/infrastructure/test_github_release_cleanliness.sh"
run_test "$ROOT/tests/launcher/test_launcher_terminal_persistence.sh"
run_test "$ROOT/tests/launcher/test_launcher_run_history_load_race.sh"
run_test "$ROOT/tests/launcher/test_launcher_run_history_serial_writes.sh"

# Script entrypoints, Player, and CPU smoke checks
run_step "Bash syntax" bash -c 'set -o pipefail; find "$1/scripts" -type f ! -name "*.lua" ! -name "*.py" ! -name "*.awk" -print0 | while IFS= read -r -d "" f; do bash -n "$f"; done' _ "$ROOT"
run_step "AWK syntax" awk -f "$ROOT/scripts/system_monitor.d/network_connections_json.awk" /dev/null
run_test "$ROOT/tests/audio/test_cava_stream_filter_single_process.sh"
run_test "$ROOT/tests/audio/test_cava_shutdown_cleanup.sh"
run_test "$ROOT/tests/audio/test_cava_shutdown_stubborn_child.sh"
run_test "$ROOT/tests/audio/test_cava_model_cache.sh"
run_test "$ROOT/tests/audio/test_cava_settings_apply_lifecycle.sh"
run_test "$ROOT/tests/runtime/test_script_dir_builtin_fastpath.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_script_dir_builtin_fastpath.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_pid_temp_fastpath.sh"
run_test "$ROOT/tests/player/test_player_script_dir_builtin_fastpath.sh"
run_test "$ROOT/tests/player/test_player_silence_outline.sh"
run_test "$ROOT/tests/player/test_player_long_fallback_text_wrap.sh"
run_test "$ROOT/tests/player/test_player_silence_line_spacing.sh"
run_step "CPU JSON smoke" bash -c 'tmp="$(mktemp)"; trap "rm -f \"$tmp\"" EXIT; status=0; timeout 4s "$1/scripts/cpu_stats" >"$tmp" || status=$?; [[ "$status" -eq 0 || "$status" -eq 124 ]] || exit "$status"; head -n 1 "$tmp" | jq -e "(.cpu | type == \"array\") and has(\"ram\")" >/dev/null; head -n 1 "$tmp" | jq -r ".cpu | length" | xargs printf "%s cores\\n"' _ "$ROOT"
run_test "$ROOT/tests/storage/test_xdg_migration.sh"
run_test "$ROOT/tests/settings/test_profiles_separate_file.sh"
run_test "$ROOT/tests/settings/test_config_defaults_single_source.sh"
run_test "$ROOT/tests/mouse/test_configurable_mouse_actions.sh"
run_test "$ROOT/tests/settings/test_settings_color_field_focus_commit.sh"
run_test "$ROOT/tests/settings/test_settings_text_style_editor.sh"
run_test "$ROOT/tests/settings/test_settings_icon_style_editor.sh"
run_test "$ROOT/tests/settings/test_settings_icon_style_editor_module_contract.sh"
run_test "$ROOT/tests/infrastructure/test_settings_icon_style_editor_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_settings_description_markers_qml_suite.sh"
run_test "$ROOT/tests/settings/test_settings_text_style_outline_primitive.sh"
run_test "$ROOT/tests/settings/test_text_style_outline_shared_defaults.sh"
run_test "$ROOT/tests/settings/test_settings_text_style_fields_profile_sync.sh"
run_test "$ROOT/tests/settings/test_settings_text_style_revision_is_targeted.sh"
run_test "$ROOT/tests/settings/test_settings_text_group.sh"
run_test "$ROOT/tests/settings/test_settings_notifications_text_table.sh"
run_test "$ROOT/tests/settings/test_settings_notification_close_icon.sh"
run_test "$ROOT/tests/storage/test_storage_paths_command.sh"
run_test "$ROOT/tests/storage/test_storage_paths_safe_relocation.sh"
run_test "$ROOT/tests/storage/test_storage_gitignore_nested_paths.sh"
run_test "$ROOT/tests/storage/test_storage_cleanup.sh"
run_test "$ROOT/tests/storage/test_runtime_state_write_paths.sh"
run_test "$ROOT/tests/settings/test_settings_general_storage_paths_ui.sh"

# Calendar visibility, compositor surfaces, and animation behavior
run_test "$ROOT/tests/calendar/test_calendar_notes_concurrency.sh"
run_test "$ROOT/tests/calendar/test_calendar_notes_whitespace_fastpath.sh"
run_test "$ROOT/tests/calendar/test_calendar_notes_shared_service.sh"
run_test "$ROOT/tests/calendar/test_calendar_timer_schedule_integration.sh"
run_test "$ROOT/tests/calendar/test_calendar_date_refresh.sh"
run_test "$ROOT/tests/calendar/test_calendar_notes_custom_storage_path.sh"
run_test "$ROOT/tests/calendar/test_calendar_notes_reload.sh"
run_test "$ROOT/tests/calendar/test_calendar_hidden_window_input_region.sh"
run_test "$ROOT/tests/calendar/test_calendar_visibility_geometry.sh"
run_test "$ROOT/tests/calendar/test_calendar_networks_window_layer_order.sh"
run_test "$ROOT/tests/animation/test_animated_visibility_slide_exit.sh"
run_test "$ROOT/tests/animation/test_visibility_surfaces_none_no_compositor_fade.sh"
run_test "$ROOT/tests/animation/test_animated_visibility_hidden_state.sh"
run_test "$ROOT/tests/animation/test_animated_visibility_style_change.sh"
run_test "$ROOT/tests/animation/test_animation_profiles_and_shared_progress.sh"
run_test "$ROOT/tests/animation/test_animation_expressive_morph_integration.sh"
run_test "$ROOT/tests/calendar/test_calendar_cubic_bezier_overshoot.sh"
run_test "$ROOT/tests/animation/test_animation_expressive_component_expansion.sh"
run_test "$ROOT/tests/animation/test_animation_expressive_morph_expansion_2.sh"
run_test "$ROOT/tests/animation/test_animation_expressive_mopidy_content_expansion.sh"
run_test "$ROOT/tests/animation/test_animation_expressive_mopidy_top_panel_expansion.sh"
run_test "$ROOT/tests/animation/test_animation_spatial_scale_morph.sh"
run_test "$ROOT/tests/animation/test_animation_profile_visible_effects.sh"
run_test "$ROOT/tests/animation/test_animation_geometry_frozen_mid_transition.sh"
run_test "$ROOT/tests/animation/test_animation_reversal_uses_remaining_duration.sh"
run_test "$ROOT/tests/animation/test_animation_panel_instances_independent.sh"
run_test "$ROOT/tests/animation/test_animation_morph_geometry_interpolation.sh"
run_test "$ROOT/tests/settings/test_settings_visibility_cached_content.sh"
run_test "$ROOT/tests/animation/test_animated_visibility_module_none.sh"
run_test "$ROOT/tests/animation/test_animation_none_forces_zero_duration.sh"
run_test "$ROOT/tests/calendar/test_calendar_visibility_animation_duration.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_hidden_window_input_region.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_top_panel_hide_signal_connection.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_top_panel_component.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_stop_button_visibility.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_playlist_dialog_component.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_playlist_dialog_morph.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_playlist_dialog_accessibility.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_add_notice_morph.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_playlist_contents_component.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_playlist_track_full_title_tooltip.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_drag_handles_no_tooltip.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_full_title_tooltips_across_views.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_queue_row_components.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_tracklist_move_backend.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_playlist_move_backend.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_reorder_navigation_lock.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_queue_artist_line_morph.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_one_line_artist_separator.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_search_result_metadata_morph.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_artist_metadata_morph_batch.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_background_persistence.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_library_view_component.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_browse_folder_cover.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_shared_action_buttons.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_clear_queue_hover_color.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_file_filter.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_external_drop_backend.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_external_drop_text_style.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_browse_restore_last_folder.sh"

# Mopidy controls, metadata, and fast paths
run_step "Mopidy resume mock" "$BASH" "$ROOT/tests/mopidy/test_mopidy_resume_mock.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_resume_batch_poll.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_resume_transport_failure.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_shared_row_height.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_alignment_folder_navigation.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_tab_click_to_queue.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_tracklist_batched_parse.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_combined_status_poll.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_poll_generation_guard.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_shutdown_teardown.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_resume_poll_refresh.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_mixer_batched_get.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_fast_volume_mute.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_pulse_mute_fastpath.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_player_metadata_batched_parse.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_player_artist_fallback.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_track_album_folder_fallback.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_time_format_inline.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_remaining_time_sign.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_cover_key_builtin_parse.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_cache_dir_mkdir_fastpath.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_cover_timestamp_fastpath.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_cover_validation_single_pass.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_mouse_actions.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_modes.sh"
run_test "$ROOT/tests/system-monitor/test_graph_mode_lazy_instantiation.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_animation_frame_cap.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_animation_fps_setting.sh"
run_test "$ROOT/tests/audio/test_cava_hide_zero_bars.sh"
run_test "$ROOT/tests/audio/test_cava_appearance_settings.sh"
run_test "$ROOT/tests/audio/test_cava_outline_geometry.sh"
run_test "$ROOT/tests/infrastructure/test_cava_outline_color_migration_qml_suite.sh"
run_test "$ROOT/tests/audio/test_cava_silence_morph.sh"
run_test "$ROOT/tests/settings/test_settings_cava_hide_zero_bars_morph.sh"
run_test "$ROOT/tests/shared-ui/test_segment_bar_graph_primitive.sh"
run_test "$ROOT/tests/shared-ui/test_progress_track_primitive.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_bar_smoothing.sh"
run_test "$ROOT/tests/audio/test_audio_entrypoint_path_fastpath.sh"
run_test "$ROOT/tests/audio/test_audio_volume_builtin_parse.sh"
run_test "$ROOT/tests/audio/test_volume_poll_output_guard.sh"
run_test "$ROOT/tests/audio/test_volume_mute_toggle_stability.sh"
run_test "$ROOT/tests/audio/test_volume_mute_track_behavior.sh"
run_test "$ROOT/tests/audio/test_volume_icon_style_editor.sh"
run_test "$ROOT/tests/audio/test_volume_stream_optimistic_click.sh"
run_test "$ROOT/tests/audio/test_volume_right_click_stream_toggle.sh"
run_test "$ROOT/tests/audio/test_volume_mouse_actions_preserve_sliders.sh"
run_test "$ROOT/tests/audio/test_volume_stream_animation_settings.sh"
run_test "$ROOT/tests/audio/test_volume_stream_settings_morph.sh"
run_test "$ROOT/tests/audio/test_volume_stream_animation_duration_morph.sh"
run_test "$ROOT/tests/audio/test_volume_osd_presentation.sh"
run_test "$ROOT/tests/osd/test_osd_pipewire_integration.sh"
run_test "$ROOT/tests/osd/test_osd_timeout_indicator.sh"
run_test "$ROOT/tests/osd/test_osd_concurrent_presentations.sh"
run_test "$ROOT/tests/osd/test_osd_compact_mode.sh"
run_test "$ROOT/tests/osd/test_osd_independent_transition_directions.sh"
run_test "$ROOT/tests/osd/test_player_osd_fallback_icon_style.sh"
run_test "$ROOT/tests/player/test_player_osd_media.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_adaptive_presentation.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_icon_style_primitive.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_ram_direction.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_widget_lazy_layout.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_widget_single_poll.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_sample_window.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_stats_formula.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_sampling_inline_assignments.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_snapshot_no_per_core_subprocess.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_memory_consistency.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_accounting.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_pid_temp_fastpath.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_sample_inline_assignment.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_state_parse_builtin.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_graph_shutdown_cleanup.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_shutdown_cleanup.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_shutdown_cleanup.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_poll_generation_guard.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_loading_state.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_plasma_style.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_process_grouping.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_aggregate_sort_inline.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_cpu_aggregate_format_single_pass.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_ide_attribution.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_cpu_delta.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_bash_state_counter_read.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_system_load_percent.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_system_load_inline_assignment.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_aggregate_cpu_counter_inline.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_system_load_builtin_read.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_nonempty_snapshot.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_resource_capacity_ratios.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_capacity_builtin_parsing.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_capacity_inline_assignments.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_system_cpu_remainder.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_remainder_single_pass.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_remainder_settings.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_batch_formatting.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_combined_json_encode.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_direct_json_output.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_combined_cpu_ram_aggregation.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_map_reuse_aggregation.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_lazy_ide_cgroup.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_selective_aggregation.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_ram_only_snapshot.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_ram_only_streaming_fastpath.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_display_settings.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_bar_colors.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_typography_settings.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_settings_grouping.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_subheading_frames.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_value_column_width.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_value_column_width_single_pass.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_bar_geometry_settings.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_bar_settings_morph.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_headers_remainder_morph.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_adaptive_width.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_bar_overlay_stable_values.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_qml_delimiters.sh"

# Settings, profiles, resets, and Timer regressions
run_test "$ROOT/tests/shared-ui/test_hover_icon_button_primitive.sh"
run_test "$ROOT/tests/shared-ui/test_icon_button_keyboard_accessibility.sh"
run_test "$ROOT/tests/launcher/test_launcher_accessible_mode_and_wallpaper_controls.sh"
run_test "$ROOT/tests/settings/test_settings_animation_group_primitive.sh"
run_test "$ROOT/tests/settings/test_settings_dependent_controls_consistency.sh"
run_test "$ROOT/tests/settings/test_settings_label_primitive.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_settings_icon_order_drag_reorder.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_shared_icon_style_editor.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_browser_playlist_icon_style_editor.sh"
run_test "$ROOT/tests/infrastructure/test_mopidy_browser_playlist_icon_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_mopidy_external_drop_qml_suite.sh"
run_test "$ROOT/tests/timer/test_timer_action_icon_style_editor.sh"
run_test "$ROOT/tests/settings/test_settings_button_frame_hover.sh"
run_test "$ROOT/tests/shared-ui/test_drag_reorder_indicator_alignment.sh"
run_test "$ROOT/tests/shared-ui/test_drag_reorder_indicator_motion.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_drag_reorder_index_binding.sh"
run_test "$ROOT/tests/settings/test_settings_reset_button_primitive.sh"
run_test "$ROOT/tests/settings/test_settings_save_button_primitive.sh"
run_test "$ROOT/tests/settings/test_profile_delete_button_states.sh"
run_test "$ROOT/tests/settings/test_reset_buttons_hidden_without_profile.sh"
run_test "$ROOT/tests/settings/test_reset_button_change_tracking.sh"
run_test "$ROOT/tests/settings/test_reset_buttons_use_sparse_overrides.sh"
run_test "$ROOT/tests/settings/test_active_profile_groupbox_and_hidden_buttons.sh"
run_test "$ROOT/tests/launcher/test_launcher_background_and_settings_window_color.sh"
run_test "$ROOT/tests/settings/test_settings_window_smart_edit_frame.sh"
run_test "$ROOT/tests/settings/test_settings_modules_smart_edit_exit_layout.sh"
run_test "$ROOT/tests/settings/test_settings_tabs_customization.sh"
run_test "$ROOT/tests/settings/test_settings_tab_dirty_indicators.sh"
run_test "$ROOT/tests/notifications/test_notifications_geometry_smart_edit.sh"
run_test "$ROOT/tests/timer/test_timer_preset_button_primitive.sh"
run_test "$ROOT/tests/timer/test_timer_comment_adaptive_spacing.sh"
run_test "$ROOT/tests/timer/test_timer_comment_align_furthest.sh"
run_test "$ROOT/tests/timer/test_timer_json_escaping.sh"
run_test "$ROOT/tests/timer/test_timer_state_concurrency.sh"
run_test "$ROOT/tests/timer/test_timer_expiry_restart_delete_atomicity.sh"
run_test "$ROOT/tests/timer/test_timer_tempfile_permissions_fastpath.sh"
run_test "$ROOT/tests/timer/test_timer_lock_releases_on_fd_close.sh"
run_test "$ROOT/tests/timer/test_timer_daemon_boottime_clock.sh"
run_test "$ROOT/tests/timer/test_timer_monotonic_clock.sh"
run_test "$ROOT/tests/timer/test_timer_daemon_restart_supervision.sh"
run_test "$ROOT/tests/timer/test_timer_schedule_store_and_validation.sh"
run_test "$ROOT/tests/timer/test_timer_schedule_due_idempotency.sh"
run_test "$ROOT/tests/timer/test_timer_schedule_snapshot_fastpath.sh"
run_test "$ROOT/tests/timer/test_timer_schedule_settings_ui.sh"
run_test "$ROOT/tests/timer/test_timer_daemon_array_inline.sh"
run_test "$ROOT/tests/timer/test_timer_daemon_idle_lock_fastpath.sh"
run_test "$ROOT/tests/timer/test_timer_daemon_inline_entry.sh"
run_test "$ROOT/tests/timer/test_timer_batch_snapshot_lock.sh"
run_test "$ROOT/tests/timer/test_timer_format_time_inline.sh"
run_test "$ROOT/tests/timer/test_timer_script_dir_builtin_fastpath.sh"
run_test "$ROOT/tests/timer/test_timer_shift_wheel_adjustment.sh"
run_test "$ROOT/tests/timer/test_timer_set_duration_restarts_interval_accumulates_total.sh"
run_test "$ROOT/tests/timer/test_timer_duration_editor_ui.sh"
run_test "$ROOT/tests/weather/test_weather_secret_storage.sh"
run_test "$ROOT/tests/gmail/test_gmail_backend.sh"
run_test "$ROOT/tests/settings/test_settings_atomic_write.sh"
run_test "$ROOT/tests/settings/test_settings_noop_write_suppression.sh"
run_test "$ROOT/tests/settings/test_settings_ui_snapshot_preserves_external_token.sh"
run_test "$ROOT/tests/settings/test_settings_ui_snapshot_preserves_unknown_fields.sh"
run_test "$ROOT/tests/settings/test_settings_profile_overlay_file_pruning.sh"
run_test "$ROOT/tests/settings/test_settings_ui_snapshot_concurrent_external_token.sh"
run_test "$ROOT/tests/settings/test_settings_mixed_writer_recovery_stress.sh"
run_test "$ROOT/tests/storage/test_persistent_write_cadence.sh"
run_test "$ROOT/tests/storage/test_persistent_lock_reads_do_not_write.sh"
run_test "$ROOT/tests/settings/test_settings_corrupt_file_recovery.sh"
run_test "$ROOT/tests/settings/test_settings_backup_tracks_latest_commit.sh"
run_test "$ROOT/tests/settings/test_settings_profile_transaction_crash_recovery.sh"
run_test "$ROOT/tests/timer/test_timer_alarm_button_primitive.sh"
run_test "$ROOT/tests/timer/test_timer_alarm_time_controls.sh"
run_test "$ROOT/tests/timer/test_timer_options_action_button_primitive.sh"
run_test "$ROOT/tests/timer/test_timer_random_color_ranges.sh"
run_test "$ROOT/tests/timer/test_timer_manual_color_set.sh"
run_test "$ROOT/tests/timer/test_timer_options_popup_focus_and_comment_input.sh"
run_test "$ROOT/tests/timer/test_timer_options_selection_state.sh"
run_test "$ROOT/tests/timer/test_timer_options_animation_lifecycle.sh"
run_test "$ROOT/tests/timer/test_timer_options_vertical_anchor.sh"
run_test "$ROOT/tests/timer/test_timer_options_animation_style_consistency.sh"
run_test "$ROOT/tests/timer/test_timer_options_bidirectional_animation.sh"
run_test "$ROOT/tests/timer/test_timer_options_none_avoids_surface_fade.sh"
run_test "$ROOT/tests/timer/test_timer_options_slide_exit_hides_card.sh"
run_test "$ROOT/tests/timer/test_timer_options_slide_collapse_close.sh"
run_test "$ROOT/tests/timer/test_timer_options_slide_uses_clipped_viewport.sh"
run_test "$ROOT/tests/timer/test_timer_options_symmetric_slide_entry.sh"
run_test "$ROOT/tests/calendar/test_calendar_navigation_button_primitive.sh"
run_test "$ROOT/tests/calendar/test_calendar_hover_feedback.sh"
run_test "$ROOT/tests/calendar/test_calendar_past_days_color.sh"
run_test "$ROOT/tests/calendar/test_calendar_past_days_color_morph.sh"
run_test "$ROOT/tests/calendar/test_calendar_adjacent_month_days.sh"
run_test "$ROOT/tests/calendar/test_calendar_weekend_color_and_marks.sh"
run_test "$ROOT/tests/calendar/test_calendar_text_settings.sh"
run_test "$ROOT/tests/calendar/test_calendar_adaptive_presentation.sh"
run_test "$ROOT/tests/calendar/test_calendar_explicit_frame_headings.sh"
run_test "$ROOT/tests/calendar/test_calendar_note_buttons_shared_primitive.sh"
run_test "$ROOT/tests/calendar/test_calendar_note_view_read_only.sh"
run_test "$ROOT/tests/calendar/test_calendar_note_marker_icon_primitive.sh"
run_test "$ROOT/tests/calendar/test_calendar_note_overlay_morph.sh"
run_test "$ROOT/tests/calendar/test_calendar_close_closes_note_overlay.sh"
run_test "$ROOT/tests/audio/test_media_controls_shared_button_primitives.sh"
run_test "$ROOT/tests/player/test_mpv_snapshot_capture.sh"
run_test "$ROOT/tests/player/test_mpv_snapshot_lookup_inline.sh"
run_test "$ROOT/tests/player/test_mpv_snapshot_age_fastpath.sh"
run_test "$ROOT/tests/player/test_mpv_metadata_batched_parse.sh"
run_test "$ROOT/tests/weather/test_weather_placeholder_shared_button.sh"
run_test "$ROOT/tests/weather/test_weather_placeholder_text_style_table.sh"
run_test "$ROOT/tests/weather/test_weather_placeholder_morph.sh"
run_test "$ROOT/tests/weather/test_weather_cache_fast_path.sh"
run_test "$ROOT/tests/weather/test_weather_cached_poll_process_fastpath.sh"
run_test "$ROOT/tests/weather/test_weather_entrypoint_builtin_assignments.sh"
run_test "$ROOT/tests/weather/test_weather_tempfile_permissions_fastpath.sh"
run_test "$ROOT/tests/weather/test_weather_single_pass_response_validation.sh"
run_test "$ROOT/tests/weather/test_weather_response_size_limit.sh"
run_test "$ROOT/tests/weather/test_weather_endpoint_cache_shape_validation.sh"
run_test "$ROOT/tests/weather/test_weather_single_document_validation.sh"
run_test "$ROOT/tests/weather/test_weather_ttl_environment_validation.sh"
run_test "$ROOT/tests/weather/test_weather_curl_timeout_environment_validation.sh"
run_test "$ROOT/tests/weather/test_weather_attempt_timestamp_validation.sh"
run_test "$ROOT/tests/weather/test_weather_attempt_marker_single_line_validation.sh"
run_test "$ROOT/tests/weather/test_weather_token_not_in_curl_args.sh"
run_test "$ROOT/tests/weather/test_weather_shutdown_cleanup.sh"
run_test "$ROOT/tests/weather/test_weather_shutdown_stubborn_child.sh"
run_test "$ROOT/tests/weather/test_weather_shutdown_waiting_lock.sh"
run_test "$ROOT/tests/weather/test_weather_secret_single_document_validation.sh"
run_test "$ROOT/tests/weather/test_weather_script_dir_builtin_fastpath.sh"
run_test "$ROOT/tests/weather/test_weather_stale_cache_fallback.sh"
run_test "$ROOT/tests/weather/test_weather_request_concurrency.sh"
run_test "$ROOT/tests/weather/test_weather_forecast_item_component.sh"
run_test "$ROOT/tests/weather/test_weather_forecast_text_style_table.sh"
run_test "$ROOT/tests/weather/test_weather_forecast_live_morph.sh"
run_test "$ROOT/tests/weather/test_weather_hourly_scroll.sh"
run_test "$ROOT/tests/weather/test_weather_hourly_morph.sh"
run_test "$ROOT/tests/weather/test_weather_list_adaptive_presentation.sh"
run_test "$ROOT/tests/weather/test_weather_wind_direction_icons.sh"
run_test "$ROOT/tests/weather/test_weather_settings_cleanup.sh"
run_test "$ROOT/tests/weather/test_weather_fallback_settings_contract.sh"
run_test "$ROOT/tests/weather/test_weather_openmeteo_fallback.sh"
run_test "$ROOT/tests/settings/test_settings_profile_weather_controls.sh"
run_test "$ROOT/tests/weather/test_weather_explicit_frame_headings.sh"
run_test "$ROOT/tests/weather/test_weather_general_token_refresh_groups.sh"
run_test "$ROOT/tests/timer/test_timer_icons_explicit_frame_heading.sh"
run_test "$ROOT/tests/timer/test_timer_icon_visibility_settings.sh"
run_test "$ROOT/tests/timer/test_timer_icon_morph.sh"
run_test "$ROOT/tests/timer/test_timer_rows_morph.sh"
run_test "$ROOT/tests/timer/test_timer_animation_settings.sh"
run_test "$ROOT/tests/timer/test_timer_adaptive_presentation.sh"
run_test "$ROOT/tests/timer/test_timer_button_animation_controls_independent.sh"
run_test "$ROOT/tests/timer/test_timer_elapsed_display_settings.sh"
run_test "$ROOT/tests/timer/test_timer_finished_title_text_style.sh"
run_test "$ROOT/tests/timer/test_timer_finished_title_color_mode.sh"
run_test "$ROOT/tests/timer/test_timer_finished_notification_mode.sh"
run_test "$ROOT/tests/infrastructure/test_timer_finished_notification_qml_suite.sh"
run_test "$ROOT/tests/timer/test_timer_remaining_progress.sh"
run_test "$ROOT/tests/timer/test_timer_notification_server_lifecycle.sh"
run_test "$ROOT/tests/timer/test_timer_notification_multi_timer_recovery.sh"
run_test "$ROOT/tests/timer/test_timer_notification_dispatch_backpressure.sh"
run_test "$ROOT/tests/weather/test_weather_icon_x_setting.sh"
run_test "$ROOT/tests/weather/test_weather_placeholder_navigation_icon_color_attribution.sh"
run_test "$ROOT/tests/weather/test_weather_now_block_layout.sh"
run_test "$ROOT/tests/weather/test_weather_now_text_style_table.sh"
run_test "$ROOT/tests/weather/test_weather_now_adaptive_presentation.sh"
run_test "$ROOT/tests/weather/test_weather_now_temperature_vertical_center.sh"
run_test "$ROOT/tests/system-monitor/test_network_stat_row_component.sh"
run_test "$ROOT/tests/system-monitor/test_network_stat_morph_batch.sh"
run_test "$ROOT/tests/system-monitor/test_network_settings_layout_refactor.sh"
run_test "$ROOT/tests/system-monitor/test_network_icon_style_editor.sh"
run_test "$ROOT/tests/settings/test_settings_sort_order_primitive.sh"
run_test "$ROOT/tests/settings/test_module_bottom_order_persistence.sh"
run_test "$ROOT/tests/settings/test_modules_inactive_appearance.sh"
run_test "$ROOT/tests/settings/test_settings_redundant_field_tooltips.sh"
run_test "$ROOT/tests/infrastructure/test_bottom_module_z_order_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_screen_topology_recovery_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_network_sort_order_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_network_icon_y_independence_qml_suite.sh"
run_test "$ROOT/tests/shared-ui/test_drag_reorder_row_drop_target.sh"
run_test "$ROOT/tests/system-monitor/test_networks_selector_popup_link.sh"
run_test "$ROOT/tests/system-monitor/test_network_connection_row_entry_morph.sh"
run_test "$ROOT/tests/system-monitor/test_network_animation_settings.sh"
run_test "$ROOT/tests/audio/test_cava_animation_settings.sh"
run_test "$ROOT/tests/calendar/test_calendar_animation_settings.sh"
run_test "$ROOT/tests/system-monitor/test_cpu_animation_settings.sh"
run_test "$ROOT/tests/system-monitor/test_networks_row_height_binding.sh"
run_test "$ROOT/tests/system-monitor/test_networks_stable_model_exit_morph.sh"
run_test "$ROOT/tests/system-monitor/test_networks_row_transition_completion.sh"
run_test "$ROOT/tests/system-monitor/test_networks_model_owned_exit_progress.sh"
run_test "$ROOT/tests/system-monitor/test_networks_delegate_local_transition_lifecycle.sh"
run_test "$ROOT/tests/system-monitor/test_networks_row_exit_geometry_morph.sh"
run_test "$ROOT/tests/system-monitor/test_networks_connection_layout_morph.sh"
run_test "$ROOT/tests/system-monitor/test_networks_blur_background.sh"
run_test "$ROOT/tests/system-monitor/test_networks_visibility_geometry.sh"
run_test "$ROOT/tests/settings/test_settings_font_field_primitive.sh"
run_test "$ROOT/tests/settings/test_settings_font_fields_migrated.sh"
run_test "$ROOT/tests/settings/test_settings_tabs_active_fill_inset.sh"
run_test "$ROOT/tests/settings/test_settings_active_tab_style.sh"
run_test "$ROOT/tests/settings/test_settings_controls_transparent_surfaces.sh"
run_test "$ROOT/tests/shared-ui/test_modules_save_reset_headers_hidden.sh"
run_test "$ROOT/tests/settings/test_settings_group_frame_legend.sh"
run_test "$ROOT/tests/settings/test_settings_description_toggle.sh"
run_test "$ROOT/tests/settings/test_settings_description_only_groups.sh"
run_test "$ROOT/tests/settings/test_settings_search_ui.sh"
run_test "$ROOT/tests/settings/test_settings_search_controller_extraction.sh"
run_test "$ROOT/tests/settings/test_settings_search_highlight_primitive.sh"
run_test "$ROOT/tests/infrastructure/test_settings_tooltip_primitive_qml_suite.sh"
run_test "$ROOT/tests/settings/test_settings_search_no_matches_status.sh"
run_test "$ROOT/tests/settings/test_settings_search_shortcut_lifecycle.sh"
run_test "$ROOT/tests/settings/test_settings_search_options_group_animation.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_volume_parser.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_format_bytes.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_batch_byte_formatter.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_connections.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_connections_inline_status.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_connections_cache_fast_path.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_connections_lock_fast_path.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_connections_single_file_cache.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_connections_pid_temp.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_timeout_overlap.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_shutdown_cleanup.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_stat_baseline.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_stat_baseline_locked_fastpath.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_stat_json_flags_builtin.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_stat_totals_temp_reuse.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_totals_persistence.sh"
run_test "$ROOT/tests/system-monitor/test_network_interface_accounting_diagnostic.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_state_concurrency.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_tempfile_chmod_redundancy.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_resilient_output.sh"
run_test "$ROOT/tests/shared-ui/test_module_frame_primitive.sh"
run_test "$ROOT/tests/settings/test_settings_schema_audit.sh"
run_test "$ROOT/tests/settings/test_settings_persistence_field_coverage.sh"
run_test "$ROOT/tests/settings/test_settings_contextual_heading.sh"
run_test "$ROOT/tests/settings/test_settings_duplicate_update_intervals.sh"
run_test "$ROOT/tests/settings/test_settings_network_persistent_totals_setting.sh"
run_test "$ROOT/tests/settings/test_settings_section_placement.sh"
run_test "$ROOT/tests/settings/test_settings_page_host_extraction.sh"
run_test "$ROOT/tests/settings/test_settings_page_content_extraction.sh"
run_test "$ROOT/tests/settings/test_settings_navigation_controller_extraction.sh"
run_test "$ROOT/tests/settings/test_settings_navigation_component_extraction.sh"
run_test "$ROOT/tests/settings/test_settings_composite_pages_extraction.sh"
run_test "$ROOT/tests/settings/test_settings_calendar_timer_options_weather_refinements.sh"
run_test "$ROOT/tests/settings/test_settings_profiles_reset_all_visibility_and_weather_comfort_single_y.sh"
run_test "$ROOT/tests/settings/test_settings_frame_consistency.sh"
run_test "$ROOT/tests/settings/test_settings_modules_themes_framed_headings.sh"
run_test "$ROOT/tests/settings/test_settings_theme_editor_framed_groups.sh"
run_test "$ROOT/tests/settings/test_settings_theme_editor_compact_spacing_and_empty_animation_frames.sh"
run_test "$ROOT/tests/infrastructure/test_settings_theme_palette_qml_suite.sh"
run_test "$ROOT/tests/settings/test_settings_group_fieldset_legend.sh"
run_test "$ROOT/tests/settings/test_settings_concise_headings.sh"
run_test "$ROOT/tests/settings/test_profiles_general_subtab.sh"
run_test "$ROOT/tests/settings/test_settings_label_spacing_and_timer_icon_reorder.sh"
run_test "$ROOT/tests/settings/test_settings_input_label_vertical_alignment.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_time_settings_duplicates.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_explicit_frame_headings.sh"
run_test "$ROOT/tests/settings/test_settings_mopidy_text_table.sh"
run_test "$ROOT/tests/settings/test_settings_player_text_table.sh"
run_test "$ROOT/tests/settings/test_settings_player_icon_style_editor.sh"
run_test "$ROOT/tests/settings/test_settings_top_apps_network_text_table.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_animation_settings.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_morph_expansions_batch.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_top_panel_optional_metadata_morph.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_queue_optional_controls_morph_batch.sh"
run_test "$ROOT/tests/mopidy/test_mopidy_sticky_album_header_occlusion.sh"
run_test "$ROOT/tests/player/test_mpris_artwork_download_reliability.sh"
run_test "$ROOT/tests/player/test_mpris_artwork_cache_hit_skip_mkdir.sh"
run_test "$ROOT/tests/player/test_mpris_artwork_player_selection.sh"
run_test "$ROOT/tests/player/test_mpris_spotify_browser_artwork.sh"
run_test "$ROOT/tests/player/test_mpris_spotify_browser_artwork_fallback.sh"
run_test "$ROOT/tests/player/test_mpris_metadata_string_preservation.sh"
run_test "$ROOT/tests/player/test_player_json_serialization_builtin.sh"
run_test "$ROOT/tests/player/test_mpris_player_list_cache.sh"
run_test "$ROOT/tests/player/test_jitsi_browser_title_fallback.sh"
run_test "$ROOT/tests/player/test_jitsi_active_call_priority.sh"
run_test "$ROOT/tests/player/test_mpris_browser_metadata_prefetch_reuse.sh"
run_test "$ROOT/tests/launcher/test_launcher_cross_search_and_pass_enter.sh"
run_test "$ROOT/tests/launcher/test_launcher_missing_icon_fallback.sh"
run_test "$ROOT/tests/player/test_player_animation_settings.sh"
run_test "$ROOT/tests/player/test_player_next_button_morph.sh"
run_test "$ROOT/tests/player/test_player_progress_settings_placement.sh"
run_test "$ROOT/tests/player/test_player_progress_morph.sh"
run_test "$ROOT/tests/player/test_player_progress_live_morph.sh"
run_test "$ROOT/tests/player/test_player_text_outline_color_morph.sh"
run_test "$ROOT/tests/player/test_player_metadata_outline_width.sh"
run_test "$ROOT/tests/player/test_player_metadata_live_morph.sh"
run_test "$ROOT/tests/player/test_player_adaptive_presentation.sh"
run_test "$ROOT/tests/player/test_player_per_backend_cover_visibility.sh"
run_test "$ROOT/tests/weather/test_weather_animation_settings.sh"
run_test "$ROOT/tests/weather/test_weather_comfort_outline.sh"
run_test "$ROOT/tests/weather/test_weather_comfort_live_morph.sh"
run_test "$ROOT/tests/weather/test_weather_now_live_data_morph.sh"
run_test "$ROOT/tests/weather/test_weather_comfort_outline_settings.sh"
run_test "$ROOT/tests/settings/test_settings_theme_expanded_list.sh"
run_test "$ROOT/tests/settings/test_settings_weather_wind_direction_morph.sh"
run_test "$ROOT/tests/player/test_deadbeef_backend_regression.sh"
run_test "$ROOT/tests/player/test_deadbeef_empty_metadata_fallback.sh"
run_test "$ROOT/tests/player/test_deadbeef_missing_artist_label.sh"
run_test "$ROOT/tests/player/test_deadbeef_seek_backend_route.sh"
run_test "$ROOT/tests/player/test_player_backend_fallback_on_invalid_deadbeef.sh"
run_test "$ROOT/tests/player/test_player_backend_fallback_on_invalid_metadata.sh"
run_test "$ROOT/tests/player/test_player_empty_metadata_fallback.sh"
run_test "$ROOT/tests/player/test_player_active_backend_display_names.sh"
run_test "$ROOT/tests/player/test_playerctl_default_fallback.sh"
run_test "$ROOT/tests/time/test_time_widget_adaptive_presentation.sh"
run_test "$ROOT/tests/time/test_time_widget_settings_toggle.sh"
run_test "$ROOT/tests/settings/test_settings_profile_scoped_save_ui.sh"
run_test "$ROOT/tests/settings/test_bar_group_dirty_scopes.sh"
run_test "$ROOT/tests/settings/test_reset_visibility_reactivity.sh"
run_test "$ROOT/tests/settings/test_settings_clock_text_table.sh"
run_test "$ROOT/tests/settings/test_settings_profile_controller_extraction.sh"
run_test "$ROOT/tests/timer/test_timer_random_color_custom_morph.sh"
run_test "$ROOT/tests/timer/test_timer_finished_image_options_morph.sh"
run_test "$ROOT/tests/settings/test_settings_timer_weather_color_choice_morph_batch.sh"
run_test "$ROOT/tests/settings/test_settings_theme_editor_morph_batch.sh"
run_test "$ROOT/tests/notifications/test_notifications_server_stage1.sh"

run_test "$ROOT/tests/launcher/test_launcher_keyboard_layout_search.sh"
run_test "$ROOT/tests/launcher/test_launcher_app_catalog_refresh.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_overview_panel.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_escape_window_shortcut.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_visibility_geometry_cache.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_corner_settings_button.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_notification_history_header_actions.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_audit_contract.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_lead_span_adaptation.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_text_style_unification.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_qml_unique_properties.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_settings_button_focus.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_smart_layout_edit.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_shared_geometry.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_external_spacing_scrollbar.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_passive_cards.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_notifications_dnd.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_network_balance.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_weather_balance.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_compact_composition.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_compact_system_details.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_compact_system_top_app_value.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_compact_network_details.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_compact_media_playback_state.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_media_playback_toggle.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_media_seek.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_media_long_title_layout.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_media_seek_accessibility.sh"
run_test "$ROOT/tests/player/test_player_collect_all_sources.sh"
run_test "$ROOT/tests/player/test_player_backend_command_timeouts.sh"
run_test "$ROOT/tests/player/test_player_control_command_timeouts.sh"
run_test "$ROOT/tests/player/test_player_seek_backend_route.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_wide_compact_weather_icon_fallback.sh"
run_test "$ROOT/tests/dashboard/test_dashboard_expanded_weather_icon_fallback.sh"

# Settings navigation redesign baseline and agreed interaction contract.
run_test "$ROOT/tests/settings/test_settings_navigation_folder_primitive.sh"
run_test "$ROOT/tests/settings/test_settings_navigation_folder_card.sh"
run_test "$ROOT/tests/settings/test_settings_navigation_folder_surface_animation_bounds.sh"
run_test "$ROOT/tests/settings/test_settings_navigation_editor_visual_polish.sh"
run_test "$ROOT/tests/settings/test_settings_horizontal_subtab_persistent_selection.sh"
run_test "$ROOT/tests/settings/test_settings_navigation_simultaneous_selection_highlight.sh"
run_test "$ROOT/tests/settings/test_settings_focus_restore_page_transitions.sh"
run_test "$ROOT/tests/settings/test_settings_narrow_window_navigation.sh"

# Global UI geometry and typography scaling.
run_test "$ROOT/tests/appearance/test_global_ui_font_scaling.sh"
run_test "$ROOT/tests/appearance/test_global_ui_geometry_scaling.sh"
run_test "$ROOT/tests/settings/test_settings_combo_popup_scale_typography.sh"
run_test "$ROOT/tests/appearance/test_scaling_overlay_inventory.sh"

# Global appearance controls for shared corners and border categories.
run_test "$ROOT/tests/appearance/test_global_appearance_custom_surface_coverage.sh"
run_test "$ROOT/tests/appearance/test_global_appearance_remaining_surface_radius.sh"



# Global appearance border-category audit.
run_test "$ROOT/tests/appearance/test_global_border_category_audit.sh"

# Settings group frames follow the shared configurable border thickness.
run_test "$ROOT/tests/settings/test_settings_group_global_border_thickness.sh"

# Power window is a separate shell surface with confirmed system actions and a KDE hotkey.
run_test "$ROOT/tests/hotkeys/test_power_window_surface.sh"
run_test "$ROOT/tests/hotkeys/test_power_window_surface_transition_matrix.sh"
run_test "$ROOT/tests/hotkeys/test_power_window_action_preferences.sh"
run_test "$ROOT/tests/hotkeys/test_power_window_visibility_animation.sh"
run_test "$ROOT/tests/hotkeys/test_power_window_layout_animation.sh"
run_test "$ROOT/tests/hotkeys/test_power_window_live_profile_updates.sh"
run_test "$ROOT/tests/hotkeys/test_power_window_profile_compatibility.sh"
run_test "$ROOT/tests/infrastructure/test_power_window_release_preflight.sh"

# Keyboard shortcut inventory and compositor-backend boundary audit.
run_test "$ROOT/tests/hotkeys/test_hotkey_inventory.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_backend_audit.sh"
run_test "$ROOT/tests/infrastructure/test_qml_delimiter_balance_hotkey_launcher.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_manager_routing.sh"
run_test "$ROOT/tests/hotkeys/test_settings_escape_close_routing.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_local_timer_ids.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_lifecycle_teardown.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_monitor_single_flight.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_restart_owner_guard.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_idempotent_registration.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_status_ui_visibility.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_idle_sync_policy.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_unavailable_binding_updates.sh"
run_test "$ROOT/tests/hotkeys/test_hotkey_kde_sync_timeout.sh"
run_test "$ROOT/tests/settings/test_settings_hotkeys_profile_integration.sh"
run_test "$ROOT/tests/settings/test_settings_power_window_page.sh"
run_test "$ROOT/tests/settings/test_settings_hotkey_binding_label_layout.sh"
run_test "$ROOT/tests/settings/test_settings_hotkey_editor_primitive.sh"

# Settings architecture contracts are checked directly against current code.
run_test "$ROOT/tests/settings/test_settings_architecture_contracts.sh"

# Dynamic Settings controls retain identity across reorder/list changes.

# Stable Settings pages, search subtab metadata and Save/Reset scopes stay aligned.

# Settings pages retain their page/subtab structure and shared layout controls.

# Shared Settings primitives retain distinct responsibilities and common contracts.
run_test "$ROOT/tests/settings/test_settings_primitives_contract.sh"

# General profile controls and lifecycle belong to the General page component.
run_test "$ROOT/tests/settings/test_settings_profiles_section_ownership.sh"

# Profile actions, navigation cleanup and Reset All remain safe across repeated General page visits.

# The Notifications DND/history route is isolated from the main Notifications settings section.

# General and Notifications extractions keep page routing, search, scopes, focus and scale contracts.

# Settings architecture baseline remains aligned with its live registry and QML structure.

# README files remain product-focused, bilingual and free of development history.
run_test "$ROOT/tests/infrastructure/test_readme_product_content.sh"

# Test registry and runner finalization stay consistent.
run_test "$ROOT/tests/infrastructure/test_check_test_inventory_consistency.sh"

# Network Upload/Download controls keep independent icon, offset, color, order and profile scopes.

# Dashboard's all-player polling is unnecessary while its Media card is hidden.
run_test "$ROOT/tests/player/test_player_dashboard_media_poll_gate.sh"
run_test "$ROOT/tests/player/test_player_poll_generation_guard.sh"
run_test "$ROOT/tests/player/test_player_snapshot_separates_playback_clock.sh"
run_test "$ROOT/tests/player/test_player_shutdown_teardown.sh"

# Player polling, independent Network directions and Clock positioning stay covered.
run_test "$ROOT/tests/system-monitor/test_network_clock_player_integration.sh"

# Edited Network, Clock and Player QML sources keep balanced syntax delimiters.
run_test "$ROOT/tests/infrastructure/test_qml_delimiter_balance.sh"
run_test "$ROOT/tests/infrastructure/test_qml_tokenizer.sh"
run_test "$ROOT/tests/infrastructure/test_qml_scope_walker.sh"
run_test "$ROOT/tests/infrastructure/test_qml_member_collector.sh"
run_test "$ROOT/tests/infrastructure/test_qml_member_corpus.sh"
run_test "$ROOT/tests/infrastructure/test_qml_duplicate_scan.sh"
run_test "$ROOT/tests/infrastructure/test_qml_duplicate_scan_report_only.sh" true
run_test "$ROOT/tests/infrastructure/test_qml_attached_handler_audit.sh"
run_test "$ROOT/tests/infrastructure/test_qml_duplicate_scan_cross_module_audit.sh"
run_test "$ROOT/tests/infrastructure/test_shared_text_outline_rendering.sh"
run_test "$ROOT/tests/infrastructure/test_shared_text_outline_rendering_qml_suite.sh"

run_test "$ROOT/tests/infrastructure/test_check_runner_finalization_order.sh"

run_test "$ROOT/tests/hotkeys/test_hotkey_kde_stage_contract.sh"

# Opt-in System Monitor benchmark keeps collector modes and isolated-state reporting stable.
run_test "$ROOT/tests/system-monitor/test_system_monitor_benchmark_tool.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_benchmark_environment_report.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_benchmark_pressure_context.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_cpu_profile.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_combined_profile.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_ram_profile.sh"
run_test "$ROOT/tests/system-monitor/test_quickshell_runtime_profiler.sh"
run_test "$ROOT/tests/system-monitor/test_diagnostic_clock_compat.sh"
run_test "$ROOT/tests/system-monitor/test_top_apps_process_scan_fastpath.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_collector_profiling.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_volume_collector_profiling.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_cache_cadence.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_cache_ttl_boundary.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_network_cache_clock_rollback.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_performance_contract.sh"
run_test "$ROOT/tests/system-monitor/test_system_monitor_default_cadence.sh"

# QML functional suites run through the shared Quickshell test harness.
run_test "$ROOT/tests/infrastructure/test_quickshell_qml_runtime.sh"
run_test "$ROOT/tests/infrastructure/test_quickshell_qml_lifecycle.sh"
run_test "$ROOT/tests/infrastructure/test_shell_service_startup_singletons.sh"
run_test "$ROOT/tests/infrastructure/test_settings_apply_transaction_services.sh"
run_test "$ROOT/tests/infrastructure/test_multi_service_shutdown_teardown.sh"
run_test "$ROOT/tests/infrastructure/test_service_lifecycle_coverage_matrix.sh"


# General QML runner safeguards and standalone Settings Search suites.
run_test "$ROOT/tests/infrastructure/test_quickshell_runtime_requirement.sh"
run_test "$ROOT/tests/infrastructure/test_quickshell_qml_root_staging.sh"
run_test "$ROOT/tests/infrastructure/test_settings_search_qml_suites.sh"
run_test "$ROOT/tests/infrastructure/test_settings_profile_dirty_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_settings_subtab_dirty_scope_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_weather_provider_selection_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_settings_navigation_order_qml_suites.sh"
run_test "$ROOT/tests/infrastructure/test_player_time_padding_migration_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_osd_transition_apply_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_settings_text_style_global_refresh_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_settings_accessibility_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_modules_reset_scope_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_settings_save_reset_scope_registry_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_settings_total_reset_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_calendar_date_refresh_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_calendar_notes_reload_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_calendar_timer_events_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_timer_alarm_time_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_timer_daemon_restart_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_timer_remaining_progress_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_timer_options_selection_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_timer_notification_dispatch_qml_suite.sh"
run_test "$ROOT/tests/infrastructure/test_notifications_timer_integrated_qml_suite.sh"

run_test "$ROOT/tests/bar/test_bar_keyboard_layout.sh"
run_test "$ROOT/tests/bar/test_bar_updates.sh"
run_test "$ROOT/tests/bar/test_bar_settings_profile.sh"
run_test "$ROOT/tests/bar/test_bar_plasma_access.sh"
run_test "$ROOT/tests/bar/test_bar_application_activation.sh"
run_test "$ROOT/tests/bar/test_bar_application_icons.sh"
run_test "$ROOT/tests/bar/test_bar_application_icon_size.sh"
run_test "$ROOT/tests/bar/test_bar_gmail_badge_positioning.sh"
run_test "$ROOT/tests/bar/test_bar_gmail_text_outline.sh"
run_test "$ROOT/tests/bar/test_bar_visibility_animation.sh"
run_test "$ROOT/tests/bar/test_bar_widget_order.sh"
run_test "$ROOT/tests/bar/test_bar_custom_widgets.sh"
run_test "$ROOT/tests/bar/test_bar_system_tray.sh"
run_test "$ROOT/tests/bar/test_bar_orientation.sh"
run_test "$ROOT/tests/bar/test_bar_module_geometry_smart_edit.sh"
run_test "$ROOT/tests/infrastructure/test_bar_running_apps_qml_suite.sh"

run_test "$ROOT/tests/infrastructure/test_test_directory_grouping.sh"

# Report a registration/runner mismatch only after every scheduled invocation.
if ((CHECK_CURRENT != CHECK_TOTAL)); then
    CHECK_STEP_TOTAL=$((CHECK_STEP_TOTAL + 1))
    CHECK_STEP_FAILED=$((CHECK_STEP_FAILED + 1))
    CHECK_FAILED_STEP_NAMES+=("CHECK runner count mismatch: ran $CHECK_CURRENT of $CHECK_TOTAL registered tests")
    printf '\nCHECK runner count mismatch: ran %s of %s registered tests\n' "$CHECK_CURRENT" "$CHECK_TOTAL" >&2
fi

# Do not stop early: preserve the complete diagnostics and fail the overall run at the end.
if ((CHECK_FAILED > 0 || CHECK_STEP_FAILED > 0)); then
    exit 1
fi


