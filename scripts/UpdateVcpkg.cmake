# vcpkg 本体を更新する. ライブラリのバージョン指定は vcpkg.json で別途管理する.
cmake_minimum_required(VERSION 4.5.2)
include("${CMAKE_CURRENT_LIST_DIR}/VcpkgCommon.cmake")

if(NOT EXISTS "${root}/.git")
    message(FATAL_ERROR "No project repository. Run cmake -P scripts/Initialize.cmake first.")
endif()
get_vcpkg_pin(pinned)
if(pinned STREQUAL "" OR NOT EXISTS "${vcpkg_dir}/.git")
    message(FATAL_ERROR "vcpkg is not initialized. Run cmake -P scripts/Initialize.cmake first.")
endif()

# 検証中の別コミットや、追跡ファイルの変更（ステージ済みを含む）を保護する.
check_vcpkg_checkout("${pinned}")
read_git(changes -C "${vcpkg_path}" status --porcelain --untracked-files=no)
if(NOT changes STREQUAL "")
    message(FATAL_ERROR "Tracked files have changed in ${vcpkg_path}:\n${changes}")
endif()

message(STATUS "vcpkg before: ${pinned}")
run_git(submodule update --remote --checkout -- "${vcpkg_path}")
read_git(updated -C "${vcpkg_path}" rev-parse HEAD)
message(STATUS "vcpkg after:  ${updated}")
bootstrap_vcpkg()

# 親リポジトリの参照は検証後に開発者がステージして確定する.
message(STATUS "Review the change with git diff --submodule=log -- ${vcpkg_path}")
