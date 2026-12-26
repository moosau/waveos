.pragma library

// Programmer mode's calculator: whole numbers of 64 bits, typed and shown in octal, decimal
// or hexadecimal, with the bitwise operators, shifts and rotations, and arithmetic that
// wraps round at 64 bits as a machine's does. A division drops what is after the point
// (99 ÷ 10 is 9).
//
// Qt's JavaScript has no BigInt, and its numbers hold only 53 bits exactly, so a number
// here is four 16-bit pieces, the lowest first, and the arithmetic is done on those. The
// expression is worked out as engine.js works out Basic's, in the order of operations and
// with brackets: the tokens so far, and the operand being typed or shown ("current").
//
// In decimal a number is signed (two's complement: all 64 bits set is −1); in octal and
// hexadecimal it is the 64 bits as they are.

// ---- 64-bit whole numbers -----------------------------------------------------------------

const ZERO = [0, 0, 0, 0];
const ONE = [1, 0, 0, 0];
const TWO_64 = 18446744073709551616;

function isZero(a) {
    return a[0] === 0 && a[1] === 0 && a[2] === 0 && a[3] === 0;
}

function equal(a, b) {
    return a[0] === b[0] && a[1] === b[1] && a[2] === b[2] && a[3] === b[3];
}

// The pieces of a JavaScript number, truncated to a whole one and wrapped to 64 bits.
function fromNumber(n) {
    n = Math.trunc(Number(n));
    if (!isFinite(n)) {
        return ZERO;
    }
    const negative = n < 0;
    n = Math.abs(n) % TWO_64;
    const out = [];
    for (let i = 0; i < 4; ++i) {
        out.push(n % 65536);
        n = Math.floor(n / 65536);
    }
    return negative ? negate(out) : out;
}

// As a JavaScript number, signed or not (exact up to 2^53, rounded beyond).
function toNumber(a, signed) {
    if (signed && isNegative(a)) {
        return -toNumber(negate(a), false);
    }
    return ((a[3] * 65536 + a[2]) * 65536 + a[1]) * 65536 + a[0];
}

function isNegative(a) {
    return (a[3] & 0x8000) !== 0;
}

function add(a, b) {
    const out = [];
    let carry = 0;
    for (let i = 0; i < 4; ++i) {
        const s = a[i] + b[i] + carry;
        out.push(s & 0xffff);
        carry = s >>> 16;
    }
    return out;
}

function not(a) {
    return a.map(x => ~x & 0xffff);
}

// The two's complement: 0 − a.
function negate(a) {
    return add(not(a), ONE);
}

function subtract(a, b) {
    return add(a, negate(b));
}

function and(a, b) {
    return a.map((x, i) => x & b[i]);
}

function or(a, b) {
    return a.map((x, i) => x | b[i]);
}

function xor(a, b) {
    return a.map((x, i) => x ^ b[i]);
}

// The product, wrapped: the pieces' products that land past 64 bits are left out.
function multiply(a, b) {
    const sums = [0, 0, 0, 0];
    for (let i = 0; i < 4; ++i) {
        for (let j = 0; i + j < 4; ++j) {
            sums[i + j] += a[i] * b[j];
        }
    }
    const out = [];
    let carry = 0;
    for (let k = 0; k < 4; ++k) {
        const total = sums[k] + carry;
        out.push(total % 65536);
        carry = Math.floor(total / 65536);
    }
    return out;
}

// Bit `i` (0 the lowest, 63 the highest): 0 or 1.
function bit(a, i) {
    return (a[i >> 4] >> (i & 15)) & 1;
}

function withBit(a, i, on) {
    const out = a.slice();
    const mask = 1 << (i & 15);
    out[i >> 4] = on ? (out[i >> 4] | mask) : (out[i >> 4] & ~mask & 0xffff);
    return out;
}

function shiftLeftOne(a) {
    return [(a[0] << 1) & 0xffff,
            ((a[1] << 1) | (a[0] >> 15)) & 0xffff,
            ((a[2] << 1) | (a[1] >> 15)) & 0xffff,
            ((a[3] << 1) | (a[2] >> 15)) & 0xffff];
}

