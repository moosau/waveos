import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick

// Where the computer is, for its clock: a part of the world, and a place in it.
Step {
    id: place

    property string region: ""
    property int regionIndex: -1
    property int zoneIndex: -1

    title: "Select Your Time Zone"
    subtitle: "The clock and the date follow the place you pick."

    Row {
        id: lists
        width: parent.width
        height: parent.height - zone.height - 14
        spacing: 16

        PickList {
            width: (parent.width - parent.spacing) / 2
            height: parent.height
            model: config.regionModel
            role: "name"
            picked: place.regionIndex
            onChosen: (index, name) => {
                place.regionIndex = index;
                place.zoneIndex = -1;
                place.region = name;
                config.regionalZonesModel.region = name;
            }
        }
        PickList {
            width: (parent.width - parent.spacing) / 2
            height: parent.height
            model: config.regionalZonesModel
            role: "name"
            picked: place.zoneIndex
            onChosen: (index, name) => {
                place.zoneIndex = index;
                config.setCurrentLocation(place.region, name);
            }
        }
    }

    Text {
        id: zone
        anchors {
            top: lists.bottom
            topMargin: 14
            horizontalCenter: parent.horizontalCenter
        }
        text: "Time zone: " + config.currentTimezoneName
        color: Look.textDim
        font.pixelSize: Look.textSize
    }
}
