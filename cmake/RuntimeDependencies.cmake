# cmake --install のスクリプトにもパスの正規化 (CMP0207) を適用する.
cmake_policy(VERSION 4.5)

# インストール後の ELF を読み取り、ツールチェーンや外部ライブラリが追加した検索パスも検査する.
# どちらのタグもない場合は許容する. バイナリは書き換えない.
function(_inspect_linux_search_paths app_dir)
    find_program(CMAKE_READELF NAMES readelf llvm-readelf OPTIONAL)
    if(NOT CMAKE_READELF)
        message(WARNING "[${app_dir}] readelf not found. Skipping RPATH/RUNPATH inspection.")
        return()
    endif()

    # 各要素は $ORIGIN または ${ORIGIN} で始まること. 空要素も検出できるように全体を照合する.
    set(origin "[$](ORIGIN|[{]ORIGIN[}])(/[^:]*)?")
    foreach(binary IN LISTS ARGN)
        execute_process(
            COMMAND "${CMAKE_COMMAND}" -E env LC_ALL=C "${CMAKE_READELF}" --dynamic --wide "${binary}"
            RESULT_VARIABLE result OUTPUT_VARIABLE dynamic ERROR_VARIABLE error
        )
        if(NOT result STREQUAL "0")
            message(WARNING "[${app_dir}] Cannot inspect RPATH/RUNPATH of ${binary}: ${error}")
            continue()
        endif()

        string(REPLACE ";" "\\;" dynamic "${dynamic}")
        string(REPLACE "\n" ";" lines "${dynamic}")
        foreach(line IN LISTS lines)
            if(line MATCHES "\\((RPATH|RUNPATH)\\)[^[]*\\[(.*)\\]")
                set(tag "${CMAKE_MATCH_1}")
                set(paths "${CMAKE_MATCH_2}")
                if(NOT paths MATCHES "^${origin}(:${origin})*$")
                    message(WARNING "[${app_dir}] Unexpected ${tag} in ${binary}: [${paths}]. "
                        "Each entry should be relative to $ORIGIN. Check for absolute, working-directory-relative or empty entries.")
                endif()
            endif()
        endforeach()
    endforeach()
endfunction()

