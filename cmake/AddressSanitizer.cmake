include_guard(GLOBAL)

# 実行ファイルは共通の出力先を使うため、DLL のコピー処理は全プロジェクトで共有する.
if(CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
    block()
        # 開発者用のシェル以外でも実行できるよう、共通の出力先に ASan の DLL を配置する.
        cmake_path(GET CMAKE_CXX_COMPILER PARENT_PATH msvc_bin)
        find_file(asan_runtime NAMES clang_rt.asan_dynamic-x86_64.dll
            PATHS "${msvc_bin}" NO_DEFAULT_PATH NO_CACHE REQUIRED)

        # Visual Studio などで構成別ディレクトリを使うかどうかはルートの CMakeLists.txt で決める.
        add_custom_target(copy_asan_runtime
            COMMAND "${CMAKE_COMMAND}" -E make_directory "${shared_runtime_dir}"
            COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${asan_runtime}" "${shared_runtime_dir}"
            VERBATIM
        )
        set_target_properties(copy_asan_runtime PROPERTIES FOLDER "Utilities")
    endblock()
endif()

# 外部ライブラリに設定が及ばないよう、検査対象の自作ターゲットごとに呼び出す.
function(enable_address_sanitizer target)
    set_property(TARGET ${target} PROPERTY TARGET_ASAN ON)
    if(MSVC)
        # ASan は /RTC とインクリメンタルリンクを併用できない.
        set_property(TARGET ${target} PROPERTY MSVC_RUNTIME_CHECKS "")
        target_compile_options(${target} PRIVATE "$<$<COMPILE_LANGUAGE:CXX>:/fsanitize=address>")
        target_link_options(${target} PRIVATE /INCREMENTAL:NO)
        if(TARGET copy_asan_runtime)
            add_dependencies(${target} copy_asan_runtime)
        endif()
    elseif(CMAKE_CXX_COMPILER_ID MATCHES "^(GNU|Clang|AppleClang)$")
        target_compile_options(${target} PRIVATE
            "$<$<COMPILE_LANGUAGE:CXX>:-fsanitize=address;-fno-omit-frame-pointer>"
        )
        target_link_options(${target} PRIVATE -fsanitize=address)
    else()
        message(FATAL_ERROR "ENABLE_ASAN is not supported for ${CMAKE_CXX_COMPILER_ID}")
    endif()
endfunction()
