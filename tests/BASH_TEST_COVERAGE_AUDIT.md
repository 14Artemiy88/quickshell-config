# Bash test overlap audit

This audit reviews repeated assertions within the Bash suite. Identical source
fragments are not automatically duplicates: independent tests may intentionally
restate a critical invariant while exercising different behavior. The changes
below remove only repeated structural guards whose complete check remains in a
more focused neighboring test.

| Shared assertion | Tests involved | Decision |
|---|---|---|
| Compact-wide System card visibility guard | `dashboard/test_dashboard_wide_compact_system_top_app_value.sh`, `dashboard/test_dashboard_wide_compact_system_details.sh` | Removed from the Top App test; retained in System details. The Top App test still checks its own row layout, value visibility, elision, process-count slot, and accessibility text. |
| `StyledTextButton.qml` delimiter balance | `weather/test_weather_placeholder_shared_button.sh`, `calendar/test_calendar_note_buttons_shared_primitive.sh` | Removed from the Weather test; retained in the Calendar shared-primitive test. Weather-specific use and disabled-state contracts remain checked. |
| `WeatherList.qml` and `WeatherForecastItem.qml` delimiter balance | `weather/test_weather_list_adaptive_presentation.sh`, `weather/test_weather_forecast_item_component.sh` | Removed from the component-extraction test; retained in the adaptive-presentation test. The extraction test still checks delegate ownership, formatting, fallback, and layout bindings. |

## Overlaps intentionally retained

- Notification tests that share `Notifications.qml` assert distinct policies
  (timeout, progress hints, queue behavior, markup, and body sizing).
- Network row tests share delegate lifecycle fragments but cover separate
  contracts: delegate-owned progress, initialization, interaction locking, and
  model removal after transition completion.
- Dashboard System detail and Top App tests share a card section but verify
  different metrics, accessibility output, and layout behavior.
- Weather list adaptive-presentation and forecast-component tests share source
  files but cover host mode propagation versus delegate extraction/formatting.
- Repeated OSD/settings scaffolding assertions are retained where each test
  independently verifies a separate feature entry point or settings path.

No Bash test was deleted or merged. The audit avoids consolidating tests merely
because they inspect the same production file; preserving focused failure
messages is more useful than reducing the file count.