// Logical: noughts come in at the top, as the bit field shows.
function shiftRightOne(a) {
    return [((a[0] >> 1) | (a[1] << 15)) & 0xffff,
            ((a[1] >> 1) | (a[2] << 15)) & 0xffff,
            ((a[2] >> 1) | (a[3] << 15)) & 0xffff,
            a[3] >> 1];
}

// By `b` places; 64 or more leaves nothing.
function shiftLeft(a, b) {
    const n = shiftCount(b);
    let out = a;
    for (let i = 0; i < n; ++i) {
        out = shiftLeftOne(out);
    }
    return n >= 64 ? ZERO : out;
}

function shiftRight(a, b) {
    const n = shiftCount(b);
    let out = a;
    for (let i = 0; i < n; ++i) {
        out = shiftRightOne(out);
    }
    return n >= 64 ? ZERO : out;
}

// How far a shift goes: the number as unsigned, 64 at most.
function shiftCount(b) {
    return b[1] || b[2] || b[3] ? 64 : Math.min(64, b[0]);
}

// The bit that leaves one end comes in at the other.
function rotateLeft(a) {
    return withBit(shiftLeftOne(a), 0, bit(a, 63));
}

function rotateRight(a) {
    return withBit(shiftRightOne(a), 63, bit(a, 0));
}

// The eight bytes in the other order (byte flip).
function flipBytes(a) {
    const bytes = [];
    for (let i = 0; i < 4; ++i) {
        bytes.push(a[i] & 0xff, a[i] >> 8);
    }
    bytes.reverse();
    return [0, 1, 2, 3].map(i => bytes[2 * i] | (bytes[2 * i + 1] << 8));
}

// The four 16-bit words in the other order (word flip).
function flipWords(a) {
    return a.slice().reverse();
}

function compare(a, b) {
    for (let i = 3; i >= 0; --i) {
        if (a[i] !== b[i]) {
            return a[i] < b[i] ? -1 : 1;
        }
    }
    return 0;
}

// The quotient and remainder of unsigned numbers, a bit at a time; null for ÷ 0.
function divideUnsigned(a, b) {
    if (isZero(b)) {
        return null;
    }
    let q = ZERO;
    let r = ZERO;
    for (let i = 63; i >= 0; --i) {
        r = withBit(shiftLeftOne(r), 0, bit(a, i));
        if (compare(r, b) >= 0) {
            r = subtract(r, b);
            q = withBit(q, i, 1);
        }
    }
    return { q: q, r: r };
}

// Signed, as C divides: the quotient towards nought, the remainder with the sign of the
// number divided.
function divideSigned(a, b) {
    const na = isNegative(a);
    const nb = isNegative(b);
    const d = divideUnsigned(na ? negate(a) : a, nb ? negate(b) : b);
    if (d === null) {
        return null;
    }
    return { q: na !== nb ? negate(d.q) : d.q, r: na ? negate(d.r) : d.r };
}

// Divided by a small number, from the top piece down.
function divideSmall(a, k) {
    const q = [0, 0, 0, 0];
    let rem = 0;
    for (let i = 3; i >= 0; --i) {
        const cur = rem * 65536 + a[i];
        q[i] = Math.floor(cur / k);
        rem = cur % k;
    }
    return { q: q, r: rem };
}

const DIGITS = "0123456789ABCDEF";

// The digits of the number in `base`; in decimal, signed.
function toText(a, base) {
    if (base === 10 && isNegative(a)) {
        return "-" + toText(negate(a), 0);
    }
    const k = base === 0 ? 10 : base;
    if (isZero(a)) {
        return "0";
    }
    let out = "";
    let v = a;
    while (!isZero(v)) {
        const d = divideSmall(v, k);
        out = DIGITS[d.r] + out;
        v = d.q;
    }
    return out;
}

// Digits in `base` as a number, or null if there are none, one is not of the base, or
// the number needs more than 64 bits.
function fromText(text, base) {
    if (text === "") {
        return null;
    }
    let v = ZERO;
    const factor = fromNumber(base);
    for (const c of text.toUpperCase()) {
        const d = DIGITS.indexOf(c);
        if (d < 0 || d >= base) {
            return null;
        }
        // The top must be free for the shift by a digit, or it would wrap.
        const shifted = multiply(v, factor);
        if (compare(divideUnsigned(shifted, factor).q, v) !== 0) {
            return null;
        }
        const next = add(shifted, fromNumber(d));
        if (compare(next, shifted) < 0) {
            return null;
        }
        v = next;
    }
    return v;
}

