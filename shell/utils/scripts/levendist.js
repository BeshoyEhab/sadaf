// Original code from https://github.com/koeqaife/hyprland-material-you
// Original code license: GPLv3
// Translated to Js from Cython with an LLM and reviewed

function min3(a, b, c) {
    return a < b && a < c ? a : b < c ? b : c;
}

function max3(a, b, c) {
    return a > b && a > c ? a : b > c ? b : c;
}

function min2(a, b) {
    return a < b ? a : b;
}

function max2(a, b) {
    return a > b ? a : b;
}

// Which places of `pattern` hold each character, one bit per place. The launcher
// compares one text with hundreds of others, so the last answer is kept.
let bitsFor = null;
let bits = {};

function patternBits(pattern) {
    if (bitsFor !== pattern) {
        bits = {};
        for (let i = 0; i < pattern.length; i++)
            bits[pattern[i]] = (bits[pattern[i]] || 0) | (1 << i);
        bitsFor = pattern;
    }
    return bits;
}

function textMasks(pattern, text) {
    const places = patternBits(pattern);
    const masks = new Array(text.length);
    for (let i = 0; i < text.length; i++)
        masks[i] = places[text[i]] || 0;
    return masks;
}

// Myers' algorithm: a whole row of the distance table in one step, for patterns
// of 1 to 31 characters. Distance to the text behind masks[from..to).
function bitDistance(len, masks, from, to) {
    const last = 1 << (len - 1);
    let up = -1;
    let down = 0;
    let dist = len;

    for (let i = from; i < to; i++) {
        const eq = masks[i];
        const xv = eq | down;
        const xh = (((eq & up) + up) ^ up) | eq;
        let ph = down | ~(xh | up);
        let mh = up & xh;
        if (ph & last)
            dist++;
        else if (mh & last)
            dist--;
        ph = (ph << 1) | 1;
        mh = mh << 1;
        up = mh | ~(xv | ph);
        down = ph & xv;
    }

    return dist;
}

function levenshteinDistance(s1, s2) {
    let len1 = s1.length;
    let len2 = s2.length;

    if (len1 === 0) return len2;
    if (len2 === 0) return len1;

    if (len1 <= 31) return bitDistance(len1, textMasks(s1, s2), 0, len2);
    if (len2 <= 31) return bitDistance(len2, textMasks(s2, s1), 0, len1);

    let prev = new Array(len2 + 1);
    let curr = new Array(len2 + 1);

    for (let j = 0; j <= len2; j++) {
        prev[j] = j;
    }

    for (let i = 1; i <= len1; i++) {
        curr[0] = i;
        for (let j = 1; j <= len2; j++) {
            let cost = s1[i - 1] === s2[j - 1] ? 0 : 1;
            curr[j] = min3(prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost);
        }
        [prev, curr] = [curr, prev];
    }

    return prev[len2];
}

function partialRatio(shortS, longS) {
    let lenS = shortS.length;
    let lenL = longS.length;

    if (lenS === 0) return 1.0;

    let best = lenS;

    if (lenS <= 31) {
        const masks = textMasks(shortS, longS);
        // Characters of the current part that shortS lacks: each costs at least
        // one edit, so most parts need no closer look.
        let missing = 0;
        for (let i = 0; i < lenL && best > 0; i++) {
            if (masks[i] === 0) missing++;
            const from = i - lenS + 1;
            if (from < 0) continue;
            if (from > 0 && masks[from - 1] === 0) missing--;
            if (missing < best) best = min2(best, bitDistance(lenS, masks, from, i + 1));
        }
    } else {
        for (let i = 0; i <= lenL - lenS; i++)
            best = min2(best, levenshteinDistance(shortS, longS.slice(i, i + lenS)));
    }

    return 1.0 - best / lenS;
}

function computeScore(s1, s2) {
    if (s1 === s2) return 1.0;

    let dist = levenshteinDistance(s1, s2);
    let maxLen = max2(s1.length, s2.length);
    if (maxLen === 0) return 1.0;

    let full = 1.0 - (dist / maxLen);
    let part = s1.length < s2.length ? partialRatio(s1, s2) : partialRatio(s2, s1);

    let score = 0.85 * full + 0.15 * part;

    if (s1 && s2 && s1[0] !== s2[0]) {
        score -= 0.05;
    }

    let lenDiff = Math.abs(s1.length - s2.length);
    if (lenDiff >= 3) {
        score -= 0.05 * lenDiff / maxLen;
    }

    let commonPrefixLen = 0;
    let minLen = min2(s1.length, s2.length);
    for (let i = 0; i < minLen; i++) {
        if (s1[i] === s2[i]) {
            commonPrefixLen++;
        } else {
            break;
        }
    }
    score += 0.02 * commonPrefixLen;

    if (s1.includes(s2) || s2.includes(s1)) {
        score += 0.06;
    }

    return Math.max(0.0, Math.min(1.0, score));
}

function computeTextMatchScore(s1, s2) {
    if (s1 === s2) return 1.0;

    let dist = levenshteinDistance(s1, s2);
    let maxLen = max2(s1.length, s2.length);
    if (maxLen === 0) return 1.0;

    let full = 1.0 - (dist / maxLen);
    let part = s1.length < s2.length ? partialRatio(s1, s2) : partialRatio(s2, s1);

    let score = 0.4 * full + 0.6 * part;

    let lenDiff = Math.abs(s1.length - s2.length);
    if (lenDiff >= 10) {
        score -= 0.02 * lenDiff / maxLen;
    }

    let commonPrefixLen = 0;
    let minLen = min2(s1.length, s2.length);
    for (let i = 0; i < minLen; i++) {
        if (s1[i] === s2[i]) {
            commonPrefixLen++;
        } else {
            break;
        }
    }
    score += 0.01 * commonPrefixLen;

    if (s1.includes(s2) || s2.includes(s1)) {
        score += 0.2;
    }

    return Math.max(0.0, Math.min(1.0, score));
}
