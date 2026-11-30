.pragma library

// Curated printable Unicode symbols for the existing Launcher >emoji picker.
// This catalog is intentionally separate from the legacy emoji preferences
// model until the picker integration stage. Each entry is one Unicode scalar.
var UNICODE_SYMBOL_ENTRIES = [
    {
        "symbol": "¡",
        "codePoint": "U+00A1",
        "name": "inverted exclamation mark",
        "category": "Пунктуация",
        "keywords": "exclamation mark inverted exclamation знак восклицания перевернутый"
    },
    {
        "symbol": "§",
        "codePoint": "U+00A7",
        "name": "section sign",
        "category": "Пунктуация",
        "keywords": "section sign section знак параграфа параграф"
    },
    {
        "symbol": "©",
        "codePoint": "U+00A9",
        "name": "copyright sign",
        "category": "Пунктуация",
        "keywords": "copyright copyright авторское право копирайт"
    },
    {
        "symbol": "«",
        "codePoint": "U+00AB",
        "name": "left-pointing double angle quotation mark",
        "category": "Пунктуация",
        "keywords": "left guillemet left angle quote кавычка елочки левая"
    },
    {
        "symbol": "¶",
        "codePoint": "U+00B6",
        "name": "pilcrow sign",
        "category": "Пунктуация",
        "keywords": "pilcrow paragraph paragraph знак абзаца параграф"
    },
    {
        "symbol": "»",
        "codePoint": "U+00BB",
        "name": "right-pointing double angle quotation mark",
        "category": "Пунктуация",
        "keywords": "right guillemet right angle quote кавычка елочки правая"
    },
    {
        "symbol": "¿",
        "codePoint": "U+00BF",
        "name": "inverted question mark",
        "category": "Пунктуация",
        "keywords": "question mark inverted question знак вопроса перевернутый"
    },
    {
        "symbol": "‐",
        "codePoint": "U+2010",
        "name": "hyphen",
        "category": "Пунктуация",
        "keywords": "hyphen dash дефис"
    },
    {
        "symbol": "‑",
        "codePoint": "U+2011",
        "name": "non-breaking hyphen",
        "category": "Пунктуация",
        "keywords": "nonbreaking hyphen non breaking dash неразрывный дефис"
    },
    {
        "symbol": "‒",
        "codePoint": "U+2012",
        "name": "figure dash",
        "category": "Пунктуация",
        "keywords": "figure dash dash тире цифровое"
    },
    {
        "symbol": "–",
        "codePoint": "U+2013",
        "name": "en dash",
        "category": "Пунктуация",
        "keywords": "en dash dash тире короткое"
    },
    {
        "symbol": "—",
        "codePoint": "U+2014",
        "name": "em dash",
        "category": "Пунктуация",
        "keywords": "em dash dash тире длинное"
    },
    {
        "symbol": "―",
        "codePoint": "U+2015",
        "name": "horizontal bar",
        "category": "Пунктуация",
        "keywords": "horizontal bar bar горизонтальная черта длинное тире"
    },
    {
        "symbol": "‘",
        "codePoint": "U+2018",
        "name": "left single quotation mark",
        "category": "Пунктуация",
        "keywords": "left single quotation mark quote кавычка открывающая одинарная"
    },
    {
        "symbol": "’",
        "codePoint": "U+2019",
        "name": "right single quotation mark",
        "category": "Пунктуация",
        "keywords": "right single quotation mark apostrophe quote apostrophe кавычка закрывающая апостроф"
    },
    {
        "symbol": "“",
        "codePoint": "U+201C",
        "name": "left double quotation mark",
        "category": "Пунктуация",
        "keywords": "left double quotation mark quote кавычка открывающая двойная"
    },
    {
        "symbol": "”",
        "codePoint": "U+201D",
        "name": "right double quotation mark",
        "category": "Пунктуация",
        "keywords": "right double quotation mark quote кавычка закрывающая двойная"
    },
    {
        "symbol": "†",
        "codePoint": "U+2020",
        "name": "dagger",
        "category": "Пунктуация",
        "keywords": "dagger cross крестик кинжал"
    },
    {
        "symbol": "‡",
        "codePoint": "U+2021",
        "name": "double dagger",
        "category": "Пунктуация",
        "keywords": "double dagger cross двойной крестик"
    },
    {
        "symbol": "•",
        "codePoint": "U+2022",
        "name": "bullet",
        "category": "Пунктуация",
        "keywords": "bullet list point маркер список точка"
    },
    {
        "symbol": "‣",
        "codePoint": "U+2023",
        "name": "triangular bullet",
        "category": "Пунктуация",
        "keywords": "triangular bullet list point маркер треугольный"
    },
    {
        "symbol": "…",
        "codePoint": "U+2026",
        "name": "horizontal ellipsis",
        "category": "Пунктуация",
        "keywords": "ellipsis three dots dots многоточие троеточие"
    },
    {
        "symbol": "‰",
        "codePoint": "U+2030",
        "name": "per mille sign",
        "category": "Пунктуация",
        "keywords": "per mille percent промилле"
    },
    {
        "symbol": "′",
        "codePoint": "U+2032",
        "name": "prime",
        "category": "Пунктуация",
        "keywords": "prime minute minutes штрих минуты"
    },
    {
        "symbol": "″",
        "codePoint": "U+2033",
        "name": "double prime",
        "category": "Пунктуация",
        "keywords": "double prime second seconds двойной штрих секунды"
    },
    {
        "symbol": "‹",
        "codePoint": "U+2039",
        "name": "single left-pointing angle quotation mark",
        "category": "Пунктуация",
        "keywords": "single left angle quotation left quote одинарная угловая кавычка левая"
    },
    {
        "symbol": "›",
        "codePoint": "U+203A",
        "name": "single right-pointing angle quotation mark",
        "category": "Пунктуация",
        "keywords": "single right angle quotation right quote одинарная угловая кавычка правая"
    },
    {
        "symbol": "⁃",
        "codePoint": "U+2043",
        "name": "hyphen bullet",
        "category": "Пунктуация",
        "keywords": "hyphen bullet list point маркер дефис"
    },
    {
        "symbol": "⁄",
        "codePoint": "U+2044",
        "name": "fraction slash",
        "category": "Пунктуация",
        "keywords": "fraction slash slash дробная косая черта"
    },
    {
        "symbol": "←",
        "codePoint": "U+2190",
        "name": "leftwards arrow",
        "category": "Стрелки",
        "keywords": "left arrow влево левая стрелка"
    },
    {
        "symbol": "↑",
        "codePoint": "U+2191",
        "name": "upwards arrow",
        "category": "Стрелки",
        "keywords": "up arrow вверх стрелка вверх"
    },
    {
        "symbol": "→",
        "codePoint": "U+2192",
        "name": "rightwards arrow",
        "category": "Стрелки",
        "keywords": "right arrow вправо правая стрелка"
    },
    {
        "symbol": "↓",
        "codePoint": "U+2193",
        "name": "downwards arrow",
        "category": "Стрелки",
        "keywords": "down arrow вниз стрелка вниз"
    },
    {
        "symbol": "↔",
        "codePoint": "U+2194",
        "name": "left right arrow",
        "category": "Стрелки",
        "keywords": "left right arrow horizontal влево вправо двунаправленная горизонтальная"
    },
    {
        "symbol": "↕",
        "codePoint": "U+2195",
        "name": "up down arrow",
        "category": "Стрелки",
        "keywords": "up down arrow vertical вверх вниз двунаправленная вертикальная"
    },
    {
        "symbol": "↖",
        "codePoint": "U+2196",
        "name": "north west arrow",
        "category": "Стрелки",
        "keywords": "north west arrow up left северо западная вверх влево"
    },
    {
        "symbol": "↗",
        "codePoint": "U+2197",
        "name": "north east arrow",
        "category": "Стрелки",
        "keywords": "north east arrow up right северо восточная вверх вправо"
    },
    {
        "symbol": "↘",
        "codePoint": "U+2198",
        "name": "south east arrow",
        "category": "Стрелки",
        "keywords": "south east arrow down right юго восточная вниз вправо"
    },
    {
        "symbol": "↙",
        "codePoint": "U+2199",
        "name": "south west arrow",
        "category": "Стрелки",
        "keywords": "south west arrow down left юго западная вниз влево"
    },
    {
        "symbol": "↤",
        "codePoint": "U+21A4",
        "name": "leftwards arrow from bar",
        "category": "Стрелки",
        "keywords": "leftwards arrow from bar стрелка влево от черты"
    },
    {
        "symbol": "↦",
        "codePoint": "U+21A6",
        "name": "rightwards arrow from bar",
        "category": "Стрелки",
        "keywords": "rightwards arrow from bar стрелка вправо от черты"
    },
    {
        "symbol": "↩",
        "codePoint": "U+21A9",
        "name": "leftwards arrow with hook",
        "category": "Стрелки",
        "keywords": "leftwards arrow with hook return возврат назад стрелка влево с крюком"
    },
    {
        "symbol": "↪",
        "codePoint": "U+21AA",
        "name": "rightwards arrow with hook",
        "category": "Стрелки",
        "keywords": "rightwards arrow with hook return возврат вперед стрелка вправо с крюком"
    },
    {
        "symbol": "↵",
        "codePoint": "U+21B5",
        "name": "downwards arrow with corner leftwards",
        "category": "Стрелки",
        "keywords": "downwards arrow with corner left return enter enter ввод возврат стрелка вниз с углом"
    },
    {
        "symbol": "⇐",
        "codePoint": "U+21D0",
        "name": "leftwards double arrow",
        "category": "Стрелки",
        "keywords": "leftwards double arrow влево двойная стрелка"
    },
    {
        "symbol": "⇑",
        "codePoint": "U+21D1",
        "name": "upwards double arrow",
        "category": "Стрелки",
        "keywords": "upwards double arrow вверх двойная стрелка"
    },
    {
        "symbol": "⇒",
        "codePoint": "U+21D2",
        "name": "rightwards double arrow",
        "category": "Стрелки",
        "keywords": "rightwards double arrow implies вправо двойная стрелка следовательно implies"
    },
    {
        "symbol": "⇓",
        "codePoint": "U+21D3",
        "name": "downwards double arrow",
        "category": "Стрелки",
        "keywords": "downwards double arrow вниз двойная стрелка"
    },
    {
        "symbol": "⇔",
        "codePoint": "U+21D4",
        "name": "left right double arrow",
        "category": "Стрелки",
        "keywords": "left right double arrow iff влево вправо двойная стрелка эквивалентность iff"
    },
    {
        "symbol": "⇦",
        "codePoint": "U+21E6",
        "name": "leftwards white arrow",
        "category": "Стрелки",
        "keywords": "leftwards white arrow влево белая стрелка"
    },
    {
        "symbol": "⇧",
        "codePoint": "U+21E7",
        "name": "upwards white arrow",
        "category": "Стрелки",
        "keywords": "upwards white arrow вверх белая стрелка"
    },
    {
        "symbol": "⇨",
        "codePoint": "U+21E8",
        "name": "rightwards white arrow",
        "category": "Стрелки",
        "keywords": "rightwards white arrow вправо белая стрелка"
    },
    {
        "symbol": "⇩",
        "codePoint": "U+21E9",
        "name": "downwards white arrow",
        "category": "Стрелки",
        "keywords": "downwards white arrow вниз белая стрелка"
    },
    {
        "symbol": "⇵",
        "codePoint": "U+21F5",
        "name": "downwards arrow leftwards of upwards arrow",
        "category": "Стрелки",
        "keywords": "downwards arrow leftwards of upwards arrow вверх вниз встречные стрелки"
    },
    {
        "symbol": "∀",
        "codePoint": "U+2200",
        "name": "for all",
        "category": "Математика",
        "keywords": "for all для всех квантор"
    },
    {
        "symbol": "∂",
        "codePoint": "U+2202",
        "name": "partial differential",
        "category": "Математика",
        "keywords": "partial differential частная производная"
    },
    {
        "symbol": "∃",
        "codePoint": "U+2203",
        "name": "there exists",
        "category": "Математика",
        "keywords": "there exists существует квантор"
    },
    {
        "symbol": "∅",
        "codePoint": "U+2205",
        "name": "empty set",
        "category": "Математика",
        "keywords": "empty set null set пустое множество"
    },
    {
        "symbol": "∆",
        "codePoint": "U+2206",
        "name": "increment",
        "category": "Математика",
        "keywords": "increment delta приращение дельта"
    },
    {
        "symbol": "∇",
        "codePoint": "U+2207",
        "name": "nabla",
        "category": "Математика",
        "keywords": "nabla gradient набла градиент"
    },
    {
        "symbol": "∈",
        "codePoint": "U+2208",
        "name": "element of",
        "category": "Математика",
        "keywords": "element of belongs to принадлежит элемент множества"
    },
    {
        "symbol": "∉",
        "codePoint": "U+2209",
        "name": "not an element of",
        "category": "Математика",
        "keywords": "not an element of не принадлежит не элемент множества"
    },
    {
        "symbol": "∋",
        "codePoint": "U+220B",
        "name": "contains as member",
        "category": "Математика",
        "keywords": "contains as member содержит элемент"
    },
    {
        "symbol": "∏",
        "codePoint": "U+220F",
        "name": "n-ary product",
        "category": "Математика",
        "keywords": "n product произведение произведение пи"
    },
    {
        "symbol": "∑",
        "codePoint": "U+2211",
        "name": "n-ary summation",
        "category": "Математика",
        "keywords": "n summation sum сумма суммирование сигма"
    },
    {
        "symbol": "−",
        "codePoint": "U+2212",
        "name": "minus sign",
        "category": "Математика",
        "keywords": "minus subtraction минус вычитание"
    },
    {
        "symbol": "∓",
        "codePoint": "U+2213",
        "name": "minus-or-plus sign",
        "category": "Математика",
        "keywords": "minus plus минус плюс"
    },
    {
        "symbol": "∕",
        "codePoint": "U+2215",
        "name": "division slash",
        "category": "Математика",
        "keywords": "division slash деление косая черта"
    },
    {
        "symbol": "∗",
        "codePoint": "U+2217",
        "name": "asterisk operator",
        "category": "Математика",
        "keywords": "asterisk operator оператор звездочка"
    },
    {
        "symbol": "∘",
        "codePoint": "U+2218",
        "name": "ring operator",
        "category": "Математика",
        "keywords": "ring operator кольцевой оператор"
    },
    {
        "symbol": "∙",
        "codePoint": "U+2219",
        "name": "bullet operator",
        "category": "Математика",
        "keywords": "bullet operator точечный оператор"
    },
    {
        "symbol": "√",
        "codePoint": "U+221A",
        "name": "square root",
        "category": "Математика",
        "keywords": "square root radical корень квадратный радикал"
    },
    {
        "symbol": "∛",
        "codePoint": "U+221B",
        "name": "cube root",
        "category": "Математика",
        "keywords": "cube root корень кубический"
    },
    {
        "symbol": "∜",
        "codePoint": "U+221C",
        "name": "fourth root",
        "category": "Математика",
        "keywords": "fourth root корень четвертой степени"
    },
    {
        "symbol": "∝",
        "codePoint": "U+221D",
        "name": "proportional to",
        "category": "Математика",
        "keywords": "proportional to пропорционально"
    },
    {
        "symbol": "∞",
        "codePoint": "U+221E",
        "name": "infinity",
        "category": "Математика",
        "keywords": "infinity бесконечность"
    },
    {
        "symbol": "∠",
        "codePoint": "U+2220",
        "name": "angle",
        "category": "Математика",
        "keywords": "angle угол"
    },
    {
        "symbol": "∧",
        "codePoint": "U+2227",
        "name": "logical and",
        "category": "Математика",
        "keywords": "logical and wedge логическое и конъюнкция"
    },
    {
        "symbol": "∨",
        "codePoint": "U+2228",
        "name": "logical or",
        "category": "Математика",
        "keywords": "logical or vee логическое или дизъюнкция"
    },
    {
        "symbol": "∩",
        "codePoint": "U+2229",
        "name": "intersection",
        "category": "Математика",
        "keywords": "intersection пересечение"
    },
    {
        "symbol": "∪",
        "codePoint": "U+222A",
        "name": "union",
        "category": "Математика",
        "keywords": "union объединение"
    },
    {
        "symbol": "∫",
        "codePoint": "U+222B",
        "name": "integral",
        "category": "Математика",
        "keywords": "integral интеграл"
    },
    {
        "symbol": "∮",
        "codePoint": "U+222E",
        "name": "contour integral",
        "category": "Математика",
        "keywords": "contour integral контурный интеграл"
    },
    {
        "symbol": "∴",
        "codePoint": "U+2234",
        "name": "therefore",
        "category": "Математика",
        "keywords": "therefore следовательно"
    },
    {
        "symbol": "∵",
        "codePoint": "U+2235",
        "name": "because",
        "category": "Математика",
        "keywords": "because потому что"
    },
    {
        "symbol": "≈",
        "codePoint": "U+2248",
        "name": "almost equal to",
        "category": "Математика",
        "keywords": "almost equal approximately equal примерно равно почти равно"
    },
    {
        "symbol": "≅",
        "codePoint": "U+2245",
        "name": "approximately equal to",
        "category": "Математика",
        "keywords": "approximately equal to приблизительно равно"
    },
    {
        "symbol": "≠",
        "codePoint": "U+2260",
        "name": "not equal to",
        "category": "Математика",
        "keywords": "not equal не равно"
    },
    {
        "symbol": "≡",
        "codePoint": "U+2261",
        "name": "identical to",
        "category": "Математика",
        "keywords": "identical equivalent тождественно равно эквивалентно"
    },
    {
        "symbol": "≤",
        "codePoint": "U+2264",
        "name": "less-than or equal to",
        "category": "Математика",
        "keywords": "less than or equal меньше или равно"
    },
    {
        "symbol": "≥",
        "codePoint": "U+2265",
        "name": "greater-than or equal to",
        "category": "Математика",
        "keywords": "greater than or equal больше или равно"
    },
    {
        "symbol": "≪",
        "codePoint": "U+226A",
        "name": "much less-than",
        "category": "Математика",
        "keywords": "much less than намного меньше"
    },
    {
        "symbol": "≫",
        "codePoint": "U+226B",
        "name": "much greater-than",
        "category": "Математика",
        "keywords": "much greater than намного больше"
    },
    {
        "symbol": "⊂",
        "codePoint": "U+2282",
        "name": "subset of",
        "category": "Математика",
        "keywords": "subset of подмножество"
    },
    {
        "symbol": "⊃",
        "codePoint": "U+2283",
        "name": "superset of",
        "category": "Математика",
        "keywords": "superset of надмножество"
    },
    {
        "symbol": "⊆",
        "codePoint": "U+2286",
        "name": "subset of or equal to",
        "category": "Математика",
        "keywords": "subset or equal подмножество или равно"
    },
    {
        "symbol": "⊇",
        "codePoint": "U+2287",
        "name": "superset of or equal to",
        "category": "Математика",
        "keywords": "superset or equal надмножество или равно"
    },
    {
        "symbol": "⊕",
        "codePoint": "U+2295",
        "name": "circled plus",
        "category": "Математика",
        "keywords": "circled plus direct sum плюс в круге прямая сумма"
    },
    {
        "symbol": "⊗",
        "codePoint": "U+2297",
        "name": "circled times",
        "category": "Математика",
        "keywords": "circled times tensor product умножение в круге тензорное произведение"
    },
    {
        "symbol": "⊥",
        "codePoint": "U+22A5",
        "name": "up tack",
        "category": "Математика",
        "keywords": "up tack perpendicular перпендикуляр"
    },
    {
        "symbol": "⋅",
        "codePoint": "U+22C5",
        "name": "dot operator",
        "category": "Математика",
        "keywords": "dot operator multiplication точка оператор умножение"
    },
    {
        "symbol": "⋮",
        "codePoint": "U+22EE",
        "name": "vertical ellipsis",
        "category": "Математика",
        "keywords": "vertical ellipsis вертикальное многоточие"
    },
    {
        "symbol": "⋯",
        "codePoint": "U+22EF",
        "name": "midline horizontal ellipsis",
        "category": "Математика",
        "keywords": "midline horizontal ellipsis горизонтальное многоточие по центру"
    },
    {
        "symbol": "Α",
        "codePoint": "U+0391",
        "name": "greek capital letter alpha",
        "category": "Греческие буквы",
        "keywords": "alpha capital greek letter альфа прописная греческая"
    },
    {
        "symbol": "Β",
        "codePoint": "U+0392",
        "name": "greek capital letter beta",
        "category": "Греческие буквы",
        "keywords": "beta capital greek letter бета прописная греческая"
    },
    {
        "symbol": "Γ",
        "codePoint": "U+0393",
        "name": "greek capital letter gamma",
        "category": "Греческие буквы",
        "keywords": "gamma capital greek letter гамма прописная греческая"
    },
    {
        "symbol": "Δ",
        "codePoint": "U+0394",
        "name": "greek capital letter delta",
        "category": "Греческие буквы",
        "keywords": "delta capital greek letter дельта прописная греческая"
    },
    {
        "symbol": "Ε",
        "codePoint": "U+0395",
        "name": "greek capital letter epsilon",
        "category": "Греческие буквы",
        "keywords": "epsilon capital greek letter эпсилон прописная греческая"
    },
    {
        "symbol": "Ζ",
        "codePoint": "U+0396",
        "name": "greek capital letter zeta",
        "category": "Греческие буквы",
        "keywords": "zeta capital greek letter дзета зета прописная греческая"
    },
    {
        "symbol": "Η",
        "codePoint": "U+0397",
        "name": "greek capital letter eta",
        "category": "Греческие буквы",
        "keywords": "eta capital greek letter эта прописная греческая"
    },
    {
        "symbol": "Θ",
        "codePoint": "U+0398",
        "name": "greek capital letter theta",
        "category": "Греческие буквы",
        "keywords": "theta capital greek letter тета прописная греческая"
    },
    {
        "symbol": "Ι",
        "codePoint": "U+0399",
        "name": "greek capital letter iota",
        "category": "Греческие буквы",
        "keywords": "iota capital greek letter йота прописная греческая"
    },
    {
        "symbol": "Κ",
        "codePoint": "U+039A",
        "name": "greek capital letter kappa",
        "category": "Греческие буквы",
        "keywords": "kappa capital greek letter каппа прописная греческая"
    },
    {
        "symbol": "Λ",
        "codePoint": "U+039B",
        "name": "greek capital letter lamda",
        "category": "Греческие буквы",
        "keywords": "lambda capital greek letter лямбда прописная греческая"
    },
    {
        "symbol": "Μ",
        "codePoint": "U+039C",
        "name": "greek capital letter mu",
        "category": "Греческие буквы",
        "keywords": "mu capital greek letter мю прописная греческая"
    },
    {
        "symbol": "Ν",
        "codePoint": "U+039D",
        "name": "greek capital letter nu",
        "category": "Греческие буквы",
        "keywords": "nu capital greek letter ню прописная греческая"
    },
    {
        "symbol": "Ξ",
        "codePoint": "U+039E",
        "name": "greek capital letter xi",
        "category": "Греческие буквы",
        "keywords": "xi capital greek letter кси прописная греческая"
    },
    {
        "symbol": "Ο",
        "codePoint": "U+039F",
        "name": "greek capital letter omicron",
        "category": "Греческие буквы",
        "keywords": "omicron capital greek letter омикрон прописная греческая"
    },
    {
        "symbol": "Π",
        "codePoint": "U+03A0",
        "name": "greek capital letter pi",
        "category": "Греческие буквы",
        "keywords": "pi capital greek letter пи прописная греческая"
    },
    {
        "symbol": "Ρ",
        "codePoint": "U+03A1",
        "name": "greek capital letter rho",
        "category": "Греческие буквы",
        "keywords": "rho capital greek letter ро прописная греческая"
    },
    {
        "symbol": "Σ",
        "codePoint": "U+03A3",
        "name": "greek capital letter sigma",
        "category": "Греческие буквы",
        "keywords": "sigma capital greek letter сигма прописная греческая"
    },
    {
        "symbol": "Τ",
        "codePoint": "U+03A4",
        "name": "greek capital letter tau",
        "category": "Греческие буквы",
        "keywords": "tau capital greek letter тау прописная греческая"
    },
    {
        "symbol": "Υ",
        "codePoint": "U+03A5",
        "name": "greek capital letter upsilon",
        "category": "Греческие буквы",
        "keywords": "upsilon capital greek letter ипсилон прописная греческая"
    },
    {
        "symbol": "Φ",
        "codePoint": "U+03A6",
        "name": "greek capital letter phi",
        "category": "Греческие буквы",
        "keywords": "phi capital greek letter фи прописная греческая"
    },
    {
        "symbol": "Χ",
        "codePoint": "U+03A7",
        "name": "greek capital letter chi",
        "category": "Греческие буквы",
        "keywords": "chi capital greek letter хи прописная греческая"
    },
    {
        "symbol": "Ψ",
        "codePoint": "U+03A8",
        "name": "greek capital letter psi",
        "category": "Греческие буквы",
        "keywords": "psi capital greek letter пси прописная греческая"
    },
    {
        "symbol": "Ω",
        "codePoint": "U+03A9",
        "name": "greek capital letter omega",
        "category": "Греческие буквы",
        "keywords": "omega capital greek letter омега прописная греческая"
    },
    {
        "symbol": "α",
        "codePoint": "U+03B1",
        "name": "greek small letter alpha",
        "category": "Греческие буквы",
        "keywords": "alpha small greek letter альфа строчная греческая"
    },
    {
        "symbol": "β",
        "codePoint": "U+03B2",
        "name": "greek small letter beta",
        "category": "Греческие буквы",
        "keywords": "beta small greek letter бета строчная греческая"
    },
    {
        "symbol": "γ",
        "codePoint": "U+03B3",
        "name": "greek small letter gamma",
        "category": "Греческие буквы",
        "keywords": "gamma small greek letter гамма строчная греческая"
    },
    {
        "symbol": "δ",
        "codePoint": "U+03B4",
        "name": "greek small letter delta",
        "category": "Греческие буквы",
        "keywords": "delta small greek letter дельта строчная греческая"
    },
    {
        "symbol": "ε",
        "codePoint": "U+03B5",
        "name": "greek small letter epsilon",
        "category": "Греческие буквы",
        "keywords": "epsilon small greek letter эпсилон строчная греческая"
    },
    {
        "symbol": "ζ",
        "codePoint": "U+03B6",
        "name": "greek small letter zeta",
        "category": "Греческие буквы",
        "keywords": "zeta small greek letter дзета зета строчная греческая"
    },
    {
        "symbol": "η",
        "codePoint": "U+03B7",
        "name": "greek small letter eta",
        "category": "Греческие буквы",
        "keywords": "eta small greek letter эта строчная греческая"
    },
    {
        "symbol": "θ",
        "codePoint": "U+03B8",
        "name": "greek small letter theta",
        "category": "Греческие буквы",
        "keywords": "theta small greek letter тета строчная греческая"
    },
    {
        "symbol": "ι",
        "codePoint": "U+03B9",
        "name": "greek small letter iota",
        "category": "Греческие буквы",
        "keywords": "iota small greek letter йота строчная греческая"
    },
    {
        "symbol": "κ",
        "codePoint": "U+03BA",
        "name": "greek small letter kappa",
        "category": "Греческие буквы",
        "keywords": "kappa small greek letter каппа строчная греческая"
    },
    {
        "symbol": "λ",
        "codePoint": "U+03BB",
        "name": "greek small letter lamda",
        "category": "Греческие буквы",
        "keywords": "lambda small greek letter лямбда строчная греческая"
    },
    {
        "symbol": "μ",
        "codePoint": "U+03BC",
        "name": "greek small letter mu",
        "category": "Греческие буквы",
        "keywords": "mu small greek letter мю строчная греческая"
    },
    {
        "symbol": "ν",
        "codePoint": "U+03BD",
        "name": "greek small letter nu",
        "category": "Греческие буквы",
        "keywords": "nu small greek letter ню строчная греческая"
    },
    {
        "symbol": "ξ",
        "codePoint": "U+03BE",
        "name": "greek small letter xi",
        "category": "Греческие буквы",
        "keywords": "xi small greek letter кси строчная греческая"
    },
    {
        "symbol": "ο",
        "codePoint": "U+03BF",
        "name": "greek small letter omicron",
        "category": "Греческие буквы",
        "keywords": "omicron small greek letter омикрон строчная греческая"
    },
    {
        "symbol": "π",
        "codePoint": "U+03C0",
        "name": "greek small letter pi",
        "category": "Греческие буквы",
        "keywords": "pi small greek letter пи строчная греческая"
    },
    {
        "symbol": "ρ",
        "codePoint": "U+03C1",
        "name": "greek small letter rho",
        "category": "Греческие буквы",
        "keywords": "rho small greek letter ро строчная греческая"
    },
    {
        "symbol": "ς",
        "codePoint": "U+03C2",
        "name": "greek small letter final sigma",
        "category": "Греческие буквы",
        "keywords": "final sigma small greek letter сигма конечная строчная греческая"
    },
    {
        "symbol": "σ",
        "codePoint": "U+03C3",
        "name": "greek small letter sigma",
        "category": "Греческие буквы",
        "keywords": "sigma small greek letter сигма строчная греческая"
    },
    {
        "symbol": "τ",
        "codePoint": "U+03C4",
        "name": "greek small letter tau",
        "category": "Греческие буквы",
        "keywords": "tau small greek letter тау строчная греческая"
    },
    {
        "symbol": "υ",
        "codePoint": "U+03C5",
        "name": "greek small letter upsilon",
        "category": "Греческие буквы",
        "keywords": "upsilon small greek letter ипсилон строчная греческая"
    },
    {
        "symbol": "φ",
        "codePoint": "U+03C6",
        "name": "greek small letter phi",
        "category": "Греческие буквы",
        "keywords": "phi small greek letter фи строчная греческая"
    },
    {
        "symbol": "χ",
        "codePoint": "U+03C7",
        "name": "greek small letter chi",
        "category": "Греческие буквы",
        "keywords": "chi small greek letter хи строчная греческая"
    },
    {
        "symbol": "ψ",
        "codePoint": "U+03C8",
        "name": "greek small letter psi",
        "category": "Греческие буквы",
        "keywords": "psi small greek letter пси строчная греческая"
    },
    {
        "symbol": "ω",
        "codePoint": "U+03C9",
        "name": "greek small letter omega",
        "category": "Греческие буквы",
        "keywords": "omega small greek letter омега строчная греческая"
    },
    {
        "symbol": "─",
        "codePoint": "U+2500",
        "name": "box drawings light horizontal",
        "category": "Рамки и линии",
        "keywords": "light horizontal box line горизонтальная линия рамка"
    },
    {
        "symbol": "━",
        "codePoint": "U+2501",
        "name": "box drawings heavy horizontal",
        "category": "Рамки и линии",
        "keywords": "heavy horizontal box line толстая горизонтальная линия рамка"
    },
    {
        "symbol": "│",
        "codePoint": "U+2502",
        "name": "box drawings light vertical",
        "category": "Рамки и линии",
        "keywords": "light vertical box line вертикальная линия рамка"
    },
    {
        "symbol": "┃",
        "codePoint": "U+2503",
        "name": "box drawings heavy vertical",
        "category": "Рамки и линии",
        "keywords": "heavy vertical box line толстая вертикальная линия рамка"
    },
    {
        "symbol": "┌",
        "codePoint": "U+250C",
        "name": "box drawings light down and right",
        "category": "Рамки и линии",
        "keywords": "light down and right corner легкий угол верхний левый рамка"
    },
    {
        "symbol": "┏",
        "codePoint": "U+250F",
        "name": "box drawings heavy down and right",
        "category": "Рамки и линии",
        "keywords": "heavy down and right corner толстый угол верхний левый рамка"
    },
    {
        "symbol": "┐",
        "codePoint": "U+2510",
        "name": "box drawings light down and left",
        "category": "Рамки и линии",
        "keywords": "light down and left corner легкий угол верхний правый рамка"
    },
    {
        "symbol": "┓",
        "codePoint": "U+2513",
        "name": "box drawings heavy down and left",
        "category": "Рамки и линии",
        "keywords": "heavy down and left corner толстый угол верхний правый рамка"
    },
    {
        "symbol": "└",
        "codePoint": "U+2514",
        "name": "box drawings light up and right",
        "category": "Рамки и линии",
        "keywords": "light up and right corner легкий угол нижний левый рамка"
    },
    {
        "symbol": "┗",
        "codePoint": "U+2517",
        "name": "box drawings heavy up and right",
        "category": "Рамки и линии",
        "keywords": "heavy up and right corner толстый угол нижний левый рамка"
    },
    {
        "symbol": "┘",
        "codePoint": "U+2518",
        "name": "box drawings light up and left",
        "category": "Рамки и линии",
        "keywords": "light up and left corner легкий угол нижний правый рамка"
    },
    {
        "symbol": "┛",
        "codePoint": "U+251B",
        "name": "box drawings heavy up and left",
        "category": "Рамки и линии",
        "keywords": "heavy up and left corner толстый угол нижний правый рамка"
    },
    {
        "symbol": "├",
        "codePoint": "U+251C",
        "name": "box drawings light vertical and right",
        "category": "Рамки и линии",
        "keywords": "light vertical and right tee т образное соединение слева"
    },
    {
        "symbol": "┣",
        "codePoint": "U+2523",
        "name": "box drawings heavy vertical and right",
        "category": "Рамки и линии",
        "keywords": "heavy vertical and right tee толстое т соединение слева"
    },
    {
        "symbol": "┤",
        "codePoint": "U+2524",
        "name": "box drawings light vertical and left",
        "category": "Рамки и линии",
        "keywords": "light vertical and left tee т образное соединение справа"
    },
    {
        "symbol": "┫",
        "codePoint": "U+252B",
        "name": "box drawings heavy vertical and left",
        "category": "Рамки и линии",
        "keywords": "heavy vertical and left tee толстое т соединение справа"
    },
    {
        "symbol": "┬",
        "codePoint": "U+252C",
        "name": "box drawings light down and horizontal",
        "category": "Рамки и линии",
        "keywords": "light down and horizontal tee т образное соединение сверху"
    },
    {
        "symbol": "┳",
        "codePoint": "U+2533",
        "name": "box drawings heavy down and horizontal",
        "category": "Рамки и линии",
        "keywords": "heavy down and horizontal tee толстое т соединение сверху"
    },
    {
        "symbol": "┴",
        "codePoint": "U+2534",
        "name": "box drawings light up and horizontal",
        "category": "Рамки и линии",
        "keywords": "light up and horizontal tee т образное соединение снизу"
    },
    {
        "symbol": "┻",
        "codePoint": "U+253B",
        "name": "box drawings heavy up and horizontal",
        "category": "Рамки и линии",
        "keywords": "heavy up and horizontal tee толстое т соединение снизу"
    },
    {
        "symbol": "┼",
        "codePoint": "U+253C",
        "name": "box drawings light vertical and horizontal",
        "category": "Рамки и линии",
        "keywords": "light vertical and horizontal cross перекрестие рамка"
    },
    {
        "symbol": "╋",
        "codePoint": "U+254B",
        "name": "box drawings heavy vertical and horizontal",
        "category": "Рамки и линии",
        "keywords": "heavy vertical and horizontal cross толстое перекрестие рамка"
    },
    {
        "symbol": "═",
        "codePoint": "U+2550",
        "name": "box drawings double horizontal",
        "category": "Рамки и линии",
        "keywords": "double horizontal box line двойная горизонтальная линия рамка"
    },
    {
        "symbol": "║",
        "codePoint": "U+2551",
        "name": "box drawings double vertical",
        "category": "Рамки и линии",
        "keywords": "double vertical box line двойная вертикальная линия рамка"
    },
    {
        "symbol": "╔",
        "codePoint": "U+2554",
        "name": "box drawings double down and right",
        "category": "Рамки и линии",
        "keywords": "double down and right corner двойной угол верхний левый рамка"
    },
    {
        "symbol": "╗",
        "codePoint": "U+2557",
        "name": "box drawings double down and left",
        "category": "Рамки и линии",
        "keywords": "double down and left corner двойной угол верхний правый рамка"
    },
    {
        "symbol": "╚",
        "codePoint": "U+255A",
        "name": "box drawings double up and right",
        "category": "Рамки и линии",
        "keywords": "double up and right corner двойной угол нижний левый рамка"
    },
    {
        "symbol": "╝",
        "codePoint": "U+255D",
        "name": "box drawings double up and left",
        "category": "Рамки и линии",
        "keywords": "double up and left corner двойной угол нижний правый рамка"
    },
    {
        "symbol": "╠",
        "codePoint": "U+2560",
        "name": "box drawings double vertical and right",
        "category": "Рамки и линии",
        "keywords": "double vertical and right tee двойное т соединение слева"
    },
    {
        "symbol": "╣",
        "codePoint": "U+2563",
        "name": "box drawings double vertical and left",
        "category": "Рамки и линии",
        "keywords": "double vertical and left tee двойное т соединение справа"
    },
    {
        "symbol": "╦",
        "codePoint": "U+2566",
        "name": "box drawings double down and horizontal",
        "category": "Рамки и линии",
        "keywords": "double down and horizontal tee двойное т соединение сверху"
    },
    {
        "symbol": "╩",
        "codePoint": "U+2569",
        "name": "box drawings double up and horizontal",
        "category": "Рамки и линии",
        "keywords": "double up and horizontal tee двойное т соединение снизу"
    },
    {
        "symbol": "╬",
        "codePoint": "U+256C",
        "name": "box drawings double vertical and horizontal",
        "category": "Рамки и линии",
        "keywords": "double vertical and horizontal cross двойное перекрестие рамка"
    },
    {
        "symbol": "╴",
        "codePoint": "U+2574",
        "name": "box drawings light left",
        "category": "Рамки и линии",
        "keywords": "light left короткая линия влево"
    },
    {
        "symbol": "╵",
        "codePoint": "U+2575",
        "name": "box drawings light up",
        "category": "Рамки и линии",
        "keywords": "light up короткая линия вверх"
    },
    {
        "symbol": "╶",
        "codePoint": "U+2576",
        "name": "box drawings light right",
        "category": "Рамки и линии",
        "keywords": "light right короткая линия вправо"
    },
    {
        "symbol": "╷",
        "codePoint": "U+2577",
        "name": "box drawings light down",
        "category": "Рамки и линии",
        "keywords": "light down короткая линия вниз"
    },
    {
        "symbol": "╸",
        "codePoint": "U+2578",
        "name": "box drawings heavy left",
        "category": "Рамки и линии",
        "keywords": "heavy left толстая короткая линия влево"
    },
    {
        "symbol": "╹",
        "codePoint": "U+2579",
        "name": "box drawings heavy up",
        "category": "Рамки и линии",
        "keywords": "heavy up толстая короткая линия вверх"
    },
    {
        "symbol": "╺",
        "codePoint": "U+257A",
        "name": "box drawings heavy right",
        "category": "Рамки и линии",
        "keywords": "heavy right толстая короткая линия вправо"
    },
    {
        "symbol": "╻",
        "codePoint": "U+257B",
        "name": "box drawings heavy down",
        "category": "Рамки и линии",
        "keywords": "heavy down толстая короткая линия вниз"
    }
];

