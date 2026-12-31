# Initialize.cmake と UpdateVcpkg.cmake で共用する.
find_package(Git REQUIRED)

cmake_path(GET CMAKE_CURRENT_LIST_DIR PARENT_PATH root)
set(vcpkg_path "external/vcpkg")
set(vcpkg_dir "${root}/${vcpkg_path}")

if(NOT EXISTS "${root}/vcpkg.json" OR NOT EXISTS "${root}/CMakeLists.txt")
    message(FATAL_ERROR "Expected CMakeLists.txt and vcpkg.json in ${root}")
endif()

function(run_git)
    execute_process(COMMAND "${GIT_EXECUTABLE}" ${ARGN}
        WORKING_DIRECTORY "${root}" COMMAND_ERROR_IS_FATAL ANY)
endfunction()

function(read_git output)
    execute_process(COMMAND "${GIT_EXECUTABLE}" ${ARGN}
        WORKING_DIRECTORY "${root}" COMMAND_ERROR_IS_FATAL ANY
        OUTPUT_VARIABLE value OUTPUT_STRIP_TRAILING_WHITESPACE)
    set(${output} "${value}" PARENT_SCOPE)
endfunction()

# 初回コミット前の再実行でも、インデックスに登録済みのコミットを使う.
function(get_vcpkg_pin output)
    read_git(entry ls-files --stage -- "${vcpkg_path}")
    if(entry STREQUAL "")
        set(${output} "" PARENT_SCOPE)
    elseif(entry MATCHES "^160000 ([0-9a-f]+) 0\t${vcpkg_path}$")
        set(${output} "${CMAKE_MATCH_1}" PARENT_SCOPE)
    else()
        message(FATAL_ERROR "Expected a single Git submodule at ${vcpkg_path}. Check git status.")
    endif()
endfunction()

function(check_vcpkg_checkout pinned)
    read_git(current -C "${vcpkg_path}" rev-parse HEAD)
    if(NOT current STREQUAL pinned)
        message(FATAL_ERROR "${vcpkg_path} is at ${current}, expected ${pinned}. Check the submodule before retrying.")
    endif()
endfunction()

function(bootstrap_vcpkg)
    # 初回実行中は環境変数で、以降はこの vcpkg の -disableMetrics 設定で無効にする.
    # https://learn.microsoft.com/en-us/vcpkg/about/privacy
    set(ENV{VCPKG_DISABLE_METRICS} "1")
    if(CMAKE_HOST_WIN32)
        set(bootstrap bootstrap-vcpkg.bat)
    else()
        set(bootstrap sh ./bootstrap-vcpkg.sh)
    endif()
    execute_process(COMMAND ${bootstrap} -disableMetrics
        WORKING_DIRECTORY "${vcpkg_dir}" COMMAND_ERROR_IS_FATAL ANY)
    if(NOT EXISTS "${vcpkg_dir}/vcpkg.disable-metrics")
        message(FATAL_ERROR "vcpkg did not create its telemetry opt-out file.")
    endif()
endfunction()
