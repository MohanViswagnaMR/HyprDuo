qml_module(hyprduo-state
    URI HyprDuo.State
    INCLUDE_PREFIX state
    SOURCES
        common.cpp
        rootnodes.cpp
    DEPENDENCIES
        HyprDuo.Settings
)
target_link_libraries(hyprduo-state PUBLIC hyprduo-settings)
