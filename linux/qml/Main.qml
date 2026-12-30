import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: root
    visible: true
    width: 1020
    height: 760
    minimumWidth: 860
    minimumHeight: 600
    title: "Display Studio"
    color: "#1c1c1e"
    palette.window: color
    palette.windowText: "#f7f7fa"
    palette.text: "#f2f2f4"
    palette.buttonText: "#f2f2f4"
    palette.button: "#414144"
    palette.base: "#29292c"
    palette.highlight: "#198aff"
    palette.highlightedText: "white"
    palette.placeholderText: "#b1b1b8"
    font.pixelSize: 14
    property int page: 0
    property int editingRule: -1
    property bool persistent: !!studio.owner && !studio.owner.startsWith("session:")
    function clearRule() {
        editingRule = -1;
        eventName.clear();
        route.checked = false;
    }
    property string selected: studio.device
    onSelectedChanged: {
        clearRule();
        profileName.clear();
    }
    property bool ready: Object.keys(studio.values).length > 0
    property var pending: Object.keys(studio.draft)
    property var tabs: studio.ru ? ["Обзор", "Изображение", "Игры", "Входы и звук", "Профили", "Автоматизация", "Диагностика"] : ["Overview", "Picture", "Gaming", "Inputs & sound", "Profiles", "Automation", "Diagnostics"]
    property var pictures: ["brightness", "contrast", "sharpness", "temperature", "red", "green", "blue", "eye", "hdcr", "ai-vision", "osd-opacity", "info"]
    property var games: ["game", "response", "motion", "adaptive-sync", "fps", "timer", "crosshair", "crosshair-color", "scope", "night"]
    property var sources: ["volume", "input", "kvm", "pip", "pbp-layout", "pip-source", "pbp-source", "pip-size", "pip-position"]
    property var labels: ({
            "brightness": ["Brightness", "Яркость"],
            "contrast": ["Contrast", "Контрастность"],
            "sharpness": ["Sharpness", "Резкость"],
            "temperature": ["Color temperature", "Цветовая температура"],
            "red": ["Red", "Красный"],
            "green": ["Green", "Зелёный"],
            "blue": ["Blue", "Синий"],
            "eye": ["Eye care", "Защита глаз"],
            "hdcr": ["HDCR", "HDCR"],
            "ai-vision": ["AI Vision", "AI Vision"],
            "osd-opacity": ["OSD opacity", "Прозрачность меню"],
            "info": ["Display info", "Сведения о дисплее"],
            "game": ["Game mode", "Режим игры"],
            "response": ["Response time", "Время отклика"],
            "motion": ["MPRT", "MPRT"],
            "adaptive-sync": ["Adaptive Sync", "Adaptive Sync"],
            "fps": ["Refresh rate", "Частота обновления"],
            "timer": ["Timer", "Таймер"],
            "crosshair": ["Crosshair", "Прицел"],
            "crosshair-color": ["Crosshair color", "Цвет прицела"],
            "scope": ["Optix Scope", "Увеличение"],
            "night": ["Night vision", "Ночное видение"],
            "volume": ["Volume", "Громкость"],
            "input": ["Source", "Источник"],
            "kvm": ["KVM", "KVM"],
            "pip": ["PIP / PBP", "PIP / PBP"],
            "pip-source": ["PIP source", "Источник PIP"],
            "pbp-layout": ["PBP layout", "Раскладка PBP"],
            "pbp-source": ["PBP source", "Источник PBP"],
            "pip-size": ["PIP size", "Размер PIP"],
            "pip-position": ["PIP position", "Положение PIP"]
        })
    function t(en, ru) {
        return studio.ru ? ru : en;
    }
    function label(k) {
        return labels[k] ? labels[k][studio.ru ? 1 : 0] : k;
    }
    function localized(s) {
        if (!studio.ru)
            return s;
        let options = {
            "Off": "Выкл.",
            "On": "Вкл.",
            "White": "Белый",
            "Red": "Красный",
            "Auto": "Авто",
            "User": "Пользовательский",
            "Racing": "Гонки",
            "Cool": "Холодная",
            "Warm": "Тёплая",
            "Normal": "Стандарт",
            "Custom": "Свой",
            "Fast": "Быстро",
            "Fastest": "Максимум",
            "Mode 1": "Режим 1",
            "Mode 2": "Режим 2",
            "Strong": "Сильно",
            "Strongest": "Максимум",
            "Small": "Малый",
            "Medium": "Средний",
            "Large": "Большой",
            "Top left": "Слева вверху",
            "Top right": "Справа вверху",
            "Bottom left": "Слева внизу",
            "Bottom right": "Справа внизу"
        };
        return options[s] || s.replace("Crosshair", "Прицел");
    }
    function val(k, fallback) {
        return studio.draft[k] !== undefined ? studio.draft[k] : studio.values[k] !== undefined ? studio.values[k] : fallback || 0;
    }
    function spec(k) {
        return studio.schema.find(x => x.id === k);
    }
    function showValue(k, v) {
        let options = spec(k).labels;
        return options.length ? localized(options[v] || String(v)) : String(v);
    }
    readonly property var panel: studio.screenFor(studio.device, studio.devices)
    readonly property real panelRatio: studio.device === "demo" ? 3440 / 1440 :
        panel && panel.size.height > 0 ? panel.size.width / panel.size.height : 16 / 9
    function deviceName() {
        if (panel && panel.model)
            return panel.model + (studio.device.startsWith("hid:") ? " · USB HID" : " · DDC/CI");
        if (studio.device === "demo")
            return "MSI MAG401QR · " + t("Demo", "Демо");
        let item = studio.devices.find(d => d.id === studio.device);
        return item ? item.label : t("Choose a display", "Выберите дисплей");
    }
    function summarize(m) {
        return Object.keys(m).map(k => label(k) + " " + showValue(k, m[k])).join("   ·   ");
    }
    onPageChanged: if (scroll.contentItem)
        scroll.contentItem.contentY = 0
    Shortcut {
        sequence: "Ctrl+S"
        enabled: pending.length > 0 && !studio.busy
        onActivated: studio.commit()
    }
    component ActionButton: Button {
        id: button
        implicitHeight: 32
        opacity: enabled ? 1 : .5
        background: Rectangle {
            implicitWidth: 68
            implicitHeight: 32
            radius: 7
            color: button.down ? "#105fba" : button.highlighted || button.checked ? "#1479e6" : button.hovered ? "#505055" : "#414145"
            border.color: button.visualFocus ? "#68b6ff" : "transparent"
        }
    }
    component Note: Label {
        color: "#b9b9c1"
        font.pixelSize: 13
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        Layout.fillWidth: true
    }
    component Heading: Label {
        font.bold: true
        font.pixelSize: 17
        Layout.fillWidth: true
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component Card: Rectangle {
        radius: 12
        color: "#29292c"
        border.color: "#38383b"
        Layout.fillWidth: true
        default property alias contents: inside.data
        implicitHeight: inside.implicitHeight + 28
        ColumnLayout {
            id: inside
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 9
        }
    }
    component ControlRow: ColumnLayout {
        id: control
        required property string setting
        property var feature: root.spec(setting)
        property bool numeric: feature.labels.length === 0
        property int current: root.val(setting)
        visible: studio.values[setting] !== undefined
        Layout.fillWidth: true
        RowLayout {
            Label {
                text: root.label(control.setting)
                Layout.fillWidth: true
                color: studio.draft[control.setting] !== undefined ? "#54acff" : "white"
                font.weight: Font.Medium
            }
            Label {
                visible: control.numeric
                text: Math.round(slider.value) + (control.feature.max === 100 ? "%" : "")
                color: "#bfbfc7"
            }
            ComboBox {
                visible: !control.numeric
                Layout.preferredWidth: 195
                model: control.feature.labels.map(x => root.localized(x))
                currentIndex: control.current
                onActivated: index => studio.edit(control.setting, index)
            }
        }
        Slider {
            id: slider
            implicitHeight: 24
            background: Rectangle {
                x: slider.leftPadding
                y: slider.topPadding + slider.availableHeight / 2 - 2
                width: slider.availableWidth
                height: 5
                radius: 3
                color: "#55555a"
                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: 3
                    color: "#188bff"
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: slider.topPadding + (slider.availableHeight - height) / 2
                implicitHeight: 16
                implicitWidth: 16
                radius: 8
                color: slider.pressed ? "#cde8ff" : "white"
            }
            visible: control.numeric
            Layout.fillWidth: true
            from: 0
            to: control.feature.max
            stepSize: 1
            value: control.current
            onMoved: if (!studio.live || !pressed)
                studio.edit(control.setting, Math.round(value))
            onPressedChanged: if (!pressed && studio.live)
                studio.edit(control.setting, Math.round(value))
        }
    }
    component Preview: Scene {
        brightness: root.val("brightness", 60)
        temperature: root.val("temperature", 1)
        contrast: root.val("contrast", 50)
        sight: root.val("crosshair")
        tint: root.val("crosshair-color")
        zoom: root.val("scope") === 1
    }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            color: "#252528"
            Layout.preferredWidth: 214
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 6
                RowLayout {
                    Layout.bottomMargin: 18
                    Image {
                        source: "qrc:/icon.png"
                        sourceSize.width: 40
                        sourceSize.height: 40
                    }
                    Label {
                        text: "Display Studio"
                        font.bold: true
                        font.pixelSize: 16
                    }
                }
                Repeater {
                    model: root.tabs
                    delegate: ItemDelegate {
                        id: nav
                        visible: !ready || index < 1 || index > 3 ||
                            [[], pictures, games, sources][index].some(k => studio.values[k] !== undefined)
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        implicitHeight: 39
                        onClicked: root.page = index
                        background: Rectangle {
                            radius: 8
                            color: nav.index === root.page ? "#126ace" : nav.hovered ? "#39393c" : "transparent"
                        }
                        contentItem: RowLayout {
                            Label {
                                text: ["▣", "☀", "✥", "◀", "☷", "ϟ", "∿"][nav.index]
                                color: nav.index === root.page ? "white" : "#56adff"
                                font.pixelSize: 20
                                Layout.preferredWidth: 23
                                horizontalAlignment: Text.AlignHCenter
                            }
                            Label {
                                text: nav.modelData
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
                Item {
                    Layout.fillHeight: true
                }
                ActionButton {
                    Layout.fillWidth: true
                    visible: studio.device !== ""
                    enabled: !studio.busy && !pending.length
                    text: root.t("Disconnect", "Отключить")
                    onClicked: studio.select("")
                }
                ActionButton {
                    visible: updates.available !== ""
                    text: "↑ " + updates.available
                    onClicked: root.page = 6
                    Layout.fillWidth: true
                }
                Note {
                    text: root.t("DISPLAY", "МОНИТОР")
                    font.bold: true
                    font.pixelSize: 11
                }
                Note {
                    text: root.deviceName()
                    color: "white"
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
                ComboBox {
                    Layout.fillWidth: true
                    enabled: !studio.busy && !pending.length
                    model: studio.devices
                    textRole: "label"
                    currentIndex: studio.devices.findIndex(d => d.id === studio.device)
                    displayText: currentIndex < 0 ? root.t("Select…", "Выбрать…") : currentText
                    onActivated: index => studio.select(studio.devices[index].id)
                }
                RowLayout {
                    enabled: !studio.busy && !pending.length
                    ActionButton {
                        text: root.t("Scan", "Поиск")
                        onClicked: studio.scan()
                        Layout.fillWidth: true
                    }
                    ActionButton {
                        text: root.t("Demo", "Демо")
                        onClicked: studio.select("demo")
                        Layout.fillWidth: true
                    }
                }
                Note {
                    text: "v" + Qt.application.version
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }
        ColumnLayout {
            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.margins: 20
            spacing: 12
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                Label {
                    anchors.left: parent.left
                    anchors.right: actions.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: tabs[page]
                    font.bold: true
                    font.pixelSize: 22
                    elide: Text.ElideRight
                }
                Row {
                    id: actions
                    spacing: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    BusyIndicator {
                        running: studio.busy
                        visible: running
                        width: 26
                        height: 26
                    }
                    CheckBox {
                        visible: ready
                        enabled: !studio.busy && !pending.length
                        text: root.t("Apply immediately", "Применять сразу")
                        checked: studio.live
                        onClicked: studio.toggle()
                    }
                    ActionButton {
                        text: root.t("Refresh", "Обновить")
                        enabled: !studio.busy && !pending.length
                        visible: studio.device !== ""
                        onClicked: studio.read()
                    }
                }
            }
            Note {
                visible: studio.failure !== ""
                color: "#ffba80"
                text: studio.failure
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: scroll.availableWidth - 12
                    spacing: 14
                    enabled: !studio.busy
                    Card {
                        visible: !ready && page !== 6
                        Heading {
                            text: studio.busy ? root.t("Reading…", "Чтение…") : root.deviceName()
                        }
                        Note {
                            text: studio.device !== "" ? root.t("Cannot read this display. See Diagnostics.", "Не удалось прочитать настройки. Откройте диагностику.") : root.t("Select a monitor in the sidebar or explore the demo without writing to hardware.", "Выберите монитор слева или откройте демо без записи на устройство.")
                        }
                        ActionButton {
                            text: root.t("Open demo", "Открыть демо")
                            onClicked: studio.select("demo")
                        }
                    }
                    Rectangle {
                        visible: ready && page === 0
                        radius: 16
                        Layout.fillWidth: true
                        implicitHeight: 258
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0
                                color: "#313356"
                            }
                            GradientStop {
                                position: 1
                                color: "#312427"
                            }
                        }
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 12 + Math.min(342, 142 * root.panelRatio)
                                Layout.preferredHeight: 12 + Math.min(142, 342 / root.panelRatio)
                                radius: 8
                                color: "#141418"
                                Preview {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                }
                                Rectangle {
                                    anchors.top: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 16
                                    height: 13
                                    color: "#aaaab1"
                                }
                                Rectangle {
                                    anchors.top: parent.bottom
                                    anchors.topMargin: 13
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 94
                                    height: 4
                                    radius: 2
                                    color: "#c3c3cb"
                                }
                            }
                            Label {
                                Layout.topMargin: 19
                                Layout.alignment: Qt.AlignHCenter
                                text: root.deviceName()
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.maximumWidth: 480
                            }
                            Label {
                                Layout.alignment: Qt.AlignHCenter
                                color: "#c8c8cf"
                                text: ["input", "kvm", "adaptive-sync"].filter(k => studio.values[k] !== undefined).map(k => root.label(k) + " · " + root.showValue(k, root.val(k))).join("    ")
                            }
                        }
                    }
                    RowLayout {
                        visible: ready && page === 0
                        spacing: 12
                        Repeater {
                            model: ["brightness", "volume"]
                            delegate: Card {
                                required property string modelData
                                visible: studio.values[modelData] !== undefined
                                Layout.preferredWidth: 300
                                ControlRow {
                                    setting: modelData
                                }
                            }
                        }
                    }
                    Preview {
                        visible: ready && (page === 1 || page === 2)
                        Layout.fillWidth: true
                        implicitHeight: 178
                        moving: page === 2 && animate.checked
                    }
                    CheckBox {
                        id: animate
                        visible: ready && page === 2
                        checked: true
                        text: root.t("Motion preview", "Предпросмотр движения")
                    }
                    RowLayout {
                        visible: ready && page === 2 && studio.values.crosshair !== undefined
                        Repeater {
                            model: ["＋", "⊕", "⌖", "✛", "◎", "·"]
                            delegate: ActionButton {
                                required property string modelData
                                required property int index
                                Layout.fillWidth: true
                                text: modelData
                                font.pixelSize: 23
                                highlighted: root.val("crosshair") === index + 1
                                onClicked: studio.edit("crosshair", index + 1)
                            }
                        }
                    }
                    Repeater {
                        model: !ready ? [] : page === 1 ? pictures : page === 2 ? games : page === 3 ? sources : []
                        delegate: Card {
                            required property string modelData
                            visible: studio.values[modelData] !== undefined && (modelData !== "pbp-layout" || root.val("pip") === 2)
                            ControlRow {
                                setting: modelData
                            }
                        }
                    }
                    Note {
                        visible: ready && page > 0 && page < 4 && !([[], pictures, games, sources][page] || []).some(k => studio.values[k] !== undefined)
                        text: root.t("No controls available for this connection.", "Для этого подключения нет доступных настроек.")
                    }

                    RowLayout {
                        visible: ready && (page === 0 || page === 4)
                        Heading {
                            text: root.t("Profile templates", "Шаблоны профилей")
                        }
                        ActionButton {
                            visible: page === 0
                            text: root.t("All profiles", "Все профили")
                            onClicked: root.page = 4
                        }
                    }
                    RowLayout {
                        visible: ready && (page === 0 || page === 4)
                        spacing: 10
                        Repeater {
                            model: [{
                                    "title": root.t("Work", "Работа"),
                                    "values": {
                                        "brightness": 65,
                                        "contrast": 52,
                                        "temperature": 1
                                    }
                                }, {
                                    "title": root.t("Gaming", "Игры"),
                                    "values": {
                                        "brightness": 85,
                                        "contrast": 70,
                                        "temperature": 0,
                                        "game": 1
                                    }
                                }, {
                                    "title": root.t("Evening", "Вечер"),
                                    "values": {
                                        "brightness": 27,
                                        "eye": 1,
                                        "temperature": 2
                                    }
                                }]
                            delegate: Card {
                                required property var modelData
                                Layout.preferredWidth: 200
                                Scene {
                                    Layout.fillWidth: true
                                    implicitHeight: 72
                                    brightness: modelData.values.brightness
                                    temperature: modelData.values.temperature
                                }
                                Heading {
                                    text: modelData.title
                                }
                                ActionButton {
                                    text: root.t("Customize", "Настроить")
                                    enabled: !pending.length
                                    onClicked: {
                                        studio.stage(modelData.values);
                                        profileName.text = modelData.title;
                                        root.page = 1;
                                    }
                                }
                            }
                        }
                    }
                    Note {
                        visible: ready && (page === 4 || page === 5) && !persistent
                        text: root.t("Without a unique ID, profiles become unassigned on disconnect. Automation is disabled.", "Нет уникального идентификатора. После отключения профили потребуется привязать заново. Автоматизация недоступна.")
                    }
                    Card {
                        visible: ready && page === 4 && studio.owner !== ""
                        Note {
                            text: pending.length ? root.t("Save pending changes as a profile.", "Сохраните изменения как профиль.") : root.t("Save current settings except source and KVM.", "Сохраните текущие настройки без источника и KVM.")
                        }
                        RowLayout {
                            TextField {
                                id: profileName
                                Layout.fillWidth: true
                                placeholderText: root.t("Profile name", "Название профиля")
                                maximumLength: 80
                            }
                            ActionButton {
                                text: root.t("Save as new", "Сохранить новый")
                                enabled: profileName.text.trim().length > 0
                                onClicked: {
                                    studio.save(profileName.text, -1);
                                    profileName.clear();
                                }
                            }
                        }
                    }
                    Repeater {
                        model: page === 4 && persistent && studio.device !== "demo" ? studio.unassigned : []
                        delegate: Card {
                            required property int index
                            required property var modelData
                            Heading {
                                text: root.t("Unassigned · ", "Без монитора · ") + modelData.name
                            }
                            Note {
                                text: root.summarize(modelData.values)
                            }
                            ActionButton {
                                text: root.t("Assign to this display", "Привязать к дисплею")
                                onClicked: studio.assign(index)
                            }
                        }
                    }
                    Repeater {
                        model: page === 4 ? studio.profiles : []
                        delegate: Card {
                            required property var modelData
                            required property int index
                            Heading {
                                text: (index + 1) + "   " + modelData.name
                            }
                            Note {
                                text: root.summarize(modelData.values)
                            }
                            RowLayout {
                                ActionButton {
                                    text: root.t("Apply", "Применить")
                                    highlighted: true
                                    enabled: !pending.length
                                    onClicked: studio.apply(index, true)
                                }
                                ActionButton {
                                    text: root.t("Edit", "Изменить")
                                    enabled: !pending.length
                                    onClicked: {
                                        studio.stage(modelData.values);
                                        profileName.text = modelData.name;
                                        root.page = 1;
                                    }
                                }
                                ActionButton {
                                    text: root.t("Update", "Обновить")
                                    enabled: pending.length > 0
                                    onClicked: studio.save(profileName.text.trim() || modelData.name, index)
                                }
                                Item {
                                    Layout.fillWidth: true
                                }
                                ActionButton {
                                    text: root.t("Delete", "Удалить")
                                    onClicked: {
                                        root.clearRule();
                                        studio.removeProfile(index);
                                    }
                                }
                            }
                        }
                    }
                    Card {
                        visible: ready && page === 5 && persistent
                        Heading {
                            text: root.t("Apply a profile", "Применить профиль")
                        }
                        Note {
                            text: studio.profiles.length ? root.t("The first matching rule runs for this display.", "Для дисплея сработает первое подходящее правило.") : root.t("Create a profile first.", "Сначала создайте профиль.")
                        }
                        ComboBox {
                            id: target
                            model: studio.profiles
                            textRole: "name"
                            Layout.fillWidth: true
                        }
                        RowLayout {
                            ComboBox {
                                id: type
                                model: [root.t("At time", "По времени"), root.t("On app launch", "При запуске")]
                                onActivated: eventName.clear()
                            }
                            TextField {
                                id: eventName
                                Layout.fillWidth: true
                                placeholderText: type.currentIndex === 0 ? "18:30" : root.t("Executable, e.g. firefox", "Имя файла, например firefox")
                            }
                        }
                        CheckBox {
                            id: route
                            text: root.t("Allow input and KVM switching", "Разрешить смену входа и KVM")
                        }
                        ActionButton {
                            text: editingRule < 0 ? root.t("Add rule", "Добавить правило") : root.t("Save rule", "Сохранить правило")
                            enabled: target.currentIndex >= 0 && (type.currentIndex === 0 ? /^([01]\d|2[0-3]):[0-5]\d$/.test(eventName.text) : eventName.text.trim() !== "")
                            onClicked: {
                                if (editingRule < 0)
                                    studio.rule(target.currentIndex, type.currentIndex === 0, eventName.text, route.checked);
                                else
                                    studio.replaceRule(editingRule, target.currentIndex, type.currentIndex === 0, eventName.text, route.checked);
                                root.clearRule();
                            }
                        }
                        ActionButton {
                            visible: editingRule >= 0
                            text: root.t("Cancel", "Отменить")
                            onClicked: root.clearRule()
                        }
                    }
                    Repeater {
                        model: page === 5 ? studio.rules : []
                        delegate: Card {
                            required property var modelData
                            required property int index
                            RowLayout {
                                CheckBox {
                                    checked: modelData.enabled
                                    onClicked: studio.changeRule(index, false)
                                }
                                Note {
                                    text: modelData.event + "   →   " + (studio.profiles[modelData.index] || {}).name + (modelData.route ? "   ·   Input / KVM" : "")
                                }
                                ActionButton {
                                    text: root.t("Edit", "Изменить")
                                    onClicked: {
                                        root.editingRule = index;
                                        type.currentIndex = modelData.time ? 0 : 1;
                                        eventName.text = modelData.event;
                                        route.checked = modelData.route;
                                        target.currentIndex = modelData.index;
                                        scroll.contentItem.contentY = 0;
                                    }
                                }
                                ActionButton {
                                    text: root.t("Remove", "Удалить")
                                    onClicked: {
                                        root.clearRule();
                                        studio.changeRule(index, true);
                                    }
                                }
                            }
                        }
                    }
                    Card {
                        visible: page === 5
                        Heading {
                            text: root.t("Global shortcuts", "Глобальные сочетания")
                        }
                        Note {
                            text: root.t("Request Ctrl+Alt+1…9 for the first nine profiles. Alternatively assign this command in desktop settings, replacing 1 with the profile number.", "Запросите Ctrl+Alt+1…9 для первых девяти профилей. Также можно назначить команду в настройках рабочего стола, заменив 1 номером профиля.")
                        }
                        TextField {
                            readOnly: true
                            text: "display-studio-gui --profile 1"
                            Layout.fillWidth: true
                        }
                        ActionButton {
                            text: root.t("Configure shortcuts", "Настроить сочетания")
                            onClicked: keysPortal.enable()
                        }
                        ActionButton {
                            text: root.t("Disable shortcuts", "Отключить сочетания")
                            onClicked: keysPortal.disable()
                        }
                        Note {
                            text: keysPortal.status
                            visible: text !== ""
                        }
                    }
                    Card {
                        visible: page === 6
                        Heading {
                            text: "Display Studio   " + Qt.application.version
                        }
                        Note {
                            text: updates.busy ? root.t("Checking or downloading…", "Проверка или загрузка…") : updates.status === "cancelled" ? root.t("Cancelled", "Отменено") : updates.status === "current" ? root.t("No newer release in this channel.", "В этом канале нет новых версий.") : updates.status
                            visible: text !== ""
                        }
                        ActionButton {
                            visible: updates.busy
                            text: root.t("Cancel", "Отменить")
                            onClicked: updates.cancel()
                        }
                        RowLayout {
                            enabled: !updates.busy
                            ActionButton {
                                text: root.t("Check for updates", "Проверить обновления")
                                onClicked: updates.check()
                            }
                            ActionButton {
                                visible: updates.available !== ""
                                text: root.t("Download and open ", "Скачать и открыть ") + updates.available
                                onClicked: updates.install()
                            }
                        }
                        Heading {
                            text: root.t("Activity", "Журнал")
                        }
                        Note {
                            text: root.t("For DDC/CI check I²C permissions. MSI USB requires a data cable and access to hidraw.", "Для DDC/CI проверьте доступ к I²C. Для MSI USB нужен кабель передачи данных и доступ к hidraw.")
                        }
                        TextArea {
                            text: studio.log
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.Wrap
                            Layout.fillWidth: true
                            font.family: "monospace"
                            font.pixelSize: 12
                        }
                    }
                }
            }
            Card {
                visible: pending.length > 0
                Note {
                    text: pending.map(k => root.label(k) + "  " + root.showValue(k, studio.values[k]) + " → " + root.showValue(k, studio.draft[k])).join("   ·   ")
                    maximumLineCount: compare.checked ? 8 : 1
                    elide: Text.ElideRight
                }
                RowLayout {
                    enabled: !studio.busy
                    ActionButton {
                        id: compare
                        checkable: true
                        text: root.t("Compare", "Сравнить") + " (" + pending.length + ")"
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    ActionButton {
                        text: root.t("Profiles", "Профили")
                        onClicked: root.page = 4
                    }
                    ActionButton {
                        text: root.t("Discard", "Сбросить")
                        onClicked: studio.discard()
                    }
                    ActionButton {
                        text: root.t("Apply", "Применить")
                        highlighted: true
                        onClicked: studio.commit()
                    }
                }
            }
        }
    }
}
