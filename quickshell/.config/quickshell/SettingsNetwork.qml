// Settings › Network: Wi-Fi on/off and the current connection
// (Quickshell.Networking), Bluetooth on/off and paired devices
// (Quickshell.Bluetooth), and Location: whether this laptop may look up
// where it is (~/.local/state/location/allowed — weather.py's "My location"
// needs it) and how precisely (location/precision: "approx" = IP only, the
// default when there's no file; "precise" = nearby Wi-Fi → BeaconDB first).
// Scanning / joining lives in the network panel.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth

SettingsPage {
    id: page
    title: "Network"
    subtitle: "Wi-Fi, wired, Bluetooth and location."

    // ── location sharing: a flag file, off until turned on ──────────────────
    readonly property string locDir: (Quickshell.env("XDG_STATE_HOME") || Theme.home + "/.local/state") + "/location"
    property bool locAllowed: false
    Process {
        id: locRead
        running: true
        command: ["test", "-e", page.locDir + "/allowed"]
        onExited: code => page.locAllowed = code === 0
    }
    Process {
        id: locWrite
        onExited: locRead.running = true
    }
    property bool locPrecise: false           // no file = approximate
    Process {
        id: precRead
        running: true
        command: ["cat", page.locDir + "/precision"]
        stdout: StdioCollector { onStreamFinished: page.locPrecise = text.trim() === "precise" }
    }
    Process {
        id: precWrite
        onExited: precRead.running = true
    }
    function setPrecise(on) {
        locPrecise = on;
        precWrite.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s\\n' \"$2\" > \"$1/precision\"",
                             "sh", locDir, on ? "precise" : "approx"];
        precWrite.running = true;
    }
    function setLocation(on) {
        locAllowed = on;
        locWrite.command = on ? ["sh", "-c", "mkdir -p \"$1\" && touch \"$1/allowed\"", "sh", locDir]
                              : ["rm", "-f", locDir + "/allowed"];
        locWrite.running = true;
    }

    SettingsCard {
        title: "Wi-Fi"
        icon: "\u{f05a9}"
        SettingsRow {
            icon: Networking.wifiEnabled ? "\u{f05a9}" : "\u{f05aa}"
            iconColor: Theme.blue
            title: "Wi-Fi"
            subtitle: !Networking.wifiHardwareEnabled ? "Turned off by the hardware switch (airplane mode)"
                    : Networking.wifiEnabled ? (Stats.essid ? "Connected to " + Stats.essid : "On  ·  not connected") : "Off"
            keywords: "wireless wlan"
            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                accent: Theme.blue
                checked: Networking.wifiEnabled
                onToggled: v => Networking.wifiEnabled = v
            }
        }
        SettingsRow {
            visible: Stats.netKind !== "offline" && matches
            icon: Stats.netKind === "wired" ? "\u{f0200}" : "\u{f0928}"
            iconColor: Theme.blue
            title: Stats.netKind === "wired" ? "Wired  ·  " + Stats.ifname : Stats.essid || Stats.ifname
            subtitle: (Stats.ipaddr || "no address yet") + (Stats.netKind === "wifi" ? "  ·  signal " + Stats.signal + "%" : "")
                      + "  ·  \u{f01da} " + Stats.bits(Stats.rxBps) + "  \u{f0552} " + Stats.bits(Stats.txBps)
            keywords: "ip address connection speed"
        }
        SettingsRow {
            icon: "\u{f03cc}"
            title: "Networks"
            subtitle: "Scan, join, forget — the Wi-Fi panel (click the Wi-Fi pill)"
            keywords: "scan join password"
            last: true
            IconBtn {
                text: "Wi-Fi panel"
                icon: "\u{f03cc}"
                onClicked: BarState.panelRequested("network", "wifi")
            }
            IconBtn {
                text: "Connections…"
                icon: "\u{f0493}"
                tip: "nm-connection-editor: VPNs, static IPs, everything"
                onClicked: { SettingsState.closeRequested(); Theme.exec("nm-connection-editor"); }
            }
        }
    }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: !!adapter && adapter.enabled
    readonly property var paired: (Bluetooth.devices ? Bluetooth.devices.values : [])
        .filter(d => d.paired || d.bonded || d.connected)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))

    function btGlyph(d) {
        const i = d.icon || "";
        return i.includes("headset") || i.includes("headphone") ? "\u{f02cb}"
             : i.includes("phone") ? "\u{f011c}" : i.includes("audio") ? "\u{f04c3}"
             : i.includes("mouse") ? "\u{f037d}" : i.includes("keyboard") ? "\u{f030c}"
             : i.includes("computer") ? "\u{f0322}" : "\u{f00af}";
    }

    SettingsCard {
        title: "Bluetooth"
        icon: "\u{f00af}"
        SettingsRow {
            icon: page.btOn ? "\u{f00af}" : "\u{f00b2}"
            iconColor: Theme.sapphire
            title: "Bluetooth"
            subtitle: !page.adapter ? "No adapter" : page.btOn ? (page.paired.filter(d => d.connected).length + " connected  ·  " + page.paired.length + " paired") : "Off"
            keywords: "bt wireless headphones"
            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                accent: Theme.sapphire
                checked: page.btOn
                onToggled: v => { if (page.adapter) page.adapter.enabled = v; }
            }
        }
        Repeater {
            model: page.btOn ? page.paired : []
            delegate: SettingsRow {
                id: br
                required property var modelData
                readonly property var d: modelData
                readonly property bool busy: d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting
                icon: page.btGlyph(d)
                iconColor: d.connected ? Theme.sapphire : Theme.overlay1
                title: d.name || d.address
                subtitle: (busy ? (d.state === BluetoothDeviceState.Connecting ? "Connecting…" : "Disconnecting…")
                          : d.connected ? "Connected" : "Paired")
                          + (d.batteryAvailable ? "  ·  battery " + Math.round(d.battery * 100) + "%" : "")
                keywords: "device paired"
                IconBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    text: br.d.connected ? "Disconnect" : "Connect"
                    active: br.d.connected
                    activeFg: Theme.sapphire
                    enabled: !br.busy
                    onClicked: { if (br.d.connected) br.d.disconnect(); else br.d.connect(); }
                }
            }
        }
        SettingsRow {
            icon: "\u{f03cc}"
            title: "Pair a new device"
            subtitle: "Scanning and pairing: the Bluetooth panel (click the Bluetooth pill), or Blueman"
            keywords: "pair scan discover"
            last: true
            IconBtn {
                text: "Bluetooth panel"
                icon: "\u{f03cc}"
                onClicked: BarState.panelRequested("network", "bluetooth")
            }
            IconBtn {
                text: "Blueman"
                icon: "\u{f00af}"
                onClicked: { SettingsState.closeRequested(); Theme.exec("blueman-manager"); }
            }
        }
    }
    SettingsCard {
        title: "Location"
        icon: "\u{f01a4}"
        SettingsRow {
            icon: page.locAllowed ? "\u{f01a4}" : "\u{f0f45}"     // crosshairs-gps / crosshairs-off
            iconColor: Theme.green
            title: "Share location"
            subtitle: page.locAllowed
                ? "On — apps here may look up where this laptop is (the weather pill's My location)"
                : "Off — nothing looks up where this laptop is"
            keywords: "location gps geolocation where weather beacondb privacy"
            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                accent: Theme.green
                checked: page.locAllowed
                onToggled: v => page.setLocation(v)
            }
        }
        SettingsRow {
            icon: page.locPrecise ? "\u{f01a4}" : "\u{f034e}"     // crosshairs-gps / map-marker
            iconColor: Theme.green
            title: "Precision"
            subtitle: page.locPrecise
                ? "Precise — nearby Wi-Fi, to tens of metres"
                : "Approximate — your city, from your IP only"
            keywords: "location precision precise approximate accuracy ip wifi beacondb ipinfo privacy"
            Segmented {
                anchors.verticalCenter: parent.verticalCenter
                width: 220
                height: 32
                options: ["Approximate", "Precise"]
                currentIndex: page.locPrecise ? 1 : 0
                accent: Theme.green
                onSelected: i => { if ((i === 1) !== page.locPrecise) page.setPrecise(i === 1); }
            }
        }
        SettingsRow {
            icon: "\u{f02fd}"                                       // information-outline
            iconColor: Theme.overlay1
            title: "How it's found"
            subtitle: page.locPrecise
                ? "Nearby Wi-Fi addresses (not names) → BeaconDB, open data, to tens of metres; else your IP → ipinfo.io. Names: OpenStreetMap. On a network change or every 30 min."
                : "Your IP → ipinfo.io, city-level (no Wi-Fi scan; nothing about your surroundings is sent). Can be off by a city on mobile data. On a network change or every 30 min."
            keywords: "location privacy beacondb ipinfo openstreetmap nominatim"
            last: true
        }
    }
}
