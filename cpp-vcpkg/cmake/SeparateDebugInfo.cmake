include_guard(GLOBAL)

# add_executable / add_library と同じディレクトリで、配布対象の自作ターゲットにだけ適用する.
function(separate_debug_info target)
    if(NOT CMAKE_SYSTEM_NAME STREQUAL "Linux")
        return()
    endif()

    # 静的ライブラリのデバッグ情報は最終リンク先で分離する.
    get_target_property(type ${target} TYPE)
    if(NOT type STREQUAL "EXECUTABLE" AND NOT type STREQUAL "SHARED_LIBRARY")
        return()
    endif()

    # Debug だけをビルドする環境では objcopy を要求しない.
    set(configs ${CMAKE_CONFIGURATION_TYPES} ${CMAKE_BUILD_TYPE})
    list(TRANSFORM configs TOUPPER)
    if(NOT "RELWITHDEBINFO" IN_LIST configs)
        return()
    endif()
    find_program(CMAKE_OBJCOPY NAMES objcopy llvm-objcopy REQUIRED)

    # 出力名や共有ライブラリのバージョンを含め、実ファイル名に .debug を付ける.
    # 分離後の本体には GDB が対応するファイルを探すための名前と CRC を残す.
    set(binary "$<TARGET_FILE:${target}>")
    set(config "$<CONFIG:RelWithDebInfo>")
    add_custom_command(TARGET ${target} POST_BUILD
        COMMAND "$<${config}:${CMAKE_OBJCOPY};--only-keep-debug;${binary};${binary}.debug>"
        COMMAND "$<${config}:${CMAKE_OBJCOPY};--strip-unneeded;--add-gnu-debuglink=${binary}.debug;${binary}>"
        COMMAND_EXPAND_LISTS
        VERBATIM
    )
    set_property(TARGET ${target} APPEND PROPERTY ADDITIONAL_CLEAN_FILES "$<${config}:${binary}.debug>")
endfunction()
