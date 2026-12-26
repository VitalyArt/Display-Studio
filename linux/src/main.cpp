#include "../tests/smoke.h"
#include "shortcuts.h"
#include "studio.h"
#include "updates.h"
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>

int main(int argc, char **argv) {
    if (argc == 2 && QByteArray(argv[1]) == "--version") {
        qInfo("Display Studio " DS_VERSION);
        return 0;
    }
    QApplication app(argc, argv);
    qputenv("QT_QUICK_CONTROLS_STYLE", "Basic");
    app.setOrganizationName("VitalyArt");
    app.setApplicationName("Display Studio");
    app.setDesktopFileName("display-studio");
    app.setApplicationVersion(DS_VERSION);
    app.setWindowIcon(QIcon(":/icon.png"));
    auto args = app.arguments();
    bool test = args.contains("--smoke");
    QString serverName = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation)
                         + "/display-studio-" + QString::number(getuid());
    QLocalServer server;
    bool slot = args.contains("--profile");
    if (!test) {
        QLocalSocket client;
        client.connectToServer(serverName);
        if (client.waitForConnected(500)) {
            client.write(slot ? QByteArray::number(args.value(args.indexOf("--profile") + 1).toInt())
                              : "show");
            client.waitForBytesWritten(500);
            return 0;
        }
        if (slot)
            return 1;
        server.setSocketOptions(QLocalServer::UserAccessOption);
        if (!server.listen(serverName)) {
            if (server.serverError() != QAbstractSocket::AddressInUseError)
                return 1;
            QLocalServer::removeServer(serverName);
            if (!server.listen(serverName))
                return 1;
        }
    }
    std::unique_ptr<QTemporaryDir> testSettings;
    if (test) {
        testSettings = std::make_unique<QTemporaryDir>();
        if (!testSettings->isValid())
            return 2;
        QSettings::setPath(QSettings::NativeFormat, QSettings::UserScope, testSettings->path());
    }
    Studio s;
    Updates updates;
    Shortcuts keys;
    QQmlApplicationEngine engine;
    auto ctx = engine.rootContext();
    ctx->setContextProperty("studio", &s);
    ctx->setContextProperty("updates", &updates);
    ctx->setContextProperty("keysPortal", &keys);
    bool warning = false;
    QObject::connect(&engine, &QQmlEngine::warnings, &app, [&](auto) { warning = true; });
    engine.load(QUrl("qrc:/qml/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 2;
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QMenu menu;
    QSystemTrayIcon tray(app.windowIcon());
    auto show = [&] {
        if (!window->isVisible())
            s.reopen();
        window->showNormal();
        window->raise();
        window->requestActivate();
    };
    QObject::connect(&server, &QLocalServer::newConnection, &app, [&] {
        auto client = server.nextPendingConnection();
        QObject::connect(client, &QLocalSocket::disconnected, client, &QObject::deleteLater);
        QObject::connect(client, &QLocalSocket::readyRead, &app, [&, client] {
            auto msg = client->readAll();
            if (msg == "show")
                show();
            else
                s.shortcut(msg.toInt());
        });
    });
    QObject::connect(&keys, &Shortcuts::profile, &s, &Studio::shortcut);
    QObject::connect(&tray, &QSystemTrayIcon::activated, &app, [&](auto r) {
        if (r == QSystemTrayIcon::Trigger)
            show();
    });
    QObject::connect(&menu, &QMenu::aboutToShow, &app, [&] {
        menu.clear();
        menu.addAction("Display Studio", show);
        menu.addSeparator();
        for (auto key : {QString("brightness"), QString("volume")})
            if (s.values.contains(key)) {
                for (int diff : {-5, 5}) {
                    auto label = s.ru ? (key == "brightness" ? "Яркость" : "Громкость") : key;
                    menu.addAction(label + (diff > 0 ? " +5" : " −5"),
                                   [&, key, diff] {
                                       if (s.draft.empty() && s.values.contains(key))
                                           s.send({{key, qBound(0, s.values[key].toInt() + diff, 100)}},
                                                  true);
                                   })
                        ->setEnabled(!s.busy && s.draft.empty());
                }
            }
        for (int i = 0; i < s.profiles.size(); i++)
            menu.addAction(s.profiles[i].toMap()["name"].toString(), [&, i] { s.apply(i, true); })
                ->setEnabled(!s.busy && s.draft.empty());
        menu.addSeparator();
        menu.addAction(s.ru ? "Выход" : "Quit", &app, &QApplication::quit);
    });
    tray.setContextMenu(&menu);
    if (!test)
        tray.show();
    app.setQuitOnLastWindowClosed(false);
    QObject::connect(window, &QWindow::visibleChanged, &app, [&](bool visible) {
        if (visible || test)
            return;
        if (!QSystemTrayIcon::isSystemTrayAvailable())
            QTimer::singleShot(0, &app, &QApplication::quit);
        else
            s.discard();
    });
    Smoke smoke(s, window, warning);
    if (test) {
        smoke.start();
    } else {
        if (QSettings().value("shortcuts").toBool())
            keys.enable();
        if (!QString(DS_VERSION).contains("+dev"))
            QTimer::singleShot(2500, &updates, &Updates::check);
    }
    if (test || args.contains("--demo"))
        s.select("demo");
    else
        s.scan();
    return app.exec();
}
