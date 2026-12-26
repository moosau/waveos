.pragma library

// What the calculator does with the keys pressed, apart from how it looks: a state, and
// what each key makes of it. Nothing here knows of QML; the window keeps the state and
// hands each key to press().
//
// The expression is worked out in the order of operations (2 + 3 × 4 is 14), with
// brackets. It is a list of tokens, numbers and
// operators and the brackets still open, and a bracket that is closed is worked out there
// and then and its value becomes the operand it stands for. Beside it is the operand being
// typed or shown ("current").
//
// Numbers are JavaScript's (binary, 17 digits), but every result is rounded to 15
// significant digits, which binary holds exactly in decimal, so the artefacts of binary
// fractions never show: 0.1 + 0.2 is 0.3, 1 − 0.9 is 0.1. Typing stops at 15 digits for
// the same reason.

// How many digits a number may be typed with, and are kept of a result.
const DIGITS = 15;
// Beyond these a number is shown as a mantissa and a power of ten, 1.5e20.
const LARGEST_PLAIN = 1e15;
const SMALLEST_PLAIN = 1e-9;
// Fewer digits of a mantissa than a plain number has, so that it fits the display.
const MANTISSA_DIGITS = 10;

// The locale's decimal point and the mark between thousands; the window sets them.
let decimalPoint = ".";
let groupSeparator = ",";

function setLocale(point, separator) {
    decimalPoint = point;
    groupSeparator = separator;
}

// The operators between two numbers. A higher `prec` is worked out first; `right` groups
// to the right (2 ^ 3 ^ 2 is 2 ^ 9). `label` is how it is written in the expression.
const BINARY = {
    "+": { prec: 1, label: "+", apply: (a, b) => a + b },
    "−": { prec: 1, label: "−", apply: (a, b) => a - b },
    "×": { prec: 2, label: "×", apply: (a, b) => a * b },
    "÷": { prec: 2, label: "÷", apply: (a, b) => a / b },
    // xʸ, and its second function yˣ: the number typed after it to the power of the one before.
    "power": { prec: 3, right: true, label: "^", apply: (a, b) => Math.pow(a, b) },
    "ypower": { prec: 3, right: true, label: " yˣ ", apply: (a, b) => Math.pow(b, a) },
    // ʸ√x: the root of the number before, of the degree typed after.
    "root": { prec: 3, right: true, label: " ʸ√ ", apply: (a, b) => root(a, b) },
    // logᵧ, the second function of ln: the logarithm of the number before, to the base after.
    "logy": { prec: 3, label: " logᵧ ", apply: (a, b) => Math.log(a) / Math.log(b) },
    // EE: the number before times ten to the number after, as a number is written 2e3.
    "EE": { prec: 4, label: "e", apply: (a, b) => a * Math.pow(10, b) },
};

// The functions of the number shown: what each does, and how it is written around what it
// works on. `angle` ones take or give an angle, in degrees unless Rad is on.
const UNARY = {
    "square": { apply: x => x * x, write: s => s + "²" },
    "cube": { apply: x => x * x * x, write: s => s + "³" },
    "exp": { apply: x => Math.exp(x), write: s => "e^" + s },
    "tenPower": { apply: x => Math.pow(10, x), write: s => "10^" + s },
    "twoPower": { apply: x => Math.pow(2, x), write: s => "2^" + s },
    "reciprocal": { apply: x => 1 / x, write: s => "1/" + s },
    "sqrt": { apply: x => Math.sqrt(x), write: s => "√" + s },
    "cbrt": { apply: x => Math.cbrt(x), write: s => "∛" + s },
    "ln": { apply: x => Math.log(x), write: s => "ln(" + s + ")" },
    "log10": { apply: x => Math.log10(x), write: s => "log(" + s + ")" },
    "log2": { apply: x => Math.log2(x), write: s => "log₂(" + s + ")" },
    "factorial": { apply: x => factorial(x), write: s => s + "!" },
    "sin": { angleIn: true, apply: x => Math.sin(x), write: s => "sin(" + s + ")" },
    "cos": { angleIn: true, apply: x => Math.cos(x), write: s => "cos(" + s + ")" },
    "tan": { angleIn: true, apply: x => tangent(x), write: s => "tan(" + s + ")" },
    "asin": { angleOut: true, apply: x => Math.asin(x), write: s => "sin⁻¹(" + s + ")" },
    "acos": { angleOut: true, apply: x => Math.acos(x), write: s => "cos⁻¹(" + s + ")" },
    "atan": { angleOut: true, apply: x => Math.atan(x), write: s => "tan⁻¹(" + s + ")" },
    "sinh": { apply: x => Math.sinh(x), write: s => "sinh(" + s + ")" },
    "cosh": { apply: x => Math.cosh(x), write: s => "cosh(" + s + ")" },
    "tanh": { apply: x => Math.tanh(x), write: s => "tanh(" + s + ")" },
    "asinh": { apply: x => Math.asinh(x), write: s => "sinh⁻¹(" + s + ")" },
    "acosh": { apply: x => Math.acosh(x), write: s => "cosh⁻¹(" + s + ")" },
    "atanh": { apply: x => Math.atanh(x), write: s => "tanh⁻¹(" + s + ")" },
};

