import QtQuick

Item {
    // Line comment: fakeProperty: "not a token"
    /* Block comment with fake braces { [ ( and fakeMember: 1 */
    property string singleQuoted: 'it\'s // text and { braces }'
    property string doubleQuoted: "quote: \" // /* still text */ [ ]"
    property string continued: "left\
        right"
    property string escapedTemplate: `a \` backtick and \\ slash`
    property string templateValue: `first line
        ${({ key: "}", nested: { count: 2 } }).key}
        ${`inner ${/[/}]/.test("}")}`}
        final line`
    property var matcher: /[{}()[\]/*]+/gi

    function run(value) {
        const division = value / 2
        const decimalEdge = 1..toString() + 1.25e-2 + 0xCA_FE
        const urlPattern = /https?:\/\/[^/]+\/[{}]/
        const hasValue = value !== null && value?.text ?? false
        const arrow = (item) => `${item}`
        return { division, urlPattern, hasValue, arrow, spread: [...value] }
    }
    property string unicodeText: "Привет"
}
