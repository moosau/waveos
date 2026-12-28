#pragma once

#include <QObject>
#include <QString>

// Whoever wants the session over asks the desktop's logout prompt to ask first: the menu's
// Shut Down…, the computer's power button, a shortcut. The desktop's own prompt darkens the
// whole screen and is another system's by its looks; the shell answers to its name on the
// session bus instead, and asks as WaveOS does (LeaveDialog.qml). While the shell is away the
// desktop's is started for the name, so the question is always asked.
class Leaving : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.LogoutPrompt")
    // What is being asked: "logout", "restart", "shutdown", "power" (the power button's, with
    // all of them to choose from), or nothing.
    Q_PROPERTY(QString asking READ asking NOTIFY askingChanged)
    // Whether the windows open now come back at the next login.
    Q_PROPERTY(bool reopen READ reopen WRITE setReopen NOTIFY reopenChanged)
    // How many others are logged in, whose work ends too when the computer stops.
    Q_PROPERTY(int others READ others NOTIFY askingChanged)

public:
    explicit Leaving(QObject *parent = nullptr);

    QString asking() const { return m_asking; }
    bool reopen() const;
    void setReopen(bool reopen);
    int others() const { return m_others; }

    // Answers: ends the session as asked, or not.
    Q_INVOKABLE void logOut();
    Q_INVOKABLE void restart();
    Q_INVOKABLE void shutDown();
    Q_INVOKABLE void cancel();

public Q_SLOTS:
    Q_SCRIPTABLE void promptLogout();
    Q_SCRIPTABLE void promptShutDown();
    Q_SCRIPTABLE void promptReboot();
    Q_SCRIPTABLE void promptAll();

Q_SIGNALS:
    void askingChanged();
    void reopenChanged();

private:
    void ask(const QString &what);
    void leave(const QString &method);

    bool m_checking = false;
    quint64 m_request = 0;
    QString m_asking;
    int m_others = 0;
};
