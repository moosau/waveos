.pragma library

// Where Dictionary's entries come from, online: Wiktionary (definitions, through its REST
// API; pronunciation, syllables, synonyms and antonyms from the entry's own text) and
// Wikipedia (the article's summary). Both are Wikimedia's, free, with no account or key.
// WaveOS has no dictionary on the disk (no WordNet or dictd data is installed), so without
// the network there are no definitions, only the word list's words.

const agent = "WaveOS-Dictionary/1.0";

function get(url, done) {
    const request = new XMLHttpRequest();
    request.onreadystatechange = function () {
        if (request.readyState !== XMLHttpRequest.DONE)
            return;
        let data = null;
        if (request.status === 200) {
            try {
                data = JSON.parse(request.responseText);
            } catch (e) {
                data = null;
            }
        }
        // 0 is no answer at all: offline.
        done(data, request.status);
    };
    request.open("GET", url);
    try {
        request.setRequestHeader("Api-User-Agent", agent);
    } catch (e) {
    }
    request.send();
}

function title(word) {
    return encodeURIComponent(word.trim().replace(/ /g, "_"));
}

// Wiktionary's HTML for a definition as the styled text QML draws: its links become
// "word:" links that look the word up, its italics and bold stay, the rest of its markup
// goes.
function clean(html) {
    if (!html)
        return "";
    let text = String(html);
    // Wiktionary's style sheets and its citations' hidden parts are not text.
    text = text.replace(/<style[^>]*>[\s\S]*?<\/style>/g, "").replace(/<span[^>]*display:\s*none[^>]*>[\s\S]*?<\/span>/g, "");
    text = text.replace(/<a [^>]*href="\/wiki\/([^"#?]+)[^"]*"[^>]*>(.*?)<\/a>/g, (all, target, inner) => {
        const word = decodeURIComponent(target).replace(/_/g, " ");
        if (word.indexOf(":") >= 0)
            return inner;
        // A word that can be clicked, drawn as the text round it, as Dictionary draws them.
        return "<a href=\"word:" + encodeURIComponent(word) + "\" style=\"text-decoration:none; color:LINKCOLOR\">" + inner + "</a>";
    });
    text = text.replace(/<(?!\/?(a|i|b|em|strong)\b)[^>]*>/g, "");
    return text.replace(/\s+/g, " ").trim();
}

// The definitions: [{partOfSpeech, senses: [{text, examples: [...]}]}] for English, or
// null when Wiktionary has no English entry.
function definitions(word, done) {
    get("https://en.wiktionary.org/api/rest_v1/page/definition/" + title(word) + "?redirect=true", (data, status) => {
        if (!data || !data.en) {
            done(null, status);
            return;
        }
        const parts = [];
        for (const part of data.en) {
            const senses = [];
            for (const d of part.definitions || []) {
                const text = clean(d.definition);
                if (text === "")
                    continue;
                const examples = (d.parsedExamples || []).map(e => clean(e.example)).filter(e => e !== "")
                    .concat((d.parsedExamples ? [] : (d.examples || []).map(clean))).slice(0, 2);
                senses.push({ text: text, examples: examples });
            }
            if (senses.length > 0)
                parts.push({ partOfSpeech: part.partOfSpeech.toLowerCase(), senses: senses });
        }
        done(parts.length > 0 ? parts : null, status);
    });
}

// The English section of the entry's own text: its pronunciation (the first IPA), its
// syllables ("com·put·er") and, by part of speech, its synonyms and antonyms.
function details(word, done) {
    get("https://en.wiktionary.org/w/api.php?action=parse&format=json&formatversion=2&prop=wikitext&redirects=1&page="
        + title(word), (data) => {
        const result = { ipa: "", syllables: "", thesaurus: [] };
        const text = data && data.parse ? data.parse.wikitext || "" : "";
        const start = text.indexOf("==English==");
        if (start < 0) {
            done(result);
            return;
        }
        let english = text.slice(start + 11);
        const next = english.search(/\n==[^=]/);
        if (next >= 0)
            english = english.slice(0, next);

        const ipa = english.match(/\{\{IPA\|en\|([^}|]+)/);
        if (ipa)
            result.ipa = ipa[1].replace(/^[\/\[]|[\/\]]$/g, "").trim();
        const hyph = english.match(/\{\{(?:hyphenation|hyph)\|en\|([^}]+)\}\}/);
        if (hyph) {
            const first = hyph[1].split("||")[0];
            result.syllables = first.split("|").filter(p => p.indexOf("=") < 0 && p !== "").join("·");
        }

        // Synonyms and antonyms, under the part of speech they belong to.
        const parts = ["Noun", "Verb", "Adjective", "Adverb", "Pronoun", "Preposition", "Conjunction", "Interjection", "Proper noun", "Phrase"];
        let pos = "";
        const groups = {};
        const add = (kind, words) => {
            const key = pos || "word";
            if (!groups[key])
                groups[key] = { partOfSpeech: key.toLowerCase(), synonyms: [], antonyms: [] };
            for (let w of words) {
                w = w.replace(/^Thesaurus:/, "").replace(/<[^>]*>/g, "").trim();
                if (w !== "" && w.indexOf("=") < 0 && groups[key][kind].indexOf(w) < 0 && w !== word)
                    groups[key][kind].push(w);
            }
        };
        let section = "";
        for (const line of english.split("\n")) {
            const heading = line.match(/^={3,}\s*([^=]+?)\s*={3,}\s*$/);
            if (heading) {
                if (parts.indexOf(heading[1]) >= 0)
                    pos = heading[1];
                section = heading[1];
                continue;
            }
            let m;
            const inline = /\{\{(syn|ant)\|en\|([^}]+)\}\}/g;
            while ((m = inline.exec(line)) !== null)
                add(m[1] === "syn" ? "synonyms" : "antonyms", m[2].split("|"));
            if ((section === "Synonyms" || section === "Antonyms") && /^\*/.test(line)) {
                const linked = [];
                const link = /\{\{l\|en\|([^}|]+)/g;
                while ((m = link.exec(line)) !== null)
                    linked.push(m[1]);
                const plain = /\[\[([^\]|]+)/g;
                while ((m = plain.exec(line)) !== null)
                    linked.push(m[1]);
                add(section === "Synonyms" ? "synonyms" : "antonyms", linked);
            }
        }
        for (const key in groups) {
            if (groups[key].synonyms.length > 0 || groups[key].antonyms.length > 0)
                result.thesaurus.push(groups[key]);
        }
        done(result);
    });
}

// The Wikipedia article's summary: {title, description, extract, thumbnail, url}, or null.
function wikipedia(word, done) {
    get("https://en.wikipedia.org/api/rest_v1/page/summary/" + title(word) + "?redirect=true", (data, status) => {
        if (!data || !data.extract) {
            done(null, status);
            return;
        }
        done({
            title: data.title,
            description: data.description || "",
            extract: data.extract,
            disambiguation: data.type === "disambiguation",
            thumbnail: data.thumbnail ? data.thumbnail.source : "",
            thumbnailWidth: data.thumbnail ? data.thumbnail.width : 0,
            thumbnailHeight: data.thumbnail ? data.thumbnail.height : 0,
            url: data.content_urls && data.content_urls.desktop ? data.content_urls.desktop.page : ""
        }, status);
    });
}