# install(CODE) からアプリごとに呼び出す. ファイルのコピーや削除は行わない.
# 追加引数はプロジェクトで管理する外部ライブラリの検索ディレクトリ.
function(inspect_runtime_dependencies app_dir executable build_dir asan_enabled)
    set(root "$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/${app_dir}")
    set(managed_dirs)
    foreach(dir IN LISTS ARGN)
        cmake_path(NORMAL_PATH dir)
        list(APPEND managed_dirs "${dir}")
    endforeach()
    set(filters)
    if(WIN32)
        set(runtime_dir "${root}/bin")
        file(GLOB libraries LIST_DIRECTORIES false "${runtime_dir}/*.dll")
        # API Set は Windows が解決する仮想名なので、ファイルを検索する前に除外する.
        set(filters PRE_EXCLUDE_REGEXES "^(api|ext)-ms-.*[.]dll$")
        file(TO_CMAKE_PATH "$ENV{SystemRoot}" windows_dir)
        string(TOLOWER "${windows_dir}" windows_dir)
        set(system_dirs "${windows_dir}/system32" "${windows_dir}")
        # OS 標準 DLL を追加する場合は、Windows が提供することを確認してここに列挙する.
        set(system_names
            kernel32.dll kernelbase.dll ntdll.dll ucrtbase.dll msvcrt.dll
            advapi32.dll bcrypt.dll bcryptprimitives.dll crypt32.dll gdi32.dll
            gdi32full.dll imm32.dll iphlpapi.dll msasn1.dll msvcp_win.dll
            ole32.dll oleaut32.dll combase.dll rpcrt4.dll sechost.dll
            shell32.dll shlwapi.dll user32.dll userenv.dll version.dll
            win32u.dll winmm.dll wintrust.dll ws2_32.dll
        )
        set(runtime_family "(msvcp|vcruntime|concrt|vcomp)[0-9]+")
        set(runtime_pattern "^${runtime_family}[a-z0-9_]*[.]dll$")
        # デバッグ版の d は番号の直後 (msvcp140d_atomic_wait) または末尾 (vcruntime140_1d など).
        set(debug_runtime_pattern "^(ucrtbased|${runtime_family}(d(_[a-z0-9_]+)?|_([0-9]+|threads)d))[.]dll$")
        set(asan_pattern "^clang_rt[.]asan(_dbg)?_dynamic-[a-z0-9_]+[.]dll$")
    elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
        set(runtime_dir "${root}/lib")
        file(GLOB libraries LIST_DIRECTORIES false "${runtime_dir}/*.so" "${runtime_dir}/*.so.*")
        set(system_dirs /lib /lib64 /usr/lib /usr/lib64 /lib/x86_64-linux-gnu /usr/lib/x86_64-linux-gnu)
        # x64 の glibc 環境を想定. ディストリビューション固有の名前やパスはここで追加する.
        set(system_names
            ld-linux-x86-64.so.2 libc.so.6 libm.so.6 libpthread.so.0 libdl.so.2 librt.so.1
        )
        set(runtime_pattern "^lib(stdc[+][+]|gcc_s)[.]so[.][0-9.]+$")
        set(asan_pattern "^(libasan|libclang_rt[.]asan-[a-zA-Z0-9_-]+)[.]so([.][0-9]+)*$")
    else()
        message(WARNING "Runtime dependency inspection is not supported on ${CMAKE_HOST_SYSTEM_NAME}")
        return()
    endif()

    # Visual Studio などのマルチ構成でも、実際にインストールする構成で判定する.
    string(TOUPPER "${CMAKE_INSTALL_CONFIG_NAME}" install_config)
    set(is_release FALSE)
    if(install_config MATCHES "^(RELEASE|RELWITHDEBINFO|MINSIZEREL)$")
        set(is_release TRUE)
    endif()

    if(is_release AND CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
        _inspect_linux_search_paths("${app_dir}" "${root}/bin/${executable}" ${libraries})
    endif()

    # OS 標準ライブラリの内部まではたどらない. ディレクトリ全体を除外すると
    # 同じ場所にある C++ ランタイムや外部ライブラリを見逃すため、ファイル単位で指定する.
    set(os_files)
    foreach(dir IN LISTS system_dirs)
        foreach(name IN LISTS system_names)
            if(EXISTS "${dir}/${name}")
                list(APPEND os_files "${dir}/${name}")
            endif()
        endforeach()
    endforeach()

    # 未配置の候補も見つけて報告する.
    # ビルド先は検索にだけ使い、そこにあるだけではプロジェクト管理と判定しない.
    set(search_dirs "${runtime_dir}" ${managed_dirs} "${build_dir}")
    message(STATUS "Runtime dependencies: ${app_dir}")
    # 静的リンクでは共有ライブラリの一覧に現れないため、配布時の注意はアプリごとに 1 回出す.
    if(asan_enabled AND is_release)
        message(WARNING "[${app_dir}] AddressSanitizer is enabled in ${CMAKE_INSTALL_CONFIG_NAME}. "
            "This build is for testing and diagnostics. Disable ENABLE_ASAN before distribution.")
    endif()
    file(GET_RUNTIME_DEPENDENCIES
        EXECUTABLES "${root}/bin/${executable}"
        LIBRARIES ${libraries}
        DIRECTORIES ${search_dirs}
        RESOLVED_DEPENDENCIES_VAR resolved
        UNRESOLVED_DEPENDENCIES_VAR unresolved
        CONFLICTING_DEPENDENCIES_PREFIX conflicts
        POST_EXCLUDE_FILES ${os_files}
        ${filters}
    )

    # --prefix の相対要素やパスの表記の違いを吸収してディレクトリを比較する.
    cmake_path(NORMAL_PATH runtime_dir)
    list(TRANSFORM managed_dirs REPLACE "/+$" "")
    if(WIN32)
        string(TOLOWER "${runtime_dir}" runtime_dir)
        string(TOLOWER "${managed_dirs}" managed_dirs)
    endif()

    foreach(path IN LISTS resolved)
        cmake_path(NORMAL_PATH path)
        cmake_path(GET path FILENAME name)
        cmake_path(GET path PARENT_PATH dir)
        if(WIN32)
            string(TOLOWER "${name}" name)
            string(TOLOWER "${dir}" dir)

            # 配置場所にかかわらず Release 系への混入を知らせる.
            # システム外の DLL はこの後も通常どおり配置状況を検査する.
            if(name MATCHES "${debug_runtime_pattern}")
                if(is_release)
                    message(WARNING "[${app_dir}] Debug runtime dependency detected in ${CMAKE_INSTALL_CONFIG_NAME}: ${path}")
                elseif(dir IN_LIST system_dirs)
                    message(STATUS "  Environment (Debug): ${path}")
                endif()
                if(dir IN_LIST system_dirs)
                    continue()
                endif()
            endif()
        endif()

        # ASan はビルド先やツールチェーンからも解決される. 依存先からの意図しない混入も検出する.
        if(name MATCHES "${asan_pattern}")
            if(asan_enabled)
                message(STATUS "  Environment (ASan): ${path}")
            else()
                message(WARNING "[${app_dir}] Unexpected ASan runtime dependency (ENABLE_ASAN=OFF): ${path}")
            endif()
        elseif(dir IN_LIST system_dirs AND name MATCHES "${runtime_pattern}")
            message(STATUS "  Environment: ${path}")
        elseif(dir STREQUAL runtime_dir)
            message(STATUS "  Project (installed): ${path}")
        elseif(dir IN_LIST managed_dirs)
            message(WARNING "[${app_dir}] Project dependency not installed: ${path}")
        else()
            message(WARNING "[${app_dir}] Unclassified dependency: ${path}")
        endif()
    endforeach()

    foreach(name IN LISTS unresolved)
        message(SEND_ERROR "[${app_dir}] Unresolved dependency: ${name}")
    endforeach()
    foreach(name IN LISTS conflicts_FILENAMES)
        message(SEND_ERROR "[${app_dir}] Conflicting dependency ${name}: ${conflicts_${name}}")
    endforeach()
endfunction()
