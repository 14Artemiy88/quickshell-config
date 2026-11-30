# QML duplicate-member guard — design specification

Status: v1661 design baseline. This is an internal engineering specification,
not a user-facing feature description. The first implementation milestone is a
read-only diagnostic tool. It must not modify QML source files.

## Goal

Find duplicate QML members within the same QML object scope without confusing
nested objects, JavaScript, grouped properties, or signal-handler syntax with
members of the enclosing object. A duplicate in one object can shadow or
invalidate a binding; an identically named member in a different object is
normally independent and must not be reported as a duplicate.

The implementation must be offline, use the Python standard library only, and
remain useful without `qmllint`, `qmlformat`, a running Quickshell process, or
any package installation. Static analysis results must not be presented as a
successful QML runtime/load test.

## Member forms to classify

1. **Property declarations**: `property <type> name:`, including `readonly`,
   `required`, `default`, `alias`, and typed/list-like property forms.
2. **Property bindings**: QML assignments such as `width:`, `anchors.fill:`,
   and `Layout.fillWidth:`. A binding and a declaration of the same member in
   one object are part of the same duplicate namespace. Dotted paths are
   compared as complete paths, not by their final segment alone.
3. **Signals**: `signal name(...)`.
4. **Functions**: `function name(...)` declared directly in a QML object.
5. **Signal handlers**: property-form handlers such as `onClicked: { ... }`.
   These are bindings and participate in the same member-name collision
   check as other direct members.
6. **Connections function syntax**: `function onSignalName(...)` is a signal
   handler only when it is a direct member of a real `Connections` object.
   The same-named function in an ordinary QML object remains a normal method.
   This distinction matters: the v1660 source inventory contains many
   `function onX(...)` methods outside `Connections`.

A repeated name across member kinds in the same object is a candidate conflict
(e.g. a property and function with the same name). The report must retain the
kind and source locations for review.

## Scope boundaries

- The component's root object is one scope.
- Every nested QML object initializer creates a new object scope, regardless
  of whether it is written as `Item {}`, `Component {}`, a `delegate:` value,
  an object inside a list, a `Behavior on property {}`, a state/transition,
  or a `Loader`/`sourceComponent` value.
- `Connections {}` is its own object scope and gets the special handler-method
  interpretation described above.
- Inline component declarations, when present, create independent component
  scopes. There are none in the v1660 baseline, but the parser design must not
  assume that will remain true.
- Grouped property blocks (for example `anchors { fill: parent }`) are not
  standalone QML objects. Their children are normalized to paths such as
  `anchors.fill`; this must collide with the equivalent dotted binding
  `anchors.fill:` in the same owning object.
- Attached-property bindings (for example `Layout.fillWidth:`) are compared
  by their full dotted path.
- Repeated names in separate object scopes are not duplicates.

## JavaScript and non-member syntax

The scanner must ignore member-shaped text inside line/block comments, quoted
strings, template strings, JavaScript function bodies, JavaScript object
literals, arrays, and expressions. JavaScript object keys like `return { x:
1 }` are not QML property bindings. A signal-handler's JavaScript body is not
an additional QML object scope. A nested QML object inside a binding value is,
however, a new QML object scope and must still be visited.

`id:` is intentionally excluded from the member namespace in this stage. QML
ids have component-level uniqueness rules rather than ordinary object-member
rules; they may receive a separate analysis after this guard's first stage.

## Reporting and safety rules

- v1661 inventory is a line-anchored syntax census only. It is not a parser and
  must not issue duplicate warnings.
- Tokenization must preserve source offsets/line numbers and skip comments and
  strings without deleting their positions.
- Scope resolution must be explicit. If a construct cannot be safely
  classified, emit an `ambiguous` diagnostic or skip it with a counted reason;
  never guess that it belongs to the parent scope.
- Report candidate kind, canonical member name, object type/scope location,
  and all source locations. No automatic fixes or source rewriting.
- Diagnostics stay report-only until fixture coverage and a full-tree manual
  review demonstrate acceptable precision and recall. A blocking `CHECK.sh`
  gate requires a later explicit decision; no gate is enabled in v1661.

## v1660 source baseline

The v1660 project contains 119 QML files and 53,946 lines. A raw line-anchored
census found 2,676 property declarations, 61 signals, 1,122 function
declarations, 849 `onX:` handler bindings, and 1,046 `id:` declarations. The
same census found 168 functions named `onX`; those are not automatically
handlers because the parser must know whether they are declared in a
`Connections` scope.

The census also counts 642 `readonly property`, 72 `required property`, 9
`default property`, and 21 `property alias` declaration lines (the alias count
includes default aliases). Scope/context markers: 171 `Connections`, 11
`Component`, 5 `QtObject`, 51 `Timer`, 63 `Repeater`, 1 `Instantiator`, 8
`Loader`, 86 `Behavior on`, and 83 `delegate:` entries. No inline component
declarations were found. These are source-line counts, not guaranteed counts
of semantic objects, because this v1661 inventory does not tokenize comments
or strings.

The broad identifier-colon census returns 19,216 lines across 773 names. It
is intentionally recorded only as a noise-floor indicator: it includes JS
object keys and other non-QML binding text and is not a duplicate candidate
list.

## Milestones

- v1661: inventory and rules; no product QML/JS source changes.
- v1662: tokenizer and lexical fixtures for comments, strings, escapes, and
  multiline input.
- v1663: QML object-scope walker; distinguish grouped properties and JS blocks.
- v1664: member extraction and collision classification.
- v1665: expanded valid/invalid fixture corpus.
- v1666–v1667: read-only full-tree scan and false-positive/false-negative review.
- v1668–v1670: report-only CHECK integration, resilience audit, and gate decision.
