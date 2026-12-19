import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationActivation.js" as Activation
import "../lib/TestAssertions.js" as Test

ShellRoot {
    function ids(notification, senders, installed) {
        return Activation.desktopEntryCandidates(notification, senders, installed)
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("explicit desktopEntry is authoritative and first", function() {
            var result = ids(
                { desktopEntry: "org.telegram.desktop", appName: "Telegram Desktop" },
                [{ desktopEntry: "org.telegram.desktop", appName: "Telegram Desktop" }],
                [{ id: "org.telegram.desktop", name: "Telegram" }]
            )
            Test.deepSame(result, ["org.telegram.desktop"], "explicit protocol ID is selected once")
        })

        Test.runCase("unique observed sender alias resolves to its desktop entry", function() {
            var result = ids(
                { appName: "Telegram Desktop" },
                [{ desktopEntry: "org.telegram.desktop", appName: "Telegram Desktop", appNameAliases: ["Telegram Desktop"] }],
                []
            )
            Test.deepSame(result, ["org.telegram.desktop"], "unique observed sender maps to the installed application")
        })

        Test.runCase("ambiguous observed app name is never guessed", function() {
            var result = ids(
                { appName: "Browser" },
                [
                    { desktopEntry: "org.mozilla.firefox", appName: "Browser", appNameAliases: ["Browser"] },
                    { desktopEntry: "com.google.Chrome", appName: "Browser", appNameAliases: ["Browser"] }
                ],
                [{ id: "org.mozilla.firefox", name: "Browser" }]
            )
            Test.deepSame(result, [], "ambiguous observed sender blocks name-only fallback")
        })

        Test.runCase("exact installed display name resolves when catalog has no desktop identity", function() {
            var result = ids(
                { appName: "Telegram" },
                [{ id: "Telegram", appName: "Telegram", desktopEntry: "" }],
                [{ id: "org.telegram.desktop", name: "Telegram" }]
            )
            Test.deepSame(result, ["org.telegram.desktop"], "unique installed name resolves exactly")
        })

        Test.runCase("duplicate installed display names are rejected", function() {
            var result = ids(
                { appName: "Browser" },
                [],
                [
                    { id: "org.mozilla.firefox", name: "Browser" },
                    { id: "com.google.Chrome", name: "Browser" }
                ]
            )
            Test.deepSame(result, [], "duplicate application names do not activate an arbitrary entry")
        })

        Test.runCase("name matching is case insensitive but exact", function() {
            var result = ids(
                { appName: "TELEGRAM DESKTOP" },
                [{ desktopEntry: "org.telegram.desktop", appNameAliases: ["Telegram Desktop"] }],
                []
            )
            Test.deepSame(result, ["org.telegram.desktop"], "case differences do not block a unique exact identity")
        })

        Test.runCase("explicit ID remains first when app name has multiple candidates", function() {
            var result = ids(
                { desktopEntry: "org.mozilla.firefox", appName: "Browser" },
                [
                    { desktopEntry: "org.mozilla.firefox", appName: "Browser" },
                    { desktopEntry: "com.google.Chrome", appName: "Browser" }
                ],
                []
            )
            Test.deepSame(result, ["org.mozilla.firefox"], "explicit protocol ID remains usable")
        })

        Test.runCase("missing sender identity yields no activation candidate", function() {
            Test.deepSame(ids({}, [], []), [], "empty notifications cannot launch an application")
        })


        Test.runCase("window activation identifiers use only exact desktop identities", function() {
            var result = Activation.windowActivationIdentifiers(
                { desktopEntry: "org.telegram.desktop", appName: "Telegram Messenger" },
                { id: "org.telegram.desktop", startupClass: "TelegramDesktop", name: "Telegram" }
            )
            Test.deepSame(result, ["org.telegram.desktop", "TelegramDesktop"],
                          "desktop ID and declared startup class are safe matching hints")
        })

        Test.runCase("window activation identifiers reject display names and unsafe values", function() {
            var result = Activation.windowActivationIdentifiers(
                { desktopEntry: "../Telegram Desktop.desktop", appName: "Telegram Messenger" },
                { id: "../untrusted.desktop", startupClass: "Telegram;evil()" }
            )
            Test.deepSame(result, [],
                          "display names, paths, whitespace and JavaScript punctuation are never window identities")
        })

        Test.runCase("successful default action prevents generic launch and lazy lookup", function() {
            var invoked = 0
            var executed = 0
            var resolved = 0
            var result = Activation.activate(
                { invoke: function() { invoked++ } },
                { execute: function() { executed++ } },
                function() { resolved++; return { execute: function() { executed++ } } }
            )
            Test.same(result.success, true, "protocol action reports successful activation")
            Test.same(result.source, "default", "protocol action is the activation source")
            Test.same(invoked, 1, "default action is invoked exactly once")
            Test.same(executed, 0, "generic desktop entry is not executed")
            Test.same(resolved, 0, "generic sender lookup remains lazy")
        })

        Test.runCase("failed default action falls back through lazy sender resolution", function() {
            var invoked = 0
            var resolved = 0
            var executed = 0
            var entry = { execute: function() { executed++ } }
            var result = Activation.activate(
                { invoke: function() { invoked++; throw new Error("default failed") } },
                null,
                function() { resolved++; return entry }
            )
            Test.same(result.success, true, "generic fallback succeeds after protocol failure")
            Test.same(result.source, "desktopEntry", "fallback source is the installed desktop entry")
            Test.same(invoked, 1, "failed default action is attempted once")
            Test.same(resolved, 1, "sender entry is resolved only after action failure")
            Test.same(executed, 1, "resolved desktop entry is executed once")
            Test.same(result.defaultError !== null, true, "the original action failure remains diagnosable")
        })

        Test.runCase("pre-resolved desktop entry launches without a redundant lookup", function() {
            var resolved = 0
            var executed = 0
            var result = Activation.activate(
                null,
                { execute: function() { executed++ } },
                function() { resolved++; return null }
            )
            Test.same(result.success, true, "known installed sender launches")
            Test.same(result.source, "desktopEntry", "generic app fallback is selected")
            Test.same(executed, 1, "pre-resolved entry executes once")
            Test.same(resolved, 0, "existing entry does not trigger another catalog lookup")
        })

        Test.runCase("invalid pre-resolved entry is replaced by a validated lazy result", function() {
            var resolved = 0
            var executed = 0
            var result = Activation.activate(
                null,
                { name: "not executable" },
                function() { resolved++; return { execute: function() { executed++ } } }
            )
            Test.same(result.success, true, "invalid entry does not block a valid fallback")
            Test.same(resolved, 1, "resolver runs when the supplied entry lacks execute")
            Test.same(executed, 1, "only the validated fallback is executed")
        })

        Test.runCase("Telegram is recognized from its explicit desktop identity", function() {
            Test.same(Activation.isTelegramNotification(
                { desktopEntry: "org.telegram.desktop", appName: "Messenger" }, null
            ), true, "stable explicit desktop entry identifies Telegram")
        })

        Test.runCase("Telegram is recognized from its declared startup class", function() {
            Test.same(Activation.isTelegramNotification(
                { appName: "Messenger" }, { id: "", startupClass: "TelegramDesktop" }
            ), true, "declared startup class identifies Telegram without display-name matching")
        })

        Test.runCase("Telegram display name alone is not a trusted identity", function() {
            Test.same(Activation.isTelegramNotification(
                { appName: "Telegram Desktop" }, null
            ), false, "display names alone never select the Telegram-specific activation path")
        })

        Test.runCase("unknown sender performs no application launch", function() {
            var executed = 0
            var resolved = 0
            var result = Activation.activate(null, null, function() { resolved++; return null })
            Test.same(result.success, false, "unknown sender cannot be activated")
            Test.same(result.source, "none", "no activation source is selected")
            Test.same(resolved, 1, "sender resolver is consulted once")
            Test.same(executed, 0, "no arbitrary application is launched")
        })

        Test.runCase("desktop execution failure is reported without retrying arbitrary entries", function() {
            var executed = 0
            var resolved = 0
            var result = Activation.activate(null, {
                execute: function() { executed++; throw new Error("launch failed") }
            }, function() { resolved++; return { execute: function() { executed++ } } })
            Test.same(result.success, false, "failed desktop launch is not reported as success")
            Test.same(result.source, "desktopEntry", "the failing entry remains the reported source")
            Test.same(executed, 1, "failed entry is not retried or replaced arbitrarily")
            Test.same(resolved, 0, "a failed execute does not trigger identity guessing")
            Test.same(result.error !== null, true, "the desktop launch failure is retained")
        })

        Test.finish("notification-sender-activation", 19)
    }
}
