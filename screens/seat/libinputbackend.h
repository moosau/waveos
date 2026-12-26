/*
    KWin's own declaration of its libinput input backend, which its development package
    does not install. Copied unchanged from KWin 6.6 (src/backends/libinput/
    libinputbackend.h); main.cpp is only built against a KWin whose class matches.

    SPDX-FileCopyrightText: 2021 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "core/inputbackend.h"

#include <QThread>

namespace KWin
{

class Session;

namespace LibInput
{
class Connection;
}

class KWIN_EXPORT LibinputBackend : public InputBackend
{
    Q_OBJECT

public:
    explicit LibinputBackend(Session *session, QObject *parent = nullptr);
    ~LibinputBackend() override;

    void initialize() override;
    void updateScreens() override;

private:
    QThread m_thread;
    LibInput::Connection *m_connection = nullptr;
};

} // namespace KWin
