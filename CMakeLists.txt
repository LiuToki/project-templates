cmake_minimum_required(VERSION 4.5.2 FATAL_ERROR)

# プロパティ設定
# CMake 3.26 以降では CMP0143 が NEW の場合、USE_FOLDERS は既定で ON.
# FOLDER は IDE 上のターゲットを分類する. source_group() によるファイルの分類とは独立している.
# set_property(GLOBAL PROPERTY USE_FOLDERS ON)

# CMake が自動生成するターゲットを分類する. 既定のフォルダー名は CMakePredefinedTargets.
set_property(GLOBAL PROPERTY PREDEFINED_TARGETS_FOLDER "CMake")

# プリセットでは製品内の external/vcpkg を使うため、vcpkg 用に PATH や VCPKG_ROOT を設定する必要はない.
# vcpkg のツールチェーンは CMakePresets.json で指定する.
# プリセットを使用しない場合は呼び出し側で環境を指定する.

include(cmake/SemVer.cmake)
set(version_file "${CMAKE_CURRENT_SOURCE_DIR}/VERSION")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${version_file}")
file(READ "${version_file}" product_version)
string(STRIP "${product_version}" product_version)
parse_semver("${product_version}" PRODUCT_VERSION)

# テストの設定
option(BUILD_TESTING "Build tests" OFF)

# vcpkg のツールチェーンは最初の project() で読み込まれるため、使用する機能を先に指定する.
# テスト専用の依存パッケージは vcpkg.json の features.tests.dependencies に追加する.
# 機能を増やす場合も、対応するオプションが有効なときだけ機能名をこのリストに追加する.
if(BUILD_TESTING)
    list(APPEND VCPKG_MANIFEST_FEATURES "tests")
endif()

# Set project settings
# 製品名 (CMAKE_PROJECT_NAME) は下の project() で指定する.
# アプリケーションと共通ライブラリの名前 (PROJECT_NAME) は、それぞれの project() で指定する.
# 出力ファイル名は、各ターゲットの OUTPUT_NAME でソフトウェア名と別に指定できる.
project(
    cpp-vcpkg    # TODO:Project Name
    VERSION "${PRODUCT_VERSION_CORE}"    # Set Project Version.
    # 言語の指定.
    # C 言語のソースもビルドする場合は LANGUAGES C CXX に変更する.
    # CUDA の .cu ファイルもビルドする場合は LANGUAGES CXX CUDA に変更する.
    LANGUAGES CXX
)

# アプリケーションと共通ライブラリで共有する会社名・組織名と著作権表記.
# Windows では、リソースを設定した実行ファイルと自作 DLL のファイルプロパティに使用する.
set(PRODUCT_COMPANY_NAME "{{COMPANY_NAME}}")

# 著作権表記は年を含めて手動で指定する.
# 例: Copyright (C) 2023-2026 LiuToki All rights reserved.
set(PRODUCT_COPYRIGHT "{{COPYRIGHT}}")

# テストの有効化
# BUILD_TESTING を ON から OFF に変更した場合にも
# CTest の登録情報を更新するため、常に有効にする.
# テストプログラムのビルドと登録は各プロジェクトの
# BUILD_TESTING による条件分岐で制御する.
enable_testing()

# Build type
message(STATUS "Build type: ${CMAKE_BUILD_TYPE}")
message(STATUS "vcpkg target: ${VCPKG_TARGET_TRIPLET}")
message(STATUS "vcpkg host: ${VCPKG_HOST_TRIPLET}")

# プリセットでは CMAKE_BINARY_DIR が build/<presetName>/ を指す.
# 例: build/windows-x64-debug/bin/ に実行ファイルと DLL を出力する.

# ビルド成果物の出力先は、すべてのアプリケーション、
# 自作ライブラリ、テストで共有する.
# 同じ出力先に生成されるファイル名が重複しないようにする.
#
# Windows では実行ファイルと共有ライブラリの DLL を
# 同じディレクトリに配置し、複数のプログラムから利用できるようにする.
#
# プロジェクトごとに出力先を変更する場合は、
# DLL の配置と AddressSanitizer のランタイム配置も見直す.