const CONSTANTS = {
    "pi": { value: () => Math.PI, label: "π" },
    "e": { value: () => Math.E, label: "e" },
    "rand": { value: () => round(Math.random()), label: null },
};

// Rounded to the digits kept. Zero is never negative.
function round(x) {
    if (!isFinite(x) || x === 0) {
        return x === 0 ? 0 : x;
    }
    return Number(x.toPrecision(DIGITS));
}

// The y-th root of x; an odd root of a negative number is negative.
function root(x, y) {
    if (x < 0 && Math.abs(y % 2) === 1) {
        return -Math.pow(-x, 1 / y);
    }
    return Math.pow(x, 1 / y);
}

// The tangent, with no answer where it has none (an odd multiple of a right angle), not
// the huge number binary's π gives there.
function tangent(x) {
    const turns = x / (Math.PI / 2);
    if (Math.abs(turns - Math.round(turns)) < 1e-12 && Math.round(turns) % 2 !== 0) {
        return NaN;
    }
    return Math.tan(x);
}

// x!: counted up for a whole number, Γ(x + 1) for any other; none for a negative whole one.
function factorial(x) {
    if (x < 0 && Number.isInteger(x)) {
        return NaN;
    }
    if (Number.isInteger(x)) {
        if (x > 170) {
            return Infinity;
        }
        let product = 1;
        for (let i = 2; i <= x; ++i) {
            product *= i;
        }
        return product;
    }
    // To the 14 digits the approximation is good for.
    return Number(gamma(x + 1).toPrecision(DIGITS - 1));
}

// Lanczos's approximation of Γ.
function gamma(z) {
    if (z < 0.5) {
        return Math.PI / (Math.sin(Math.PI * z) * gamma(1 - z));
    }
    const g = 7;
    const c = [0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313,
               -176.61502916214059, 12.507343278686905, -0.13857109526572012,
               9.9843695780195716e-6, 1.5056327351493116e-7];
    z -= 1;
    let a = c[0];
    const t = z + g + 0.5;
    for (let i = 1; i < g + 2; ++i) {
        a += c[i] / (z + i);
    }
    return Math.sqrt(2 * Math.PI) * Math.pow(t, z + 0.5) * Math.exp(-t) * a;
}

// ---- the state ----------------------------------------------------------------------------

// The operand when nothing has been typed: a value shown, not yet part of the expression.
function shown(value) {
    return { value: value, text: null, entered: false, label: null };
}

// An operand that is part of the expression: a result, a constant, a function's answer.
function operand(value, label) {
    return { value: value, text: null, entered: true, label: label };
}

// An operand being typed: `text` as typed, with "." for the point and "-" for the sign.
function typed(text) {
    return { value: Number(text), text: text, entered: true, label: null };
}

// A calculator just switched on. What outlives clearing (the memory, degrees or radians)
// is carried over from `kept`, if given.
function initial(kept) {
    return {
        tokens: [],
        current: shown(0),
        // The expression just worked out by =, shown above the result until a key is pressed.
        result: null,
        // What = does again when pressed straight after =: the last operator and its operand.
        repeat: null,
        memory: kept ? kept.memory : 0,
        hasMemory: kept ? kept.hasMemory : false,
        radians: kept ? kept.radians : false,
        second: kept ? kept.second : false,
        // Set by = for one state: what was worked out, for the history.
        evaluated: null,
    };
}

function copy(state) {
    const next = Object.assign({}, state);
    next.tokens = state.tokens.slice();
    next.evaluated = null;
    return next;
}

function isError(state) {
    return !isFinite(state.current.value);
}

// The number the display shows.
function value(state) {
    return state.current.value;
}

// The operand as the expression writes it.
function labelOf(current) {
    if (current.label !== null) {
        return current.label;
    }
    return current.text !== null ? formatEntry(current.text) : formatValue(current.value);
}

// The last token, or null.
function last(tokens) {
    return tokens.length ? tokens[tokens.length - 1] : null;
}

