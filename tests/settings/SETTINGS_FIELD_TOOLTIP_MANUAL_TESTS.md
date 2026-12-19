# Settings field tooltip and Smart Editing checks

Run these checks in the Settings window on KDE Plasma.

1. Open **Modules → Основные**. Confirm the `X`, `Y`, `Width`, `Height`, `Рамка`, `Фон`, and `Блюр` headers identify the fields and indicators without extra hover labels repeating the same words.
2. Hover over geometry fields for ordinary modules and the Launcher row. No duplicate `X`, `Y`, `Width`, or `Height` tooltip should appear.
3. Hover over Dashboard and Notifications geometry fields. Only the longer explanatory hints should appear where applicable (for example, automatic height or Notifications width range); ordinary label-only hints should stay hidden.
4. Hover over the Frame, Background, and Blur indicators. Their column headers are sufficient; no repeated label tooltip should appear.
5. Hover over row Save and Reset actions. Their action descriptions should remain available.
6. Open **Settings window → Положение и размер окна**. The `X`, `Y`, `Width`, and `Height` headings should remain visible, without duplicate hover labels.
7. Open **Timers** and hover over the numeric preset fields. The field should not show a redundant `Минуты` popup; the group and row labels remain visible.
8. Return to **Modules → Основные** and locate **УМНОЕ РЕДАКТИРОВАНИЕ**. It should sit 4 px closer to the module table than before, while retaining the same left and right alignment.
9. Confirm Settings search-match hints still appear for highlighted controls and that icon-only action buttons retain their useful tooltips.