# 実行ファイル、Windows の共有ライブラリ (.dll)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")

# Linux の共有ライブラリ (.so)、ロード可能なモジュール
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")

# 静的ライブラリ (.lib, .a)、Windows のインポートライブラリ (.lib)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")

# Visual Studio などのマルチ構成ジェネレーターでも、構成が 1 種類なら
# 構成別の出力先を明示し、Ninja と同じく bin と lib の直下に出力する.
# 複数の構成を使う場合は、上書きを防ぐため CMake 既定の構成別ディレクトリを残す.
set(shared_runtime_dir "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
get_property(multi_config GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(multi_config)
    list(LENGTH CMAKE_CONFIGURATION_TYPES config_count)
    if(config_count EQUAL 1)
        string(TOUPPER "${CMAKE_CONFIGURATION_TYPES}" config)
        set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_${config} "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
        set(CMAKE_LIBRARY_OUTPUT_DIRECTORY_${config} "${CMAKE_LIBRARY_OUTPUT_DIRECTORY}")
        set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY_${config} "${CMAKE_ARCHIVE_OUTPUT_DIRECTORY}")
    else()
        # ASan などの DLL のコピー先も、実行ファイルの出力先に合わせる.
        string(APPEND shared_runtime_dir "/$<CONFIG>")
    endif()
endif()

# MSVC の全ビルド構成で、実行ファイルと DLL に記録する PDB の参照をファイル名だけにする.
# PDB 自体の出力先は変更せず、実行ファイルや DLL と同じ場所に置く.
if(CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
    # Visual Studio 用の生成時に %_PDB% の % が重複するため、CMake で各ターゲットの PDB 名を取得する.
    add_link_options("/PDBALTPATH:$<TARGET_PDB_FILE_NAME:$<TARGET_PROPERTY:NAME>>")
endif()

# Linux の RelWithDebInfo では自作ターゲットごとにデバッグ情報を別ファイルに分離する.
include(cmake/SeparateDebugInfo.cmake)

# ENABLE_ASAN が ON の場合は、AddressSanitizer で検査するターゲットごとに
# enable_address_sanitizer() を呼ぶ. アプリケーション、自作ライブラリ、テストが対象となる.
# 共通の出力先を設定してから、各プロジェクトを追加する前に読み込む.
option(ENABLE_ASAN "Enable AddressSanitizer" OFF)
if(ENABLE_ASAN)
    include(cmake/AddressSanitizer.cmake)
endif()

# 使用中のツールチェーンファイルのパスを表示する.
message(STATUS "CMAKE_TOOLCHAIN_FILE: ${CMAKE_TOOLCHAIN_FILE}")

# 外部パッケージの導入は製品全体で管理し、使用する依存先は各ソフトウェアで指定する.

# 導入する外部パッケージはルートの vcpkg.json にまとめる.
# バージョンは external/vcpkg の固定コミットとマニフェストで管理し、
# リンク方式は CMakePresets.json の VCPKG_TARGET_TRIPLET で指定する.
#
# find_package は各プロジェクトの CMakeLists.txt に書き、直接使う依存先だけを宣言する.
# 同じパッケージを複数のプロジェクトで使う場合も、それぞれで検索してよい.
# すべてのプロジェクトで不要になったパッケージは vcpkg.json からも削除する.

# インストール時に、各アプリとそのアプリがリンクする自作ライブラリの登録に基づいて
# 外部ライブラリのライセンスをアプリごとに自動収集する.
# ターゲットと同じトリプレットでも配布しないビルド専用ポートだけを列挙する.
include(cmake/ThirdPartyLicenses.cmake)
include(cmake/BuildInfo.cmake)
include(cmake/WindowsResource.cmake)
set(VCPKG_LICENSE_EXCLUDED_PORTS
    vcpkg-cmake
    vcpkg-cmake-config
    vcpkg-cmake-get-vars
)

# 配布する実行ファイルと自作共有ライブラリは、定義したディレクトリで 1 回だけ登録する.
# 静的・ヘッダーオンリーライブラリの情報は最終リンク先に含める.
function(configure_artifact target)
    get_target_property(kind "${target}" TYPE)
    if(NOT kind MATCHES "^(EXECUTABLE|SHARED_LIBRARY)$")
        return()
    endif()

    # Windows リソースはターゲット専用のテンプレートを明示した場合だけ生成する.
    cmake_parse_arguments(PARSE_ARGV 1 arg "" "RESOURCE_TEMPLATE;DESCRIPTION" "")
    if(DEFINED arg_UNPARSED_ARGUMENTS OR DEFINED arg_KEYWORDS_MISSING_VALUES)
        message(FATAL_ERROR "${target}: invalid configure_artifact arguments: "
            "${arg_UNPARSED_ARGUMENTS} ${arg_KEYWORDS_MISSING_VALUES}")
    endif()
    if(DEFINED arg_RESOURCE_TEMPLATE)
        add_windows_resource("${target}" "${arg_RESOURCE_TEMPLATE}" "${arg_DESCRIPTION}")
    endif()

    if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
        if(kind STREQUAL "EXECUTABLE")
            # インストール後の実行ファイルから隣の lib を検索する.
            set_property(TARGET "${target}" APPEND PROPERTY INSTALL_RPATH "$ORIGIN/../lib")
        else()
            # 共有ライブラリから同じ lib にある依存先を検索する.
            set_property(TARGET "${target}" APPEND PROPERTY INSTALL_RPATH "$ORIGIN")
        endif()

        # bin/ と lib/ が配布先と同じ並びになる Release 系の単一構成でだけ、
        # リンク時から配布用 RPATH を使い、インストール時の書き換えを避ける.
        # 複数構成を併用する場合は bin/<構成>/ と lib/<構成>/ になるため自動設定を維持する.
        if(multi_config)
            string(TOUPPER "${CMAKE_CONFIGURATION_TYPES}" configs)
        else()
            string(TOUPPER "${CMAKE_BUILD_TYPE}" configs)
        endif()
        if(configs MATCHES "^(RELEASE|RELWITHDEBINFO|MINSIZEREL)$")
            set_property(TARGET "${target}" PROPERTY BUILD_WITH_INSTALL_RPATH ON)
        endif()
    endif()

    # デバッグ情報を分離してから最終的なファイルのハッシュを記録する.
    separate_debug_info("${target}")
    add_build_info("${target}")
endfunction()

# ルート直下の共通ライブラリは、利用するアプリより先に追加する.
# アプリと同様に、ライブラリ側の CMakeLists.txt で parse_semver() と project() を指定する.
# add_subdirectory(common)

# ---------------------------------------------------------------------------
# cpp-vcpkg
# ---------------------------------------------------------------------------

# ディレクトリ名を変更した場合は、ここに指定するパスも変更する.
add_subdirectory(cpp-vcpkg)

# 全アプリと自作ライブラリの追加後に、配布用ライセンスの登録をリンク関係に反映する.
prepare_license_dependencies("${CMAKE_CURRENT_SOURCE_DIR}")

# CMake 4.5 は RUNTIME_DEPENDENCY_TARGETS の共有ライブラリを各サブディレクトリの最後に配置する.
# 検査は全アプリの add_subdirectory() の後に登録し、選択されたコンポーネントだけを対象にする.
get_property(apps GLOBAL PROPERTY RUNTIME_INSPECTION_TARGETS)
foreach(app IN LISTS apps)
    get_target_property(component ${app} APP_INSTALL_COMPONENT)
    get_target_property(app_dir ${app} APP_INSTALL_DIR)
    get_target_property(managed_dirs ${app} APP_RUNTIME_DIRS)
    install(CODE "
        include([[${CMAKE_CURRENT_SOURCE_DIR}/cmake/RuntimeDependencies.cmake]])
        inspect_runtime_dependencies([[${app_dir}]] [[$<TARGET_FILE_NAME:${app}>]]
            [[$<TARGET_FILE_DIR:${app}>]] [[${ENABLE_ASAN}]] [[${managed_dirs}]])
    " COMPONENT "${component}")
endforeach()