// Whether the operator just pressed is still waiting for its operand: the window shows it
// held, and ⌫ takes it back.
function pendingOperator(state) {
    const token = last(state.tokens);
    return token !== null && token.t === "op" && !state.current.entered ? token.op : "";
}

// Whether the clear key is ⌫ (something typed or an operator to take back) or AC.
function canDelete(state) {
    if (isError(state) || state.result !== null) {
        return false;
    }
    const current = state.current;
    return (current.text !== null && current.text !== "0") || pendingOperator(state) !== "";
}

// Works the tokens out, in the order of operations. With a `floor`, only the operators at
// least that strong at the end are worked out, and not past an open bracket: what the
// display shows when an operator of that strength is pressed (after 2 + 3 ×, still 3).
function reduce(tokens, floor) {
    const values = [];
    const ops = [];
    const applyTop = () => {
        const op = ops.pop();
        const b = values.pop();
        const a = values.pop();
        values.push(round(BINARY[op].apply(a, b)));
    };
    for (const token of tokens) {
        if (token.t === "num") {
            values.push(token.v);
        } else if (token.t === "(") {
            ops.push("(");
        } else {
            const incoming = BINARY[token.op];
            while (ops.length && ops[ops.length - 1] !== "(") {
                const top = BINARY[ops[ops.length - 1]];
                if (top.prec > incoming.prec || (top.prec === incoming.prec && !incoming.right)) {
                    applyTop();
                } else {
                    break;
                }
            }
            ops.push(token.op);
        }
    }
    while (ops.length) {
        const top = ops[ops.length - 1];
        if (top === "(") {
            if (floor !== undefined) {
                break;
            }
            ops.pop();
            continue;
        }
        if (floor !== undefined && BINARY[top].prec < floor) {
            break;
        }
        applyTop();
    }
    return values.length ? values[values.length - 1] : 0;
}

function numberToken(current) {
    return { t: "num", v: current.value, text: current.text, l: labelOf(current) };
}

function expressionOf(tokens) {
    return tokens.map(token => token.l).join("");
}

// ---- the keys -----------------------------------------------------------------------------

function digit(state, d) {
    const current = state.current;
    if (current.text === null || state.result !== null) {
        state.current = typed(d === "." ? "0." : d);
        return;
    }
    const text = current.text;
    if (d === ".") {
        if (!text.includes(".")) {
            state.current = typed(text + ".");
        }
        return;
    }
    if (text.replace(/[^0-9]/g, "").length >= DIGITS) {
        return;
    }
    const replacesZero = text === "0" || text === "-0";
    state.current = typed(replacesZero ? text.slice(0, -1) + d : text + d);
}

function binary(state, op) {
    const pending = pendingOperator(state);
    if (pending !== "") {
        // Another operator in place of the one just pressed.
        state.tokens[state.tokens.length - 1] = { t: "op", op: op, l: BINARY[op].label };
        state.current = shown(reduce(state.tokens.slice(0, -1), BINARY[op].prec));
        return;
    }
    state.tokens.push(numberToken(state.current));
    state.current = shown(reduce(state.tokens, BINARY[op].prec));
    state.tokens.push({ t: "op", op: op, l: BINARY[op].label });
}

function equals(state) {
    if (state.result !== null && state.repeat !== null) {
        // = again: the last operation again, on the result.
        const r = state.repeat;
        const before = state.current;
        const v = round(BINARY[r.op].apply(before.value, r.v));
        const expression = labelOf(before) + BINARY[r.op].label + r.l;
        finish(state, v, expression);
        return;
    }
    const tokens = state.tokens.concat([numberToken(state.current)]);
    if (tokens.length === 1) {
        return;
    }
    let lastOp = null;
    for (let i = tokens.length - 1; i >= 0; --i) {
        if (tokens[i].t === "op") {
            lastOp = tokens[i].op;
            break;
        }
    }
    const open = tokens.filter(token => token.t === "(").length;
    const expression = expressionOf(tokens) + ")".repeat(open);
    const right = last(tokens);
    finish(state, reduce(tokens), expression);
    state.repeat = lastOp !== null ? { op: lastOp, v: right.v, l: right.l } : null;
}

function finish(state, v, expression) {
    state.tokens = [];
    state.current = operand(v, null);
    state.result = expression;
    state.evaluated = { expression: expression, value: v };
}

