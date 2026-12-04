// The Research Space desktop (zeroos-spacedesk.md section 20, version 5, proposed). Drawn behind the
// windows of Space 3 and laid out in the order of the sensemaking loop (Pirolli and Card): a resume
// strip (the question and the next step, written by the owner, so the context can be picked up
// after an interruption), then Sources (a local reading list, so browser tabs can be closed without
// losing anything), Evidence (verbatim quotes, each tied to its source) and Synthesis (one text for
// the argument). A button arranges the Space's windows in the Master-Stack reading layout (58/42).
// Everything is kept in the applet's own configuration (local); nothing is recorded automatically
// (OS-220); no command is run (OS-64). Research report: ZeroOS-research-space-ux-report.md.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: rd

    /** The research state: { question, next, edited, sources: [{ id, title, url, read }],
     *  evidence: [{ id, quote, source }], notes }, from the applet's configuration. */
    readonly property var rs: {
        const empty = { question: "", next: "", edited: "", sources: [], evidence: [], notes: "" };
        try {
            const s = JSON.parse(String(Plasmoid.configuration.research || "{}"));
            return Object.assign(empty, s && typeof s === "object" ? s : {});
        } catch (e) {
            return empty;
        }
    }
    /** Sources not yet marked read. */
    readonly property int toRead: rs.sources.filter(s => !s.read).length
    /** The current time, for "edited … ago"; refreshed every minute while shown. */
    property date now: new Date()

    Timer { interval: 60000; running: rd.visible; repeat: true; triggeredOnStart: true; onTriggered: rd.now = new Date() }

    /** Saves the state with the given fields changed. */
    function save(changes) {
        const s = Object.assign({}, rd.rs, changes);
        s.sources = s.sources.slice(0, 200);
        s.evidence = s.evidence.slice(0, 300);
        Plasmoid.configuration.research = JSON.stringify(s);
    }

    /** A new short id. */
    function newId() {
        return Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36);
    }

    /** True for a link the desk may open: http or https only. */
    function openable(url) {
        return /^https?:\/\/\S+$/i.test(String(url || ""));
    }

    /** Opens a source's link in the default browser. */
    function openSource(src) {
        if (src && rd.openable(src.url)) {
            Qt.openUrlExternally(src.url);
        }
    }

    /** The source with the given id, or null. */
    function sourceById(id) {
        return rd.rs.sources.find(s => s.id === id) || null;
    }

    /** Adds a source; returns true when it was kept. The title defaults to the link's host. */
    function addSource(title, url) {
        const u = String(url).trim();
        let t = String(title).trim();
        if (u.length > 0 && !rd.openable(u)) {
            return false;
        }
        if (t.length === 0) {
            t = u.replace(/^https?:\/\//i, "").split("/")[0];
        }
        if (t.length === 0) {
            return false;
        }
        rd.save({ sources: [{ id: rd.newId(), title: t.slice(0, 200), url: u.slice(0, 2000), read: false }].concat(rd.rs.sources) });
        return true;
    }

    /** Text of how long ago an ISO time was. */
    function ago(iso) {
        if (!iso) {
            return "";
        }
        const mins = Math.max(0, Math.round((rd.now - new Date(iso)) / 60000));
        return mins < 1 ? i18n("edited just now")
             : mins < 60 ? i18np("edited 1 min ago", "edited %1 min ago", mins)
             : mins < 1440 ? i18np("edited 1 h ago", "edited %1 h ago", Math.floor(mins / 60))
             : i18np("edited 1 day ago", "edited %1 days ago", Math.floor(mins / 1440));
    }

    /** Arranges the Space's windows in the Master-Stack layout (KWin script shortcut, OS-214). */
    function readingLayout() {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: ["ZeroOS Master-Stack"] }, function() {}, function() {});
    }

    /** A column of the desk: a glass card with a step number, a title, a count and a body. */
    component Column: Rectangle {
        id: col
        /** Step in the loop ("1", "2", "3"). */
        property string step
        /** Title of the column. */
        property string title
        /** Muted text after the title. */
        property string subtitle: ""
        /** Body items. */
        default property alias content: cbody.data

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        radius: 12
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.62)
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6
            RowLayout {
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: 11
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                    PC3.Label { anchors.centerIn: parent; text: col.step; font.weight: Font.Bold; font.pixelSize: 12 }
                }
                PC3.Label { text: col.title; font.weight: Font.DemiBold }
                PC3.Label { text: col.subtitle; opacity: 0.55; font: Kirigami.Theme.smallFont; elide: Text.ElideRight; Layout.fillWidth: true }
            }
            ColumnLayout { id: cbody; Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6 }
        }
    }

    /** A muted line for empty states. */
    component Muted: PC3.Label {
        Layout.fillWidth: true
        opacity: 0.55
        wrapMode: Text.WordWrap
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 6

        // ── Resume strip: the question and the next step, in one row ─────────────────────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: resume.implicitHeight + 16
            radius: 12
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.74)
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.35)

            RowLayout {
                id: resume
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 8 }
                spacing: 6

                Kirigami.Icon { source: "bookmarks"; Layout.preferredWidth: 20; Layout.preferredHeight: 20 }
                ColumnLayout {
                    spacing: 0
                    PC3.Label { text: i18n("Research"); font.weight: Font.Bold }
                    PC3.Label { text: rd.ago(rd.rs.edited) || i18n("not started"); opacity: 0.55; font: Kirigami.Theme.smallFont }
                }
                PC3.TextField {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 3
                    placeholderText: i18n("What question are you answering?")
                    maximumLength: 300
                    text: rd.rs.question
                    onEditingFinished: if (text !== rd.rs.question) rd.save({ question: text, edited: new Date().toISOString() })
                }
                PC3.TextField {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 2
                    placeholderText: i18n("Next step when you come back…")
                    maximumLength: 300
                    text: rd.rs.next
                    onEditingFinished: if (text !== rd.rs.next) rd.save({ next: text, edited: new Date().toISOString() })
                }
                PC3.Button {
                    icon.name: "view-split-left-right"
                    text: i18n("Reading layout")
                    onClicked: rd.readingLayout()
                    PC3.ToolTip.text: i18n("Reader on the left, notes on the right (Master-Stack, Meta+Alt+M)")
                    PC3.ToolTip.visible: hovered
                }
            }
        }

        // ── The loop: Sources → Evidence → Synthesis ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Column {
                step: "1"
                title: i18n("Sources")
                subtitle: rd.rs.sources.length === 0 ? i18n("Reading list") : i18n("%1 to read, %2 read", rd.toRead, rd.rs.sources.length - rd.toRead)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    PC3.TextField {
                        id: srcUrl
                        Layout.fillWidth: true
                        Layout.preferredWidth: 3
                        placeholderText: i18n("Link (https://…)")
                        maximumLength: 2000
                        onAccepted: srcTitle.forceActiveFocus()
                    }
                    PC3.TextField {
                        id: srcTitle
                        Layout.fillWidth: true
                        Layout.preferredWidth: 2
                        placeholderText: i18n("Title")
                        maximumLength: 200
                        onAccepted: srcAdd.clicked()
                    }
                    PC3.Button {
                        id: srcAdd
                        text: i18n("Park")
                        icon.name: "list-add"
                        enabled: srcUrl.text.trim().length > 0 || srcTitle.text.trim().length > 0
                        onClicked: if (rd.addSource(srcTitle.text, srcUrl.text)) { srcTitle.text = ""; srcUrl.text = ""; }
                    }
                }
                Muted {
                    visible: srcUrl.text.trim().length > 0 && !rd.openable(srcUrl.text.trim())
                    text: i18n("Only http and https links can be parked.")
                    color: Kirigami.Theme.negativeTextColor
                }
                Muted { visible: rd.rs.sources.length === 0; text: i18n("Park a paper or page here, then close its tab: nothing gets lost.") }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    model: rd.rs.sources
                    delegate: RowLayout {
                        id: srcRow
                        required property var modelData
                        width: ListView.view.width
                        PC3.CheckBox {
                            checked: srcRow.modelData.read
                            onToggled: rd.save({ sources: rd.rs.sources.map(s => s.id === srcRow.modelData.id ? Object.assign({}, s, { read: !s.read }) : s) })
                            PC3.ToolTip.text: i18n("Read")
                            PC3.ToolTip.visible: hovered
                        }
                        PC3.Label {
                            text: srcRow.modelData.title
                            elide: Text.ElideRight
                            opacity: srcRow.modelData.read ? 0.55 : 1
                            Layout.fillWidth: true
                        }
                        PC3.ToolButton {
                            icon.name: "internet-web-browser"
                            display: PC3.AbstractButton.IconOnly
                            text: i18n("Open")
                            visible: rd.openable(srcRow.modelData.url)
                            onClicked: rd.openSource(srcRow.modelData)
                            PC3.ToolTip.text: srcRow.modelData.url
                            PC3.ToolTip.visible: hovered
                        }
                        PC3.ToolButton {
                            icon.name: "edit-delete-remove"
                            display: PC3.AbstractButton.IconOnly
                            text: i18n("Remove")
                            onClicked: rd.save({ sources: rd.rs.sources.filter(s => s.id !== srcRow.modelData.id),
                                                 evidence: rd.rs.evidence.filter(e => e.source !== srcRow.modelData.id) })
                            PC3.ToolTip.text: i18n("Remove the source and its quotes")
                            PC3.ToolTip.visible: hovered
                        }
                    }
                }
            }

            Column {
                step: "2"
                title: i18n("Evidence")
                subtitle: i18np("1 quote", "%1 quotes", rd.rs.evidence.length)

                PC3.TextArea {
                    id: quote
                    Layout.fillWidth: true
                    Layout.preferredHeight: 64
                    wrapMode: TextEdit.Wrap
                    placeholderText: i18n("Paste the exact passage…")
                    enabled: rd.rs.sources.length > 0
                }
                RowLayout {
                    Layout.fillWidth: true
                    PC3.ComboBox {
                        id: quoteSource
                        Layout.fillWidth: true
                        implicitWidth: 160
                        implicitHeight: Kirigami.Units.gridUnit * 2
                        model: rd.rs.sources.map(s => s.title)
                        enabled: rd.rs.sources.length > 0
                    }
                    PC3.Button {
                        text: i18n("Add quote")
                        icon.name: "format-text-blockquote"
                        enabled: quote.text.trim().length > 0 && quoteSource.currentIndex >= 0
                        onClicked: {
                            const src = rd.rs.sources[quoteSource.currentIndex];
                            if (!src) {
                                return;
                            }
                            rd.save({ evidence: [{ id: rd.newId(), quote: quote.text.trim().slice(0, 2000), source: src.id }].concat(rd.rs.evidence) });
                            quote.text = "";
                        }
                    }
                }
                Muted { visible: rd.rs.sources.length === 0; text: i18n("Every quote belongs to a source: park a source first.") }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: rd.rs.evidence
                    delegate: Rectangle {
                        id: evCard
                        required property var modelData
                        /** The quote's source, or null. */
                        readonly property var src: rd.sourceById(modelData.source)
                        width: ListView.view.width
                        implicitHeight: evCol.implicitHeight + 16
                        radius: 8
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                        Rectangle {
                            width: 3
                            radius: 1.5
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 6 }
                            color: Kirigami.Theme.highlightColor
                        }
                        ColumnLayout {
                            id: evCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 8; topMargin: 8 }
                            spacing: 4
                            PC3.Label { text: "“" + evCard.modelData.quote + "”"; wrapMode: Text.WordWrap; font.italic: true; Layout.fillWidth: true }
                            RowLayout {
                                Layout.fillWidth: true
                                PC3.ToolButton {
                                    text: evCard.src ? "— " + evCard.src.title : i18n("— source removed")
                                    enabled: evCard.src !== null && rd.openable(evCard.src.url)
                                    onClicked: rd.openSource(evCard.src)
                                    font: Kirigami.Theme.smallFont
                                }
                                Item { Layout.fillWidth: true }
                                PC3.ToolButton {
                                    icon.name: "edit-delete-remove"
                                    display: PC3.AbstractButton.IconOnly
                                    text: i18n("Remove quote")
                                    onClicked: rd.save({ evidence: rd.rs.evidence.filter(e => e.id !== evCard.modelData.id) })
                                }
                            }
                        }
                    }
                }
            }

            Column {
                step: "3"
                title: i18n("Synthesis")
                subtitle: i18n("Your argument")

                PC3.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    PC3.TextArea {
                        id: notes
                        wrapMode: TextEdit.Wrap
                        placeholderText: i18n("Outline the answer: claims, what supports them, open gaps…")
                        text: rd.rs.notes
                        onTextChanged: notesSave.restart()
                        Timer { id: notesSave; interval: 800; onTriggered: if (notes.text !== rd.rs.notes) rd.save({ notes: notes.text }) }
                    }
                }
                Muted { text: i18n("ZeroAI synthesis, with the quoted passage under every claim, comes with the agent."); font: Kirigami.Theme.smallFont }
            }
        }
    }
}
