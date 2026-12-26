import QtQuick
import WaveOS.Design
import WaveOSSettings

Pane {
    title: "About"

    Group {
        Setting {
            title: "Name"
            value: system.computerName
        }
        Setting {
            title: "Processor"
            value: system.processor
        }
        Setting {
            title: "Memory"
            value: system.memory
        }
    }

    Group {
        title: "WaveOS"

        Setting {
            title: "Built on Ubuntu"
            value: system.systemVersion
        }
        Setting {
            title: "Kernel"
            value: system.kernel
        }
    }
}
