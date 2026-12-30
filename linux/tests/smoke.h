#pragma once
#include "../src/studio.h"
#include "../src/updates.h"
#include <QQuickWindow>

// Keep tests in the shipped executable so packaging tests exercise the installed QML and Rust library.
class Smoke {
    int phase = 0;
    Studio &s;
    QQuickWindow *window;
    QTimer timer;
    bool &warning;
    bool checks() {
        QJsonObject release{
            {"tag_name", "v1.0.1"},
            {"draft", false},
            {"prerelease", false},
            {"assets", QJsonArray{QJsonObject{{"name", "SHA256SUMS"}},
                                  QJsonObject{{"name", "Display-Studio-v1.0.1-linux-arm64.deb"}}}}};
        if (Updates::latest({release}, "1.0.0", "arm64") != "v1.0.1" ||
            !Updates::latest({release}, "1.0.0", "amd64").isEmpty() ||
            !Updates::latest({release}, "1.0.1", "arm64").isEmpty())
            return false;
        release["draft"] = true;
        return Updates::latest({release}, "1.0.0", "arm64").isEmpty() &&
               Updates::newer("v1.0.0-beta.10", "1.0.0-beta.9") &&
               !Updates::newer("v2.0.0-beta.1", "1.0.0") && !Updates::matches("bad", "wrong") &&
               Updates::matches("abc",
                                "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    }
    void step() {
        if (s.busy)
            return;
        if (phase >= 3 && phase <= 9 && qApp->arguments().contains("--screenshots"))
            window->grabWindow().save(QString("page-%1.png").arg(phase - 3));
        if (phase == 0) {
            if (s.schema.size() != 31 || !s.values.contains("brightness") || !checks())
                return qApp->exit(3);
            s.edit("brightness", 37);
            s.discard();
            if (!s.draft.empty())
                return qApp->exit(4);
            s.stage({{"brightness", 37}});
            s.save("Test", -1);
            s.rule(0, true, "12:34", false);
            s.commit();
        } else if (phase == 1) {
            if (s.values["brightness"].toInt() != 37)
                return qApp->exit(5);
            s.select("demo");
        } else if (phase <= 8) {
            if (s.profiles.size() != 1 || s.rules.size() != 1)
                return qApp->exit(6);
            window->setProperty("page", phase - 2);
        } else if (phase == 9) {
            s.stage({{"brightness", 62}, {"input", 0}});
            s.save("Second", -1);
            s.rule(1, true, "12:34", false);
            s.rule(1, false, "test-program", false);
            s.discard();
            s.toggle();
            s.edit("brightness", 50);
        } else if (phase == 10) {
            if (s.values["brightness"].toInt() != 50)
                return qApp->exit(9);
            if (s.manual.elapsed() < 1100)
                return;
            s.dispatch("12:34", true, {});
        } else if (phase == 11) {
            if (s.values["brightness"].toInt() != 37)
                return qApp->exit(10);
            s.dispatch("", false, {"test-program"});
        } else if (phase == 12) {
            if (s.values["brightness"].toInt() != 62 || s.values["input"].toInt() == 0 ||
                s.failure.isEmpty())
                return qApp->exit(11);
            s.shortcut(1);
        } else if (phase == 13) {
            if (s.values["brightness"].toInt() != 37)
                return qApp->exit(12);
            s.removeProfile(0);
            if (s.rules.size() != 2 || s.rules.first().toMap()["index"].toInt() != 0)
                return qApp->exit(13);
            s.select("");
            if (!s.profiles.empty() || !s.values.empty() || !s.rules.empty())
                return qApp->exit(14);
        } else
            return qApp->exit(warning ? 7 : 0);
        ++phase;
    }

  public:
    Smoke(Studio &studio, QQuickWindow *win, bool &warnings)
        : s(studio), window(win), warning(warnings) {}
    void start() {
        s.tick.stop(); // The test supplies deterministic time and launch events.
        QObject::connect(&timer, &QTimer::timeout, &timer, [this] { step(); });
        timer.start(150);
        QTimer::singleShot(20000, &timer, [] { qApp->exit(8); });
    }
};
