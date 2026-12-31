include_guard(GLOBAL)

# add_executable / add_library と同じディレクトリで、separate_debug_info の後に呼ぶ.
# テストには登録しない. 静的・ヘッダーオンリーの依存情報はリンク先に含める.
function(add_build_info target)
    get_target_property(kind "${target}" TYPE)
    if(NOT kind MATCHES "^(EXECUTABLE|SHARED_LIBRARY)$")
        return()
    endif()
    string(TOLOWER "${kind}" artifact_type)

    set(runtime_arg "")
    set(symbols "")
    if(MSVC)
        set(symbols "$<TARGET_PDB_FILE:${target}>")
        # 構成ごとのターゲット設定を評価する. 未設定の場合だけ CMake の既定値を使う.
        # 明示的な空文字列はビルドシステム任せなので、ランタイムを推測しない.
        get_property(has_runtime TARGET "${target}" PROPERTY MSVC_RUNTIME_LIBRARY SET)
        if(has_runtime)
            set(runtime "$<TARGET_GENEX_EVAL:${target},$<TARGET_PROPERTY:${target},MSVC_RUNTIME_LIBRARY>>")
        else()
            set(runtime "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")
        endif()
        set(runtime_arg "-Dmsvc_runtime=${runtime}")
    elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux")
        find_program(CMAKE_READELF NAMES readelf llvm-readelf OPTIONAL)
        set(runtime_arg "-Dreadelf=${CMAKE_READELF}")
        set(symbols "$<$<CONFIG:RelWithDebInfo>:$<TARGET_FILE:${target}>.debug>")
    endif()

    # 生成先とファイル名には OUTPUT_NAME や構成別の接尾辞を反映する.
    set(name "$<TARGET_FILE_PREFIX:${target}>$<TARGET_FILE_BASE_NAME:${target}>")
    set(output "$<TARGET_FILE_DIR:${target}>/${name}.build-info.json")
    set(input "${CMAKE_CURRENT_BINARY_DIR}/build-info/$<CONFIG>/${target}.json")

    set(architecture "${CMAKE_CXX_COMPILER_ARCHITECTURE_ID}")
    if(NOT architecture)
        set(architecture "${CMAKE_SYSTEM_PROCESSOR}")
    endif()
    if(architecture MATCHES "^(AMD64|amd64|x86_64|X64)$")
        set(architecture x64)
    endif()

    _find_vcpkg_executable(vcpkg)
    set(source_dir "${CMAKE_SOURCE_DIR}")
    set(installed "${VCPKG_INSTALLED_DIR}")
    set(triplet "${VCPKG_TARGET_TRIPLET}")
    set(excluded "${VCPKG_LICENSE_EXCLUDED_PORTS}")
    set(vcpkg_root "${Z_VCPKG_ROOT_DIR}")
    if(NOT vcpkg_root AND vcpkg)
        cmake_path(GET vcpkg PARENT_PATH vcpkg_root)
    endif()
    set(manifest "${VCPKG_MANIFEST_DIR}/vcpkg.json")
    if(NOT VCPKG_MANIFEST_DIR)
        set(manifest "${source_dir}/vcpkg.json")
    endif()

    # 設定と依存リストは中間ファイルで渡す. コマンドライン長の制限を避け、
    # 外部ライブラリ名などを CMake スクリプトとして解釈させない.
    set(settings "{}")
    foreach(key IN ITEMS CMAKE_PROJECT_NAME PRODUCT_VERSION_FULL PROJECT_NAME SOFTWARE_VERSION_FULL
            CMAKE_SYSTEM_NAME architecture CMAKE_CXX_COMPILER_ID CMAKE_CXX_COMPILER_VERSION
            CMAKE_VERSION CMAKE_GENERATOR artifact_type source_dir vcpkg vcpkg_root
            installed triplet VCPKG_HOST_TRIPLET excluded manifest)
        string(JSON value STRING_ENCODE "${${key}}")
        string(JSON settings SET "${settings}" "${key}" "${value}")
    endforeach()
    set(ports "$<REMOVE_DUPLICATES:$<TARGET_PROPERTY:${target},TARGET_VCPKG_PORTS>>")
    set(external "$<REMOVE_DUPLICATES:$<TARGET_PROPERTY:${target},TARGET_THIRD_PARTY_LIBRARIES>>")
    file(GENERATE OUTPUT "${input}" CONTENT
        "{\"settings\":${settings},\"ports\":\"${ports}\",\"external\":[$<JOIN:${external},,>]}\n"
        TARGET "${target}"
    )

    # リンクしたときだけ、その時点の Git 情報と分離処理後のファイルのハッシュを記録する.
    add_custom_command(TARGET "${target}" POST_BUILD
        COMMAND "${CMAKE_COMMAND}" "-Dinput=${input}" "-Doutput=${output}"
            "-Dbinary=$<TARGET_FILE:${target}>" "-Dsymbols=${symbols}" "-Dname=${name}"
            "-Dconfiguration=$<CONFIG>" "-Dcpp_standard=$<TARGET_PROPERTY:${target},CXX_STANDARD>"
            "-Dasan=$<IF:$<BOOL:$<TARGET_PROPERTY:${target},TARGET_ASAN>>,true,false>"
            "${runtime_arg}" -P "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/WriteBuildInfo.cmake"
        VERBATIM
    )
    set_property(TARGET "${target}" APPEND PROPERTY ADDITIONAL_CLEAN_FILES "${output}")
endfunction()
