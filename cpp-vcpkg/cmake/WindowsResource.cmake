include_guard(GLOBAL)

# RESOURCE_TEMPLATE は呼び出し元の CMakeLists.txt からの相対パスまたは絶対パス.
function(add_windows_resource target template description)
    cmake_path(ABSOLUTE_PATH template NORMALIZE)
    if(NOT EXISTS "${template}" OR IS_DIRECTORY "${template}")
        message(FATAL_ERROR "${target}: RESOURCE_TEMPLATE file not found: ${template}")
    endif()

    # 自動生成に使用するテンプレートは IDE から編集できるように全環境で登録する.
    set_source_files_properties("${template}" PROPERTIES HEADER_FILE_ONLY ON)
    target_sources("${target}" PRIVATE "${template}")
    source_group("Templates" FILES "${template}")
    if(NOT MSVC)
        return()
    endif()

    set(RC_INTERNAL_NAME "${target}")
    set(RC_ORIGINAL_FILENAME "$<TARGET_FILE_NAME:${target}>")
    set(ARTIFACT_FILE_DESCRIPTION "${description}")
    set(APP_ICON "")
    set(APP_ICON_SHA256 "")
    get_target_property(kind "${target}" TYPE)
    if(kind STREQUAL "EXECUTABLE")
        set(RC_FILE_TYPE VFT_APP)
        if(ARTIFACT_FILE_DESCRIPTION STREQUAL "")
            set(ARTIFACT_FILE_DESCRIPTION "${PROJECT_DESCRIPTION}")
        endif()
        if(ARTIFACT_FILE_DESCRIPTION STREQUAL "")
            set(ARTIFACT_FILE_DESCRIPTION "${PROJECT_NAME}")
        endif()

        # 呼び出し元の CMakeLists.txt の隣に app.ico を置くと、実行ファイルに埋め込む.
        # ファイルの追加・削除と、同じ名前での差し替えを追跡する.
        file(GLOB APP_ICON CONFIGURE_DEPENDS LIST_DIRECTORIES false "${CMAKE_CURRENT_SOURCE_DIR}/app.ico")
        if(APP_ICON)
            set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${APP_ICON}")
            # パスが変わらなくても 生成する .rc が更新されるよう、内容のハッシュをコメントに記録する.
            file(SHA256 "${APP_ICON}" APP_ICON_SHA256)
        endif()
    else()
        set(RC_FILE_TYPE VFT_DLL)
        if(ARTIFACT_FILE_DESCRIPTION STREQUAL "")
            set(ARTIFACT_FILE_DESCRIPTION "${target}")
        endif()
    endif()

    # リソースの文字列リテラル用にバックスラッシュと引用符をエスケープする.
    foreach(field IN ITEMS PRODUCT_COMPANY_NAME PRODUCT_COPYRIGHT ARTIFACT_FILE_DESCRIPTION)
        string(REPLACE "\\" "\\\\" RC_${field} "${${field}}")
        string(REPLACE "\"" "\"\"" RC_${field} "${RC_${field}}")
    endforeach()

    windows_version_numbers(PRODUCT_VERSION PRODUCT_VERSION_NUMBERS)
    windows_version_numbers(SOFTWARE_VERSION SOFTWARE_VERSION_NUMBERS)
    set(PRERELEASE_FLAG 0)
    if(NOT SOFTWARE_VERSION_PRERELEASE STREQUAL "" OR NOT PRODUCT_VERSION_PRERELEASE STREQUAL "")
        set(PRERELEASE_FLAG VS_FF_PRERELEASE)
    endif()

    # OUTPUT_NAME や構成別の接尾辞を含む実際のファイル名は生成時に確定する.
    set(dir "${CMAKE_CURRENT_BINARY_DIR}/generated")
    set(resource "${dir}/$<CONFIG>/${target}.rc")
    configure_file("${template}" "${dir}/${target}.rc.in" @ONLY)
    file(GENERATE OUTPUT "${resource}" INPUT "${dir}/${target}.rc.in" TARGET "${target}")
    target_sources("${target}" PRIVATE "${resource}")
    foreach(config IN LISTS CMAKE_CONFIGURATION_TYPES)
        source_group("Generated" FILES "${dir}/${config}/${target}.rc")
    endforeach()
endfunction()
