#include "borderconfig.hpp"

#include <algorithm>

namespace hyprduo::shell::config {

int BorderConfig::minThickness() {
    return 2;
}

int BorderConfig::clampedThickness() const {
    return std::max(minThickness(), m_thickness);
}

} // namespace hyprduo::shell::config
