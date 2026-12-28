#pragma once

#include "look.h"

#include <memory>

namespace KDecoration3
{
class DecorationShadow;
}

namespace WaveOS
{
// The shadow under a window.
std::shared_ptr<KDecoration3::DecorationShadow> makeShadow(const Look::Shadow &shadow);
}
