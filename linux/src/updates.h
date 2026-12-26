#pragma once
#include <QDesktopServices>
#include <QtNetwork>

class Updates : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString status MEMBER status NOTIFY changed)
    Q_PROPERTY(QString available MEMBER available NOTIFY changed)
    Q_PROPERTY(bool busy MEMBER busy NOTIFY changed)
    QNetworkAccessManager net;
    QPointer<QNetworkReply> pending;
    QString status, available, base, file;
    bool busy = false;
    static constexpr auto repo = "VitalyArt/Display-Studio";
    void finish(QString text) {
        status = text;
        busy = false;
        emit changed();
    }
    void get(QUrl url, qint64 limit, std::function<void(QByteArray)> done) {
        QNetworkRequest req(url);
        req.setTransferTimeout(30000);
        req.setRawHeader("User-Agent", "Display-Studio/" DS_VERSION);
        auto r = net.get(req);
        pending = r;
        connect(r, &QNetworkReply::readyRead, r, [=] {
            if (r->bytesAvailable() > limit)
                r->abort();
        });
        connect(r, &QNetworkReply::finished, this, [=] {
            r->deleteLater();
            if (r->error() == QNetworkReply::OperationCanceledError) {
                finish("cancelled");
                return;
            }
            if (r->error() || r->bytesAvailable() > limit) {
                finish(r->errorString());
                return;
            }
            done(r->readAll());
        });
    }

  public:
    static QList<int> parts(QString tag) {
        auto m = QRegularExpression(R"(^v?(\d+)\.(\d+)\.(\d+)(?:-beta\.(\d+))?$)").match(tag);
        if (!m.hasMatch())
            return {};
        return {m.captured(1).toInt(), m.captured(2).toInt(), m.captured(3).toInt(),
                m.captured(4).toInt()};
    }
    static bool newer(QString tag, QString current) {
        auto a = parts(tag), b = parts(current);
        return !a.empty() && !b.empty() && bool(a.last()) == bool(b.last()) && a > b;
    }
    static bool matches(QByteArray data, QByteArray sum) {
        return QCryptographicHash::hash(data, QCryptographicHash::Sha256).toHex() == sum;
    }
    static QString latest(QJsonArray releases, QString current, QString arch) {
        QString best = current;
        for (auto r : releases) {
            auto o = r.toObject();
            auto tag = o["tag_name"].toString();
            if (o["draft"].toBool() || !tag.startsWith("v") || !newer(tag, best) ||
                o["prerelease"].toBool() != tag.contains("-beta."))
                continue;
            QString name = "Display-Studio-" + tag + "-linux-" + arch + ".deb";
            QStringList names;
            for (auto a : o["assets"].toArray())
                names << a.toObject()["name"].toString();
            if (names.contains(name) && names.contains("SHA256SUMS"))
                best = tag;
        }
        return best == current ? QString() : best;
    }
    Q_INVOKABLE void cancel() {
        if (pending && busy)
            pending->abort();
    }
    Q_INVOKABLE void check() {
        if (busy)
            return;
        busy = true;
        available.clear();
        status.clear();
        emit changed();
        get(QUrl(QString("https://api.github.com/repos/%1/releases?per_page=100").arg(repo)), 8000000,
            [this](QByteArray bytes) {
                auto doc = QJsonDocument::fromJson(bytes);
                if (!doc.isArray()) {
                    finish("Invalid release data");
                    return;
                }
                QString current = DS_VERSION;
                if (current.contains("+dev"))
                    current = current.section('+', 0, 0) + "-beta.1";
                available = latest(doc.array(), current, DS_ARCH);
                if (!available.isEmpty()) {
                    file = "Display-Studio-" + available + "-linux-" DS_ARCH ".deb";
                    base = QString("https://github.com/%1/releases/download/%2/").arg(repo, available);
                }
                finish(available.isEmpty() ? "current" : "");
            });
    }
    Q_INVOKABLE void install() {
        if (busy || available.isEmpty())
            return;
        busy = true;
        emit changed();
        get(QUrl(base + "SHA256SUMS"), 65536, [this](QByteArray sums) {
            for (auto line : sums.split('\n')) {
                auto fields = line.simplified().split(' ');
                if (fields.size() != 2 || fields.last() != file.toUtf8())
                    continue;
                get(QUrl(base + file), 128 * 1024 * 1024,
                    [this, sum = fields.first()](QByteArray bytes) {
                        if (!matches(bytes, sum)) {
                            finish("SHA-256 mismatch");
                            return;
                        }
                        QDir dir(QStandardPaths::writableLocation(QStandardPaths::CacheLocation));
                        QSaveFile out(dir.filePath(file));
                        if (!dir.mkpath(".") || !out.open(QIODevice::WriteOnly) ||
                            out.write(bytes) != bytes.size() || !out.commit()) {
                            finish(out.errorString());
                            return;
                        }
                        QDesktopServices::openUrl(QUrl::fromLocalFile(out.fileName()));
                        finish(out.fileName());
                    });
                return;
            }
            finish("Missing SHA-256");
        });
    }
  signals:
    void changed();
};
