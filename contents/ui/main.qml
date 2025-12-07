import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root

    // Liczba nowych maili
    property int emailCount: 0

    // ----------------------------------------------
    // 1. ENGINE EXECUTABLE – SKRYPT PYTHON (IMAP)
    // ----------------------------------------------
    Plasma5Support.DataSource {
        id: executableSource
        engine: "executable"
        connectedSources: []

        onNewData: function (sourceName, data) {
            console.log("SOURCE:", sourceName);
            console.log("CMD RAW:", data["stdout"]);
            console.log("CMD ERR:", data["stderr"]);

            const output = data["stdout"];
            if (output) {
                const n = parseInt(output.trim());
                console.log("PARSED:", n);

                if (!isNaN(n)) {
                    root.emailCount = n;
                    console.log("SET emailCount:", root.emailCount);
                }
            }

            // odpinamy to źródło po odczycie
            executableSource.disconnectSource(sourceName);
        }
    }

    // ----------------------------------------------
    // 2. ENGINE EXECUTABLE – URUCHAMIANIE KLIENTA POCZTY
    // ----------------------------------------------
    Plasma5Support.DataSource {
        id: launcherSource
        engine: "executable"
        connectedSources: []

        onNewData: function (sourceName, data) {
            // Thunderbirda tylko uruchamiamy, output nas nie interesuje
            launcherSource.disconnectSource(sourceName);
        }
    }

    // ----------------------------------------------
    // 3. Funkcja wywołująca skrypt (unikalny ID)
    // ----------------------------------------------
    function runCheck() {
        const scriptUrl = Qt.resolvedUrl("../scripts/check_email.py");
        const scriptPath = scriptUrl.toString().replace("file://", "");

        const runId = Date.now();  // unikalny identyfikator
        const cmd = "python3 " + scriptPath + " " + runId;

        console.log("RUN CMD (check):", cmd);
        executableSource.connectSource(cmd);
    }

    // Pierwsze odpalenie po załadowaniu plasmoida
    Component.onCompleted: runCheck()

    // Timer co 60s
    Timer {
        interval: 300000
        running: true
        repeat: true
        triggeredOnStart: false
        onTriggered: runCheck()
    }

    // ================================================================
    // 4. WIDOK COMPACT (panel)
    // ================================================================
    compactRepresentation: Item {
        id: compactRoot
        implicitWidth: Kirigami.Units.iconSizes.smallMedium
        implicitHeight: Kirigami.Units.iconSizes.smallMedium

        MouseArea {
            anchors.fill: parent
            onClicked: root.expanded = !root.expanded
        }

        Kirigami.Icon {
            anchors.fill: parent
            source: root.emailCount > 0 ? "mail-unread-new" : "mail-read"
        }

        Rectangle {
            // badge tylko gdy są nieprzeczytane
            visible: root.emailCount > 0
            color: "#ff0000"
            width: Math.max(compactRoot.width * 0.60, 16)
            height: width
            radius: width / 2
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: -width * 0.2

            Text {
                anchors.centerIn: parent
                text: root.emailCount > 99 ? "99+" : ("" + root.emailCount)
                color: "white"
                font.pixelSize: Math.max(parent.height * 0.55, 8)
                font.bold: true
            }
        }
    }

    // ================================================================
    // 5. WIDOK POPUP (Full)
    // ================================================================
    fullRepresentation: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        width: Kirigami.Units.gridUnit * 20
        height: Kirigami.Units.gridUnit * 10

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            horizontalAlignment: Text.AlignHCenter

            text: root.emailCount > 0
                ? i18np("Masz 1 nową wiadomość!", "Masz %1 nowych wiadomości!", root.emailCount)
                : i18n("Brak nowych wiadomości.")
        }

        PlasmaComponents3.Button {
            text: i18n("Otwórz klienta poczty")
            icon.name: "internet-mail"
            Layout.alignment: Qt.AlignHCenter

            onClicked: {
                // Tu odpalamy Thunderbirda jako proces
                // Jeśli masz inną komendę, podmień tu:
                const cmd = "thunderbird";
                console.log("RUN CMD (launcher):", cmd);
                launcherSource.connectSource(cmd);
            }
        }
    }
}