function parseCodepointQuery(value) {
    var query = String(value === undefined || value === null ? "" : value).trim();
    if (!/^u\+/i.test(query))
        return { isCodepointQuery: false, valid: false, codePoint: -1, canonical: "" };

    var match = /^u\+([0-9a-f]{4,6})$/i.exec(query);
    if (!match)
        return { isCodepointQuery: true, valid: false, codePoint: -1, canonical: "" };

    var codePoint = parseInt(match[1], 16);
    var isSurrogate = codePoint >= 0xD800 && codePoint <= 0xDFFF;
    var isNoncharacter = (codePoint >= 0xFDD0 && codePoint <= 0xFDEF)
        || (codePoint & 0xFFFF) === 0xFFFE
        || (codePoint & 0xFFFF) === 0xFFFF;
    var isControl = codePoint <= 0x001F || (codePoint >= 0x007F && codePoint <= 0x009F);
    if (codePoint > 0x10FFFF || isSurrogate || isNoncharacter || isControl)
        return { isCodepointQuery: true, valid: false, codePoint: -1, canonical: "" };

    var hex = codePoint.toString(16).toUpperCase();
    while (hex.length < 4)
        hex = "0" + hex;
    return {
        isCodepointQuery: true,
        valid: true,
        codePoint: codePoint,
        canonical: "U+" + hex
    };
}

function findByCodepoint(value) {
    var parsed = parseCodepointQuery(value);
    if (!parsed.isCodepointQuery || !parsed.valid)
        return null;
    for (var i = 0; i < UNICODE_SYMBOL_ENTRIES.length; ++i) {
        if (UNICODE_SYMBOL_ENTRIES[i].codePoint === parsed.canonical)
            return UNICODE_SYMBOL_ENTRIES[i];
    }
    return null;
}
