.pragma library

function actionForButton(button, leftAction, middleAction, rightAction) {
    // MouseArea.MouseEvent.button is a Qt enum (Left=1, Right=2, Middle=4),
    // while non-QML callers may pass normalized names. Accept both contracts.
    var name = String(button || "").toLowerCase()
    if (button === 1 || name === "1" || name === "left" || name === "leftbutton" || name === "qt.leftbutton")
        return String(leftAction || "none")
    if (button === 4 || name === "4" || name === "middle" || name === "middlebutton" || name === "qt.middlebutton")
        return String(middleAction || "none")
    if (button === 2 || name === "2" || name === "right" || name === "rightbutton" || name === "qt.rightbutton")
        return String(rightAction || "none")
    return "none"
}
