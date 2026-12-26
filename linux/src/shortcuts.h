#pragma once
#include <QtDBus>
struct Binding {
    QString id;
    QVariantMap data;
};
inline QDBusArgument &operator<<(QDBusArgument &a, const Binding &b) {
    a.beginStructure();
    a << b.id << b.data;
    a.endStructure();
    return a;
}
inline const QDBusArgument &operator>>(const QDBusArgument &a, Binding &b) {
    a.beginStructure();
    a >> b.id >> b.data;
    a.endStructure();
    return a;
}
Q_DECLARE_METATYPE(Binding)
class Shortcuts : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString status MEMBER status NOTIFY changed)
    QString status, session;
    QDBusConnection bus = QDBusConnection::sessionBus();
    const QString service = "org.freedesktop.portal.Desktop", path = "/org/freedesktop/portal/desktop",
                  iface = "org.freedesktop.portal.GlobalShortcuts";
    void request(QString method, QVariantList args, const char *slot) {
        QString token = "ds" + QUuid::createUuid().toString(QUuid::Id128);
        QString sender = bus.baseService().mid(1).replace('.', '_');
        QString handle = path + "/request/" + sender + "/" + token;
        bus.connect(service, handle, "org.freedesktop.portal.Request", "Response", this, slot);
        QVariantMap opts{{"handle_token", token}};
        if (method == "CreateSession")
            opts["session_handle_token"] = token;
        auto msg = QDBusMessage::createMethodCall(service, path, iface, method);
        args << opts;
        msg.setArguments(args);
        auto watch = new QDBusPendingCallWatcher(bus.asyncCall(msg), this);
        connect(watch, &QDBusPendingCallWatcher::finished, this, [this, watch] {
            if (watch->isError()) {
                status = watch->error().message();
                emit changed();
            }
            watch->deleteLater();
        });
    }
  private slots:
    void created(uint code, QVariantMap data) {
        session = data.value("session_handle").toString();
        if (code || session.isEmpty()) {
            status = "Portal: " + QString::number(code);
            emit changed();
            return;
        }
        QList<Binding> keys;
        for (int i = 1; i <= 9; i++)
            keys.append(Binding{QString::number(i),
                                {{"description", QString("Display Studio · %1").arg(i)},
                                 {"preferred_trigger", QString("CTRL+ALT+%1").arg(i)}}});
        request("BindShortcuts",
                {QVariant::fromValue(QDBusObjectPath(session)), QVariant::fromValue(keys), QString()},
                SLOT(bound(uint, QVariantMap)));
    }
    void bound(uint code, QVariantMap data) {
        QStringList entries;
        for (auto b : qdbus_cast<QList<Binding>>(data.value("shortcuts")))
            entries << b.id + " · " + b.data.value("trigger_description").toString();
        status = entries.isEmpty() ? "Portal: " + QString::number(code) : entries.join(", ");
        emit changed();
    }
    void activated(QDBusObjectPath s, QString id, qulonglong, QVariantMap) {
        if (s.path() == session)
            emit profile(id.toInt());
    }

  public:
    Shortcuts() {
        qDBusRegisterMetaType<Binding>();
        qDBusRegisterMetaType<QList<Binding>>();
        bus.connect(service, path, iface, "Activated", this,
                    SLOT(activated(QDBusObjectPath, QString, qulonglong, QVariantMap)));
    }
    Q_INVOKABLE void disable() {
        if (!session.isEmpty()) {
            bus.send(QDBusMessage::createMethodCall(service, session, "org.freedesktop.portal.Session",
                                                    "Close"));
            session.clear();
        }
        QSettings().setValue("shortcuts", false);
        status.clear();
        emit changed();
    }
    Q_INVOKABLE void enable() {
        disable();
        QSettings().setValue("shortcuts", true);
        request("CreateSession", {}, SLOT(created(uint, QVariantMap)));
    }
  signals:
    void changed();
    void profile(int slot);
};
