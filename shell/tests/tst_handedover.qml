import QtQml
import "../qml/HandedOver.js" as HandedOver

// Checks how what is typed on the bare desktop comes together in Search. Run with
//   QT_QPA_PLATFORM=offscreen qml6 shell/tests/tst_handedover.qml
// It writes each check that fails and a count, and exits 1 if any failed.
QtObject {
    id: test

    property int passed: 0
    property int failed: 0

    function check(name, got, want) {
        if (got === want) {
            ++passed;
        } else {
            ++failed;
            console.log("FAIL " + name + ": got " + got + ", want " + want);
        }
    }

    // What the field ends with: "d:abc" is handed over by the desktop, "k:a" typed in the field.
    function typed(events) {
        let field = "", before = "";
        for (const event of events) {
            const text = event.slice(2);
            if (event[0] === "k") {
                field += text;
                continue;
            }
            const merged = HandedOver.merged(field, before, text);
            if (merged !== null) {
                field = merged;
                before = text;
            }
        }
        return field;
    }

    Component.onCompleted: {
        check("one letter", typed(["d:c"]), "c");
        check("letter by letter", typed(["d:c", "d:ca", "d:cal"]), "cal");
        check("the field takes over", typed(["d:c", "k:a", "k:l"]), "cal");
        check("a late one", typed(["d:c", "k:l", "d:ca"]), "cal");
        check("two late ones", typed(["d:w", "k:t", "k:h", "d:we", "d:wea"]), "weath");
        check("spaces are kept", typed(["d:my", "d:my ", "k:n"]), "my n");
        // Rubbed out in the field before the last came.
        check("rubbed out", HandedOver.merged("", "ca", "cal"), null);
        check("changed", HandedOver.merged("xa", "ca", "cal"), null);
        // Begun anew on the desktop while Search is still up.
        check("begun anew", HandedOver.merged("ca", "ca", "x"), null);

        console.log((failed ? "FAILED " : "OK ") + passed + " passed, " + failed + " failed");
        Qt.exit(failed ? 1 : 0);
    }
}