// ---- the expression -----------------------------------------------------------------------

// The operators between two numbers, by strength as C has them: × ÷ mod, then + −, then
// the shifts, then AND, XOR, OR and NOR. `apply` gives null where there is no answer.
const BINARY = {
    "×": { prec: 6, label: "×", apply: multiply },
    "÷": { prec: 6, label: "÷", apply: (a, b) => { const d = divideSigned(a, b); return d && d.q; } },
    "mod": { prec: 6, label: " mod ", apply: (a, b) => { const d = divideSigned(a, b); return d && d.r; } },
    "+": { prec: 5, label: "+", apply: add },
    "−": { prec: 5, label: "−", apply: subtract },
    "shiftLeftY": { prec: 4, label: "<<", apply: shiftLeft },
    "shiftRightY": { prec: 4, label: ">>", apply: shiftRight },
    "AND": { prec: 3, label: " AND ", apply: and },
    "XOR": { prec: 2, label: " XOR ", apply: xor },
    "OR": { prec: 1, label: " OR ", apply: or },
    "NOR": { prec: 1, label: " NOR ", apply: (a, b) => not(or(a, b)) },
};

// The keys that change the number shown at once: NOT is the one's complement, NEG the
// two's; << and >> shift by one place, RoL and RoR rotate by one.
const UNARY = {
    "NOT": { apply: not, write: s => "NOT(" + s + ")" },
    "NEG": { apply: negate, write: s => "NEG(" + s + ")" },
    "shiftLeft": { apply: shiftLeftOne, write: s => s + "<<1" },
    "shiftRight": { apply: shiftRightOne, write: s => s + ">>1" },
    "RoL": { apply: rotateLeft, write: s => "RoL(" + s + ")" },
    "RoR": { apply: rotateRight, write: s => "RoR(" + s + ")" },
    "flip8": { apply: flipBytes, write: s => "flip₈(" + s + ")" },
    "flip16": { apply: flipWords, write: s => "flip₁₆(" + s + ")" },
};

// The mark between thousands, in decimal; the window sets it.
let groupSeparator = ",";

function setLocale(separator) {
    groupSeparator = separator;
}

function shown(v) {
    return { v: v, text: null, entered: false, label: null };
}

function operand(v, label) {
    return { v: v, text: null, entered: true, label: label };
}

function typedIn(text, base) {
    return { v: fromText(text, base) || ZERO, text: text, entered: true, label: null };
}

// A calculator just switched on, in `base` (or kept's).
function initial(kept) {
    return {
        base: kept ? kept.base : 10,
        tokens: [],
        current: shown(ZERO),
        result: null,
        repeat: null,
        error: false,
        evaluated: null,
    };
}

function copy(state) {
    const next = Object.assign({}, state);
    next.tokens = state.tokens.slice();
    next.evaluated = null;
    return next;
}

function last(tokens) {
    return tokens.length ? tokens[tokens.length - 1] : null;
}

// A number written in the state's base, as the display writes it.
function format(v, base) {
    const text = toText(v, base);
    return base === 10 ? grouped(text) : text;
}

function grouped(text) {
    const negative = text.startsWith("-");
    const digits = negative ? text.slice(1) : text;
    let out = "";
    for (let i = 0; i < digits.length; ++i) {
        if (i > 0 && (digits.length - i) % 3 === 0) {
            out += groupSeparator;
        }
        out += digits[i];
    }
    return (negative ? "-" : "") + out;
}

function labelOf(current, base) {
    if (current.label !== null) {
        return current.label;
    }
    return format(current.v, base);
}

function numberToken(current, base) {
    return { t: "num", v: current.v, text: current.text, l: labelOf(current, base) };
}

function expressionOf(tokens) {
    return tokens.map(token => token.l).join("");
}

function pendingOperator(state) {
    const token = last(state.tokens);
    return token !== null && token.t === "op" && !state.current.entered ? token.op : "";
}

// Whether ⌫ has something to take back, and the clear key is C rather than AC.
function canDelete(state) {
    if (state.error || state.result !== null) {
        return false;
    }
    const current = state.current;
    return (current.text !== null && current.text !== "0") || pendingOperator(state) !== "";
}

