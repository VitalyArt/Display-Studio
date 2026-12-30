#pragma once
#include <QtConcurrent>
#include <QtDBus>
#include <QtWidgets>
#include <unistd.h>

extern "C" char *msi_request(const char *);
extern "C" void msi_free(char *);
using Map = QVariantMap;
inline QVariant callCore(Map request) {
    auto data = QJsonDocument::fromVariant(request).toJson(QJsonDocument::Compact);
    char *response = msi_request(data.constData());
    auto result = QJsonDocument::fromJson(response).toVariant();
    msi_free(response);
    return result;
}

class Studio : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList schema MEMBER schema CONSTANT)
    Q_PROPERTY(QVariantList devices MEMBER devices NOTIFY changed)
    Q_PROPERTY(QVariantList unassigned MEMBER unassigned NOTIFY changed)
    Q_PROPERTY(QVariantList profiles MEMBER profiles NOTIFY changed)
    Q_PROPERTY(QVariantList rules MEMBER rules NOTIFY changed)
    Q_PROPERTY(QVariantMap values MEMBER values NOTIFY changed)
    Q_PROPERTY(QVariantMap draft MEMBER draft NOTIFY changed)
    Q_PROPERTY(QString device MEMBER device NOTIFY changed)
    Q_PROPERTY(QString owner MEMBER owner NOTIFY changed)
    Q_PROPERTY(QString log MEMBER log NOTIFY changed)
    Q_PROPERTY(bool busy MEMBER busy NOTIFY changed)
    Q_PROPERTY(bool live MEMBER live NOTIFY changed)
    Q_PROPERTY(bool ru MEMBER ru CONSTANT)
    friend class Smoke;
    QSettings prefs;
    QVariantList unassigned;
    bool stable() const { return !owner.isEmpty() && !owner.startsWith("session:"); }
    void saveUnassigned() {
        prefs.setValue("unassigned", QJsonDocument::fromVariant(unassigned).toJson());
    }
    QFutureWatcher<QVariant> worker;
    QTimer tick;
    QString minute;
    QSet<QString> processes;
    bool rescan = false, refresh = false, sleeping = false;
    QElapsedTimer manual;
    void note(QString msg) {
        log = (QTime::currentTime().toString() + "  " + msg + "\n" + log).left(16000);
    }
    void run(Map q) {
        failure.clear();
        busy = true;
        emit changed();
        worker.setFuture(QtConcurrent::run([q] {
            QVariant result = callCore(q);
            if (q["op"] == "apply") {
                auto m = result.toMap();
                m["after"] = callCore({{"op", "read"}, {"device", q["device"]}});
                return QVariant(m);
            }
            return result;
        }));
    }
    void complete() {
        busy = false;
        if (rescan) {
            rescan = false;
            scan();
            return;
        }
        auto result = worker.result();
        if (result.typeId() == QMetaType::QVariantList) {
            devices = result.toList();
            note(QString::number(devices.size()) + (ru ? " устройств" : " devices"));
            if (devices.isEmpty())
                note(ru ? "Проверьте I²C и права на hidraw"
                        : "Check I²C and hidraw permissions");
        } else {
            auto m = result.toMap();
            bool writing = m.contains("after");
            for (auto part : {m, m.value("after").toMap()}) {
                if (part.isEmpty())
                    continue;
                part.remove("after");
                if (part.contains("error"))
                    failure = part["error"].toString();
                else if (!part.value("unconfirmed").toMap().empty() ||
                         !part.value("skipped").toList().empty() ||
                         (writing && !part.value("errors").toMap().empty()))
                    failure = ru ? "Часть настроек не подтверждена. Откройте диагностику."
                                 : "Some settings were not confirmed. See Diagnostics.";
                writing = false;
                note(
                    QString::fromUtf8(QJsonDocument::fromVariant(part).toJson(QJsonDocument::Compact)));
            }
            values = m.value("after", m).toMap().value("values").toMap();
        }
        emit changed();
        if (refresh) {
            refresh = false;
            read();
        }
    }
    void store() {
        if (owner.isEmpty())
            return;
        if (!stable()) {
            prefs.setValue("sessionProfiles", QJsonDocument::fromVariant(profiles).toJson());
            emit changed();
            return;
        }
        prefs.setValue(
            "displays/" + owner,
            QJsonDocument::fromVariant(Map{{"profiles", profiles}, {"rules", rules}}).toJson());
        prefs.sync();
        if (prefs.status() != QSettings::NoError)
            note(ru ? "Ошибка сохранения" : "Save failed");
        emit changed();
    }
    QSet<QString> running() {
        QSet<QString> names;
        for (auto pid : QDir("/proc").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            if (!pid.toInt())
                continue;
            QFileInfo info("/proc/" + pid);
            if (info.ownerId() != getuid())
                continue;
            QString name = QFileInfo(QFile::symLinkTarget(info.filePath() + "/exe")).fileName();
            if (!name.isEmpty())
                names.insert(name);
        }
        return names;
    }
    bool watchApps() const {
        for (const auto &entry : rules) {
            auto r = entry.toMap();
            if (r["enabled"].toBool() && !r["time"].toBool())
                return true;
        }
        return false;
    }
    void poll() {
        if (rules.isEmpty() || sleeping)
            return;
        QString now = QTime::currentTime().toString("HH:mm");
        bool timed = minute != now;
        minute = now;
        QSet<QString> started;
        if (watchApps()) {
            auto current = running();
            started = current - processes;
            processes = current;
        }
        dispatch(now, timed, started);
    }
    void dispatch(const QString &now, bool timed, const QSet<QString> &started) {
        if (busy || !draft.empty() || manual.elapsed() < 1000 || !stable())
            return;
        for (auto entry : rules) {
            auto r = entry.toMap();
            if (!r["enabled"].toBool())
                continue;
            QString event = r["event"].toString();
            if (r["time"].toBool() ? timed && now == event : started.contains(event)) {
                apply(r["index"].toInt(), r["route"].toBool());
                return;
            }
        }
    }

  public:
    bool ru = QLocale::system().language() == QLocale::Russian, busy = false, live = false;
    QString log, owner, device;
    Q_PROPERTY(QString failure MEMBER failure NOTIFY changed)
    QString failure;
    QVariantList schema = callCore({{"op", "schema"}}).toList(), devices, profiles, rules;
    Map values, draft;
    Studio() {
        for (auto key : {"unassigned", "sessionProfiles"})
            unassigned.append(
                QJsonDocument::fromJson(prefs.value(key).toByteArray()).toVariant().toList());
        if (!unassigned.isEmpty()) {
            saveUnassigned();
            prefs.remove("sessionProfiles");
        }
        connect(&worker, &QFutureWatcher<QVariant>::finished, this, &Studio::complete);
        connect(&tick, &QTimer::timeout, this, &Studio::poll);
        tick.start(1500);
        manual.start();
        QDBusConnection::systemBus().connect("org.freedesktop.login1", "/org/freedesktop/login1",
                                             "org.freedesktop.login1.Manager", "PrepareForSleep", this,
                                             SLOT(sleep(bool)));
    }
    ~Studio() { worker.waitForFinished(); }
    Q_INVOKABLE QScreen *screenFor(QString id, QVariantList entries) const {
        for (const auto &entry : entries) {
            const auto d = entry.toMap();
            if (d.value("id") != id)
                continue;
            const bool hid = id.startsWith("hid:");
            const auto fields = d.value("model").toString().split(':');
            const auto model = fields.value(hid ? 0 : 1).simplified();
            QList<QScreen *> matches;
            for (auto *screen : QGuiApplication::screens()) {
                if (!hid && !fields.value(2).isEmpty() && !screen->serialNumber().isEmpty()
                    && fields.value(2) != screen->serialNumber())
                    continue;
                if ((!model.isEmpty() && screen->model().simplified().compare(model, Qt::CaseInsensitive) == 0)
                    || (hid && (screen->manufacturer().startsWith("MSI", Qt::CaseInsensitive)
                                || screen->model().contains("MAG401QR", Qt::CaseInsensitive))))
                    matches.append(screen);
            }
            if (matches.size() == 1)
                return matches.first();
        }
        return nullptr;
    }
    Q_INVOKABLE void scan() {
        if (busy)
            return;
        select("");
        devices.clear();
        run({{"op", "list"}});
    }
    Q_INVOKABLE void select(QString id) {
        if (busy)
            return;
        if (owner.startsWith("session:")) {
            unassigned.append(profiles);
            saveUnassigned();
            prefs.remove("sessionProfiles");
        }
        device = id;
        values.clear();
        draft.clear();
        live = false;
        owner.clear();
        if (id == "demo")
            owner = "demo";
        for (auto d : devices)
            if (d.toMap()["id"] == id)
                owner = d.toMap()["identity"].toString();
        if (!id.isEmpty() && owner.isEmpty())
            owner = "session:" + QUuid::createUuid().toString();
        auto obj = owner.isEmpty()
                       ? Map()
                       : QJsonDocument::fromJson(prefs.value("displays/" + owner).toByteArray())
                             .toVariant()
                             .toMap();
        profiles = obj["profiles"].toList();
        rules = obj["rules"].toList();
        resetEvents();
        emit changed();
        read();
    }
    void resetEvents() {
        minute = QTime::currentTime().toString("HH:mm");
        if (watchApps())
            processes = running();
    }
    Q_INVOKABLE void assign(int index) {
        if (!stable() || busy || index < 0 || index >= unassigned.size())
            return;
        profiles.append(unassigned.takeAt(index));
        saveUnassigned();
        store();
    }
    Q_INVOKABLE void read() {
        if (!busy && !device.isEmpty())
            run({{"op", "read"}, {"device", device}});
    }
    Q_INVOKABLE void reopen() {
        if (busy)
            refresh = true;
        else
            read();
    }
    Q_INVOKABLE void discard() {
        draft.clear();
        emit changed();
    }
    Q_INVOKABLE void toggle() {
        if (draft.empty() && !busy) {
            live = !live;
            emit changed();
        }
    }
    Q_INVOKABLE void edit(QString key, int value) {
        if (busy || !values.contains(key))
            return;
        manual.restart();
        if (live) {
            send({{key, value}}, true);
            return;
        }
        if (key == "pip" && value != 2)
            draft.remove("pbp-layout");
        if (values[key].toInt() == value)
            draft.remove(key);
        else
            draft[key] = value;
        emit changed();
    }
    Q_INVOKABLE void stage(Map changes) {
        if (busy)
            return;
        draft.clear();
        for (auto it = changes.begin(); it != changes.end(); ++it)
            if (values.contains(it.key()) || (it.key() == "pbp-layout" && changes.value("pip").toInt() == 2))
                draft.insert(it.key(), it.value().toInt());
        live = false;
        emit changed();
    }
    Q_INVOKABLE void commit() {
        manual.restart();
        send(draft, true);
    }
    void send(Map changes, bool route) {
        if (busy || device.isEmpty() || changes.isEmpty() || sleeping)
            return;
        for (auto key : changes.keys())
            if (!values.contains(key) && !(key == "pbp-layout" && changes.value("pip").toInt() == 2)) {
                failure = (ru ? "Недоступно: " : "Unavailable: ") + key;
                note(failure);
                emit changed();
                return;
            }
        draft.clear();
        run({{"op", "apply"}, {"device", device}, {"values", changes}, {"route", route}});
    }
    Q_INVOKABLE void save(QString name, int index) {
        if (owner.isEmpty() || busy || name.trimmed().isEmpty() || values.isEmpty())
            return;
        auto changes = draft;
        if (index >= 0 && index < profiles.size()) {
            auto prev = profiles[index].toMap()["values"].toMap();
            prev.insert(changes);
            changes = prev;
        }
        if (changes.isEmpty()) {
            changes = values;
            changes.remove("input");
            changes.remove("kvm");
        }
        if (changes.isEmpty())
            return;
        Map p{{"name", name.trimmed()}, {"values", changes}};
        if (index < 0)
            profiles << p;
        else if (index < profiles.size())
            profiles[index] = p;
        store();
    }
    Q_INVOKABLE void removeProfile(int i) {
        if (i < 0 || i >= profiles.size())
            return;
        profiles.removeAt(i);
        for (int j = rules.size() - 1; j >= 0; --j) {
            auto rule = rules[j].toMap();
            int n = rule["index"].toInt();
            if (n == i)
                rules.removeAt(j);
            else if (n > i) {
                rule["index"] = n - 1;
                rules[j] = rule;
            }
        }
        store();
    }
    Q_INVOKABLE void apply(int index, bool route) {
        if (index < 0 || index >= profiles.size() || !draft.empty() || owner.isEmpty())
            return;
        send(profiles[index].toMap()["values"].toMap(), route);
    }
    Q_INVOKABLE void rule(int index, bool time, QString event, bool route) {
        if (!stable() || index < 0 || index >= profiles.size() || event.trimmed().isEmpty())
            return;
        if (time && !QTime::fromString(event, "HH:mm").isValid())
            return;
        rules << Map{{"index", index},
                     {"time", time},
                     {"event", event.trimmed()},
                     {"route", route},
                     {"enabled", true}};
        resetEvents();
        store();
    }
    Q_INVOKABLE void replaceRule(int pos, int index, bool time, QString event, bool route) {
        if (pos < 0 || pos >= rules.size() || !stable() || index < 0 || index >= profiles.size() ||
            event.trimmed().isEmpty())
            return;
        if (time && !QTime::fromString(event, "HH:mm").isValid())
            return;
        rules[pos] = Map{{"index", index},
                         {"time", time},
                         {"event", event.trimmed()},
                         {"route", route},
                         {"enabled", rules[pos].toMap()["enabled"]}};
        resetEvents();
        store();
    }
    Q_INVOKABLE void changeRule(int i, bool remove) {
        if (i < 0 || i >= rules.size())
            return;
        if (remove)
            rules.removeAt(i);
        else {
            auto m = rules[i].toMap();
            m["enabled"] = !m["enabled"].toBool();
            rules[i] = m;
        }
        store();
    }
  public slots:
    void sleep(bool prepare) {
        sleeping = prepare;
        if (!prepare) {
            if (busy)
                rescan = true;
            else
                scan();
        }
    }
    void shortcut(int slot) {
        if (slot >= 1 && slot <= 9) {
            manual.restart();
            apply(slot - 1, true);
        }
    }
  signals:
    void changed();
};
