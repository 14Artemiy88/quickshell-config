# Timer mouse actions — KDE manual acceptance

Use a disposable Timer profile first so the tests do not delete active timers or change a daily-use layout.

## Defaults and Settings

- Open Settings → Timers → Основные and locate **Действия мыши**.
- Confirm the defaults preserve the previous behavior: ЛКМ = **Открыть / закрыть опции**, СКМ = **Удалить таймер**, ПКМ = **Случайный цвет**.
- Confirm **Ничего** is available independently in all three selectors.
- Select **Ничего** for one button, save, switch to another profile and back, and confirm the value persists.
- Reset the Timer Settings page and confirm all three actions return to their active profile values. Load an older profile without these keys and confirm the historical defaults are used.

## Action behavior

- Assign ЛКМ = **Пауза / продолжить**. Click a timer twice and verify it pauses then resumes; verify the options popup does not unexpectedly open.
- Assign СКМ = **Случайный цвет**. Middle-click one timer and confirm only that timer changes color.
- Assign ПКМ = **Перезапустить отсчёт**. Right-click a partially elapsed timer and confirm its current interval restarts while cumulative elapsed history remains intact.
- Assign any button = **Удалить таймер**. Delete a different timer while another timer's options are open; the open card remains on its original timer. Delete its own selected timer and confirm the existing close animation runs.
- Assign any button = **Открыть / закрыть опции**. Verify clicking another timer uses the existing close-then-switch transition.
- Assign any button = **Ничего**. Verify clicks over timer rows do not change, delete, pause, restart, or open options. With an options card open, a Nothing action on a timer row must not be treated as an outside click.

## Time adjustment

- Assign one button = **Добавить время**, another = **Уменьшить время**.
- Select 1, 5 and 10 minutes and verify the corresponding action applies that amount.
- Confirm the step selector appears only while at least one mouse action adjusts time.
- Confirm the mouse adjustment step does not change the existing wheel step or Shift+wheel ×10 behavior.
- Verify decreasing below the timer's remaining time retains the backend's existing safe behavior and does not create an invalid timer file.

## Overlay routing

- Open timer options and repeat the configured left/middle/right actions on rows beneath the fullscreen options overlay.
- Confirm row clicks are dispatched identically whether handled directly by TimerWidget or intercepted by the overlay.
- Click outside all timer rows and confirm the existing outside-click dismissal still works regardless of the selected mouse actions.