// Works the tokens out; with a `floor`, only the operators that strong at the end. Throws
// where an operator has no answer (÷ 0).
function reduce(tokens, floor) {
    const values = [];
    const ops = [];
    const applyTop = () => {
        const op = ops.pop();
        const b = values.pop();
        const a = values.pop();
        const v = BINARY[op].apply(a, b);
        if (v === null) {
            throw new Error("no answer");
        }
        values.push(v);
    };
    for (const token of tokens) {
        if (token.t === "num") {
            values.push(token.v);
        } else if (token.t === "(") {
            ops.push("(");
        } else {
            const incoming = BINARY[token.op];
            while (ops.length && ops[ops.length - 1] !== "(" && BINARY[ops[ops.length - 1]].prec >= incoming.prec) {
                applyTop();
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
    return values.length ? values[values.length - 1] : ZERO;
}

// The digits a key types: "0" to "9", "A" to "F", and "00" and "FF", if the base has them.
function digitsOf(key) {
    return /^([0-9A-F]|00|FF)$/.test(key) ? key : null;
}

function validDigits(digits, base) {
    for (const c of digits) {
        if (DIGITS.indexOf(c) >= base) {
            return false;
        }
    }
    return true;
}

function typeDigits(state, digits) {
    const current = state.current;
    const base = state.base;
    let text = current.text === null || state.result !== null ? "" : current.text;
    for (const c of digits) {
        const next = text === "0" ? c : text + c;
        const v = fromText(next, base);
        // Not past 64 bits; in decimal, not past the largest positive number.
        if (v === null || (base === 10 && isNegative(v))) {
            break;
        }
        text = next;
    }
    state.current = typedIn(text === "" ? "0" : text, base);
}

function binary(state, op) {
    if (pendingOperator(state) !== "") {
        state.tokens[state.tokens.length - 1] = { t: "op", op: op, l: BINARY[op].label };
        state.current = shown(reduce(state.tokens.slice(0, -1), BINARY[op].prec));
        return;
    }
    state.tokens.push(numberToken(state.current, state.base));
    state.current = shown(reduce(state.tokens, BINARY[op].prec));
    state.tokens.push({ t: "op", op: op, l: BINARY[op].label });
}

function equals(state) {
    if (state.result !== null && state.repeat !== null) {
        const r = state.repeat;
        const v = BINARY[r.op].apply(state.current.v, r.v);
        if (v === null) {
            throw new Error("no answer");
        }
        finish(state, v, labelOf(state.current, state.base) + BINARY[r.op].label + r.l);
        return;
    }
    const tokens = state.tokens.concat([numberToken(state.current, state.base)]);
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
    const label = labelOf(current, state.base);
    state.current = operand(fn.apply(current.v), fn.write(/^[-0-9A-F,.\s  ]+$/.test(label) ? label : "(" + label + ")"));
}

function backspace(state) {
    if (pendingOperator(state) !== "") {
        state.tokens.pop();
        const token = state.tokens.pop();
        state.current = token.text !== null ? typedIn(token.text, state.base) : operand(token.v, token.l);
        return;
    }
    const current = state.current;
    if (current.text === null) {
        return;
    }
    const text = current.text.slice(0, -1);
    state.current = typedIn(text === "" ? "0" : text, state.base);
}

function openBracket(state) {
    if (state.current.entered && state.result === null) {
        state.tokens.push(numberToken(state.current, state.base));
        state.tokens.push({ t: "op", op: "×", l: "×" });
    } else if (state.result !== null) {
        state.tokens = [];
    }
    state.tokens.push({ t: "(", l: "(" });
    state.current = shown(ZERO);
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
    const inside = state.tokens.slice(at + 1).concat([numberToken(state.current, state.base)]);
    state.tokens = state.tokens.slice(0, at);
    state.current = operand(reduce(inside), "(" + expressionOf(inside) + ")");
}

// The keys, by name: the digits "0" to "9" and "A" to "F", "00", "FF", the names of
// BINARY and UNARY, "=", "(", ")", "back", "clear" (AC) and "escape" (C, or AC when there
// is nothing to clear). Gives the state after it, a new object.
function press(state, key) {
    const digits = digitsOf(key);
    if (digits !== null && !validDigits(digits, state.base)) {
        return state;
    }
    const fresh = digits !== null || key === "(";
    if (key === "clear" || (key === "escape" && !canDelete(state))) {
        return initial(state);
    }
    if (state.error) {
        if (key === "back") {
            return initial(state);
        }
        if (!fresh) {
            return state;
        }
        state = initial(state);
    }
    let next = copy(state);
    if (state.result !== null && fresh) {
        next.tokens = [];
    }
    try {
        if (digits !== null) {
            typeDigits(next, digits);
        } else if (key in BINARY) {
            binary(next, key);
        } else if (key === "=") {
            equals(next);
        } else if (key in UNARY) {
            unary(next, key);
        } else if (key === "back") {
            backspace(next);
        } else if (key === "escape") {
            next.current = shown(ZERO);
        } else if (key === "(") {
            openBracket(next);
        } else if (key === ")") {
            closeBracket(next);
        } else {
            return state;
        }
    } catch (e) {
        // ÷ 0 or mod 0: no answer, until a number or AC.
        next = initial(state);
        next.error = true;
        return next;
    }
    if (key !== "=") {
        next.result = null;
        next.repeat = null;
    }
    return next;
}

// Another base: the number shown stays, written in it; what was being typed is finished.
function setBase(state, base) {
    const next = copy(state);
    next.base = base;
    if (next.current.text !== null) {
        next.current = operand(next.current.v, null);
    }
    return next;
}

// Bit `i` of the number shown turned over, as a click on it in the bit field does.
function toggleBit(state, i) {
    const next = state.error ? initial(state) : copy(state);
    if (state.result !== null) {
        next.tokens = [];
        next.result = null;
        next.repeat = null;
    }
    const v = next.current.v;
    next.current = operand(withBit(v, i, !bit(v, i)), null);
    return next;
}

// A number (from Basic or Scientific, or the history) as the operand: its whole part.
function recall(state, v) {
    const next = state.error ? initial(state) : copy(state);
    if (state.result !== null) {
        next.tokens = [];
        next.result = null;
        next.repeat = null;
    }
    next.current = operand(Array.isArray(v) ? v : fromNumber(v), null);
    return next;
}

// A pasted number in the state's base (hexadecimal may start 0x), or the state as it was.
function paste(state, text) {
    let s = String(text).trim().replace(/[\s  ]/g, "").replace(/−/g, "-");
    if (groupSeparator !== "") {
        s = s.split(groupSeparator).join("");
    }
    const negative = s.startsWith("-");
    if (negative) {
        s = s.slice(1);
    }
    if (state.base === 16) {
        s = s.replace(/^0x/i, "");
    }
    const v = fromText(s, state.base);
    return v === null ? state : recall(state, negative ? negate(v) : v);
}

// ---- what the window shows ----------------------------------------------------------------

function value(state) {
    return state.current.v;
}

function displayText(state) {
    return state.error ? "Error" : format(state.current.v, state.base);
}

function expressionText(state) {
    if (state.result !== null) {
        return state.result;
    }
    return expressionOf(state.tokens) + (state.current.entered ? labelOf(state.current, state.base) : "");
}

function copyText(state) {
    if (state.error) {
        return "";
    }
    return toText(state.current.v, state.base);
}

// The 64 bits of the number shown, the highest first, as "0" and "1".
function bitsText(state) {
    let out = "";
    for (let i = 63; i >= 0; --i) {
        out += bit(state.current.v, i);
    }
    return out;
}

// The number as 16 hexadecimal digits, as the history keeps it.
function hex(v) {
    return toText(v, 16).padStart(16, "0");
}

// The character the number is the code of, in ASCII (0 to 127) or Unicode, or "" where it
// is none or one that cannot be shown (a control character, half a surrogate pair).
function character(state, unicode) {
    const v = state.current.v;
    if (state.error || v[2] !== 0 || v[3] !== 0) {
        return "";
    }
    const code = v[1] * 65536 + v[0];
    if (code < 0x20 || code === 0x7f || (!unicode && code > 0x7f) || code > 0x10ffff
            || (code >= 0x80 && code < 0xa0) || (code >= 0xd800 && code < 0xe000)) {
        return "";
    }
    return String.fromCodePoint(code);
}
