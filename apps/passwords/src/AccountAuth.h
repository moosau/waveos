#pragma once

#include <QString>
#include <atomic>

bool authenticateAccount(const QString &password, const std::atomic_bool &cancelled);