function unary(state, name) {
    const fn = UNARY[name];
    const current = state.current;
    let x = current.value;
    if (fn.angleIn && !state.radians) {
        x = x * Math.PI / 180;
    }
    let v = fn.apply(x);
    if (fn.angleOut && !state.radians) {
        v = v * 180 / Math.PI;
    }
    // What is left of binary's π where the answer is nought (sin 180°).
    if ((fn.angleIn || fn.angleOut) && Math.abs(v) < 1e-14) {
        v = 0;
    }
    state.current = operand(round(v), fn.write(bracketed(labelOf(current))));
}

// A label as the operand of a function: in brackets if it is more than a number.
function bracketed(label) {
    return /^[-0-9.,\s  πe]+$/.test(label) || /^\(.*\)$/.test(label) ? label : "(" + label + ")";
}

function percent(state) {
    const current = state.current;
    const token = last(state.tokens);
    let v = current.value / 100;
    // After + or −, a share of what it is added to: 50 + 10 % is 50 + 5.
    if (token !== null && token.t === "op" && (token.op === "+" || token.op === "−")) {
        v = reduce(state.tokens.slice(0, -1), BINARY["+"].prec) * current.value / 100;
    }
    state.current = operand(round(v), labelOf(current) + "%");
}

function negate(state) {
    const current = state.current;
    if (!current.entered) {
        // Nothing typed yet: a negative number is begun.
        state.current = typed("-0");
        return;
    }
    if (current.text !== null && state.result === null) {
        state.current = typed(current.text.startsWith("-") ? current.text.slice(1) : "-" + current.text);
        return;
    }
    const v = current.value === 0 ? 0 : -current.value;
    state.current = operand(v, current.label === null ? null : "-" + bracketed(current.label));
}

function backspace(state) {
    const current = state.current;
    if (pendingOperator(state) !== "") {
        // Takes the operator back, and the operand before it is being typed again.
        state.tokens.pop();
        const token = state.tokens.pop();
        state.current = token.text !== null ? typed(token.text) : operand(token.v, token.l);
        return;
    }
    if (current.text === null) {
        return;
    }
    let text = current.text.slice(0, -1);
    if (text === "" || text === "-") {
        text = "0";
    }
    state.current = typed(text);
}

function openBracket(state) {
    if (state.current.entered && state.result === null) {
        // A number and then a bracket: the two multiplied, 2(3 + 4).
        state.tokens.push(numberToken(state.current));
        state.tokens.push({ t: "op", op: "×", l: "×" });
    } else if (state.result !== null) {
        state.tokens = [];
    }
    state.tokens.push({ t: "(", l: "(" });
    state.current = shown(0);
}

function closeBracket(state) {
    let at = -1;
    for (let i = state.tokens.length - 1; i >= 0; --i) {
        if (state.tokens[i].t === "(") {
            at = i;
            break;
        }
    }
    if (at < 0) {
        return;
    }
    const inside = state.tokens.slice(at + 1).concat([numberToken(state.current)]);
    state.tokens = state.tokens.slice(0, at);
    state.current = operand(reduce(inside), "(" + expressionOf(inside) + ")");
}

function memory(state, key) {
    const v = state.current.value;
    if (key === "mc") {
        state.memory = 0;
        state.hasMemory = false;
    } else if (key === "m+" || key === "m-") {
        state.memory = round(state.memory + (key === "m+" ? v : -v));
        state.hasMemory = true;
        // What was typed is finished: the next digit starts a new number.
        if (state.current.text !== null) {
            state.current = operand(v, labelOf(state.current));
        }
    } else if (key === "mr") {
        state.current = operand(state.memory, null);
    }
}

// The keys, by name: "0" to "9", ".", the operators "+", "−", "×", "÷", "power",
// "ypower", "root", "logy", "EE", "=", "%", "negate", "back", "clear" (AC), "escape",
// "(", ")", the names of UNARY and CONSTANTS, "mc", "m+", "m-", "mr", "angle" (Rad/Deg),
// "second" (2nd). Gives the state after it, a new object; `state` is left as it was.
function press(state, key) {
    let next = copy(state);
    const isDigit = /^[0-9.]$/.test(key);
    const fresh = isDigit || key in CONSTANTS || key === "mr" || key === "(";

    if (key === "clear" || (key === "escape" && !canDelete(state))) {
        return initial(state);
    }
    if (key === "angle") {
        next.radians = !next.radians;
        return next;
    }
    if (key === "second") {
        next.second = !next.second;
        return next;
    }
    if (key === "mc") {
        memory(next, key);
        return next;
    }
    if (isError(state)) {
        // Only what starts a new number goes on from an error; ⌫ clears it.
        if (key === "back") {
            return initial(state);
        }
        if (!fresh) {
            return state;
        }
        next = initial(state);
    }

    // After =, a number starts a new calculation; anything else goes on from the result.
    if (state.result !== null && fresh) {
        next.tokens = [];
    }

    if (isDigit) {
        digit(next, key);
    } else if (key in BINARY) {
        binary(next, key);
    } else if (key === "=") {
        equals(next);
    } else if (key in UNARY) {
        unary(next, key);
    } else if (key in CONSTANTS) {
        const c = CONSTANTS[key];
        next.current = operand(c.value(), c.label);
    } else if (key === "%") {
        percent(next);
    } else if (key === "negate") {
        negate(next);
    } else if (key === "back") {
        backspace(next);
    } else if (key === "escape") {
        // C: what is being typed goes, the rest of the expression stays.
        next.current = shown(0);
    } else if (key === "(") {
        openBracket(next);
    } else if (key === ")") {
        closeBracket(next);
    } else if (key === "m+" || key === "m-" || key === "mr") {
        memory(next, key);
    } else {
        return state;
    }

    if (key !== "=") {
        next.result = null;
        next.repeat = null;
    }
    return next;
}

