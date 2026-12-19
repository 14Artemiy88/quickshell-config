.pragma library

// Move a linear launcher selection and wrap at both ends. An unset selection
// starts at the first item, matching the launcher's previous initial behavior.
function moveLinearIndex(currentIndex, direction, count) {
    var total = Math.max(0, Math.floor(Number(count) || 0))
    if (total <= 0)
        return -1

    var current = Math.floor(Number(currentIndex))
    if (!isFinite(current) || current < 0 || current >= total)
        return 0

    var step = Number(direction) > 0 ? 1 : (Number(direction) < 0 ? -1 : 0)
    if (step === 0)
        return current
    return (current + step + total) % total
}


// Select the surviving row in the old model that will move into the removed
// row's slot. This lets a view keep its current item anchored during a model
// replacement instead of briefly falling back to its first row.
function indexBeforeRemoval(removedIndex, itemCount) {
    var countValue = Number(itemCount)
    var count = isFinite(countValue) ? Math.max(0, Math.floor(countValue)) : 0
    if (count <= 1)
        return -1

    var indexValue = Number(removedIndex)
    var index = isFinite(indexValue) ? Math.max(0, Math.floor(indexValue)) : 0
    index = Math.min(index, count - 1)

    return index < count - 1 ? index + 1 : index - 1
}