// A number pasted in: the value, or NaN if the text is not a number. The locale's marks
// are understood, and so are the plain ones.
function parse(text) {
    let s = String(text).trim().replace(/[\s  ]/g, "").replace(/−/g, "-");
    if (groupSeparator !== "") {
        s = s.split(groupSeparator).join("");
    }
    if (decimalPoint !== ".") {
        s = s.split(decimalPoint).join(".");
    }
    return /^[-+]?(\d+\.?\d*|\.\d+)(e[-+]?\d+)?$/i.test(s) ? Number(s) : NaN;
}

// Puts a pasted number in place of the operand.
function paste(state, text) {
    const v = parse(text);
    return isNaN(v) ? state : recall(state, v);
}

// Puts a number (pasted, or a result from the history) in place of the operand.
function recall(state, v) {
    let next = isError(state) ? initial(state) : copy(state);
    if (state.result !== null) {
        next.tokens = [];
        next.result = null;
        next.repeat = null;
    }
    next.current = operand(round(v), null);
    return next;
}

// ---- writing numbers ----------------------------------------------------------------------

// The digits before the point, in groups of three.
function grouped(digits) {
    let out = "";
    for (let i = 0; i < digits.length; ++i) {
        if (i > 0 && (digits.length - i) % 3 === 0) {
            out += groupSeparator;
        }
        out += digits[i];
    }
    return out;
}

// A number as typed, with the locale's marks: the point and the noughts after it stay.
function formatEntry(text) {
    const negative = text.startsWith("-");
    const body = negative ? text.slice(1) : text;
    const point = body.indexOf(".");
    const whole = point < 0 ? body : body.slice(0, point);
    const fraction = point < 0 ? null : body.slice(point + 1);
    return (negative ? "-" : "") + grouped(whole) + (fraction === null ? "" : decimalPoint + fraction);
}

// A number worked out, as the display shows it.
function formatValue(v) {
    if (isNaN(v)) {
        return "Not a number";
    }
    if (!isFinite(v)) {
        return "Error";
    }
    v = round(v);
    if (v === 0) {
        return "0";
    }
    const size = Math.abs(v);
    if (size >= LARGEST_PLAIN || size < SMALLEST_PLAIN) {
        const parts = v.toExponential(MANTISSA_DIGITS - 1).split("e");
        let mantissa = parts[0].replace(/\.?0+$/, "");
        const exponent = parts[1].replace("+", "");
        return mantissa.replace(".", decimalPoint) + "e" + exponent;
    }
    const before = Math.floor(Math.log10(size)) + 1;
    const places = Math.max(0, Math.min(20, DIGITS - before));
    let text = v.toFixed(places);
    if (text.includes(".")) {
        text = text.replace(/0+$/, "").replace(/\.$/, "");
    }
    return formatEntry(text);
}

// The number the display shows, written.
function displayText(state) {
    const current = state.current;
    return current.text !== null && state.result === null ? formatEntry(current.text) : formatValue(current.value);
}

// The line above it: the expression so far, or the one just worked out.
function expressionText(state) {
    if (state.result !== null) {
        return state.result;
    }
    return expressionOf(state.tokens) + (state.current.entered ? labelOf(state.current) : "");
}

// What copying takes: the number shown, without the marks between thousands, so that
// another program reads it as a number.
function copyText(state) {
    if (isError(state)) {
        return "";
    }
    const text = displayText(state);
    return groupSeparator === "" ? text : text.split(groupSeparator).join("");
}
