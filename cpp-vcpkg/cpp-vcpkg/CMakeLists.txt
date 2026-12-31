# ソフトウェアの基本設定
# 製品全体の VERSION とは独立して、このソフトウェアの版を指定する。
parse_semver("0.1.0" SOFTWARE_VERSION)
# このソフトウェアの名前 (PROJECT_NAME) を指定する. 複製時は他のソフトウェアと異なる名前にする.
project(
    cpp-vcpkg
    VERSION "${SOFTWARE_VERSION_CORE}"
    # Windows のファイルの説明. 省略時はソフトウェア名を使用する.
    # DESCRIPTION "Sample Application"
    LANGUAGES CXX
)

# C++ の共通設定. 同階層にアプリや共通ライブラリを追加する場合も、各 CMakeLists.txt で読み込む.
include("${CMAKE_SOURCE_DIR}/cmake/CppSettings.cmake")

# アプリケーションと共通ライブラリは、ソフトウェアごとに IDE 上のフォルダーを分ける.
set(CMAKE_FOLDER "${PROJECT_NAME}")

# 既定ではソフトウェア名をビルドターゲット名と出力ファイル名に使う.
# ターゲット名を変える場合は、ビルド全体で一意になるように指定する.
set(TARGET_NAME "${PROJECT_NAME}")
# 出力ファイル名だけを変える場合は、拡張子を除いた名前を指定する.
# 出力先を共有する他の成果物とファイル名が重複しないようにする.
set(OUTPUT_NAME "${TARGET_NAME}")

message(STATUS "Product: ${CMAKE_PROJECT_NAME} ${PRODUCT_VERSION_FULL}")
message(STATUS "Project: ${PROJECT_NAME} ${SOFTWARE_VERSION_FULL}")
message(STATUS "Target: ${TARGET_NAME}, output: ${OUTPUT_NAME}")

# Configure files
# CMake の構成時に version.h を generated/ に生成する.
# MSVC 用のリソースは下の configure_artifact でターゲットごとに生成する.
set(GENERATED_DIR "${CMAKE_CURRENT_BINARY_DIR}/generated")

configure_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/version.h.in"
    "${GENERATED_DIR}/version.h"
    @ONLY
)

# Header files / Source files
# アプリケーションのソースファイルとヘッダーを機能ごとにまとめる.
set(APP_SOURCES
    main.cpp

    # ファイル追加例.
    # network/client.hpp
    # network/client.cpp
)

# 自動生成に使用するテンプレートは IDE から編集できるように全環境で登録する.
set(TEMPLATE_FILES
    version.h.in
)
set_source_files_properties(${TEMPLATE_FILES} PROPERTIES HEADER_FILE_ONLY ON)

# 構成時に生成したファイルだけを登録する. .rc は configure_artifact でリソースとしてコンパイルする.
set(GENERATED_FILES
    "${GENERATED_DIR}/version.h"
)

# ビルド情報とライセンス収集に共通の設定. 自作ライブラリの追加前に指定する.
# このアプリで配布しないと確認したビルド専用ポートがあれば除外する.
# list(APPEND VCPKG_LICENSE_EXCLUDED_PORTS example-build-tool)

# このプロジェクトが直接使うパッケージとコンポーネントをここで検索する.
# 必要な場合だけ最低バージョンを指定し、使うターゲットの target_link_libraries に追加する.
# 自作ライブラリを別のディレクトリに分けた場合、そのライブラリの依存先は
# ライブラリ側の CMakeLists.txt で検索する.
#
# 配布するアプリが使う vcpkg のポート名は、add_executable / add_library の後に
# register_vcpkg_ports(使用する自作ターゲット ポート名...) で登録する.
# 静的・ヘッダーオンリーも対象. 間接依存は自動収集するので、直接使うものだけを指定する.
# 内部ライブラリ側も同様に登録する. テスト専用の依存先は登録しない.
# 例: PNG::PNG は register_vcpkg_ports(${TARGET_NAME} libpng)、
# Eigen3::Eigen は register_vcpkg_ports(${TARGET_NAME} eigen3).

# ---------------------------------------------------------------------------
# Boost
# ---------------------------------------------------------------------------

# If needed.

# Boost の静的ライブラリを検索する場合の設定例.
# vcpkg 使用時は VCPKG_TARGET_TRIPLET でリンク方式を
# 管理するため、ここでは明示的に指定しない.
#set(Boost_USE_STATIC_LIBS        ON) # only find static libs

# マルチスレッド対応版の Boost ライブラリを検索する.
# 既定で有効なため、明示的に指定しない.
# アプリケーション自体のマルチスレッド処理を制御する設定ではない.
#set(Boost_USE_MULTITHREADED      ON)

# Boost が使用する C/C++ ランタイムのリンク方式を指定する.
# ON  は静的ランタイム (/MT, /MTd).
# OFF は動的ランタイム (/MD, /MDd).
# Windows では CMakePresets.json の CMAKE_MSVC_RUNTIME_LIBRARY と
# VCPKG_TARGET_TRIPLET でランタイムを揃えるため、
# ここでは明示的に指定しない.
#set(Boost_USE_STATIC_RUNTIME    OFF)

# Find libraries

# Boost 1.70 以降は BoostConfig.cmake を提供する.
# このプロジェクトでは CMake 3.30 で導入された CMP0167 が NEW となるため、
# CONFIG を省略しても CMake 標準の FindBoost は使われない. 検索方式を明示するため CONFIG を指定する.
#
# 以前は指定したコンポーネントがリンク対象から外れることがあり、Boost を最後に検索していた.
# 他のライブラリが内部で Boost を再検索し、Boost_LIBRARIES を上書きした可能性がある.
#
# 再検索で Boost_LIBRARIES が変わってもリンク対象を維持できるように、
# Boost::log などのインポートターゲットを直接指定する.
# この場合、原則として Boost を最後に検索する必要はない.
#
# https://cmake.org/cmake/help/latest/policy/CMP0167.html
# find_package(Boost CONFIG REQUIRED COMPONENTS log log_setup)

# ---------------------------------------------------------------------------
# OpenCV
# ---------------------------------------------------------------------------

# find_package(OpenCV CONFIG REQUIRED COMPONENTS
#     core
#     imgproc
#     imgcodecs
# )

# Linux では自作共有ライブラリ同士の依存も解決できるよう、各 .so 自身の場所を検索する.
# CMake 4.5.2 の RUNTIME_DEPENDENCY_TARGETS で自動配置する .so には
# INSTALL_RPATH が反映されない場合があるため、リンク時に指定する.
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    set(is_shared "$<STREQUAL:$<TARGET_PROPERTY:TYPE>,SHARED_LIBRARY>")
    set(uses_install_rpath "$<BOOL:$<TARGET_PROPERTY:BUILD_WITH_INSTALL_RPATH>>")
    # 配布用 RPATH でリンクするターゲットには二重に追加しない.
    add_link_options("$<$<AND:${is_shared},$<NOT:${uses_install_rpath}>>:LINKER:-rpath,$ORIGIN>")
endif()

# 自作ライブラリを追加する場合は、アプリやテストから参照する前にここで定義する.
# アプリ専用の内部ライブラリは、別ディレクトリに分けてもこのアプリの版と変更履歴を使う.
# 内部ライブラリ側で parse_semver() や project() を再指定する必要はない.
# パスはこの CMakeLists.txt からの相対パス. 必要な例だけコメントを外す.
# 内部ライブラリのターゲット名は ${PROJECT_NAME}_機能名 とする.
#
# 実装ファイルを持つライブラリの例. core.cpp は上の APP_SOURCES には追加しない.
# add_library(${PROJECT_NAME}_core STATIC core/src/core.cpp)
# set_target_properties(${PROJECT_NAME}_core PROPERTIES FOLDER "${PROJECT_NAME}/Libraries")
# if(ENABLE_ASAN)
#     enable_address_sanitizer(${PROJECT_NAME}_core)
# endif()
# SHARED に変更すると Linux の RelWithDebInfo で .so の隣に .debug を生成する.
# STATIC のままなら何もしない. 別ディレクトリでは add_library と同じ場所で呼ぶ.
# SHARED の場合は .dll / .so の隣にビルド情報を記録する. STATIC では処理しない.
# Linux の Release 系では共有ライブラリの検索パスもここで設定する.
# configure_artifact(${PROJECT_NAME}_core)
#
# DLL にファイル情報を埋め込む場合は、上の呼び出しを次の例に置き換える.
# resource.rc.in を core/resource.rc.in にコピーし、DLL 専用に編集する.
# RESOURCE_TEMPLATE を省略するとリソースを生成しない. DESCRIPTION の既定値は DLL のターゲット名.
# configure_artifact(${PROJECT_NAME}_core
#     RESOURCE_TEMPLATE "core/resource.rc.in"
#     DESCRIPTION "Core Library"
# )
#
# target_include_directories(${PROJECT_NAME}_core PUBLIC core/include)
#
# ヘッダーオンリーライブラリの例. ヘッダーは utils/include に置く.
# add_library(${PROJECT_NAME}_utils INTERFACE)
# target_include_directories(${PROJECT_NAME}_utils INTERFACE utils/include)
#
# ライブラリが別のライブラリに依存する場合は、ここで target_link_libraries を指定する.
# ${PROJECT_NAME}_core の実装だけで使う依存先は PRIVATE、公開ヘッダーを使う側にも必要なら PUBLIC にする.
# ${PROJECT_NAME}_utils のように利用側だけで必要な依存先は INTERFACE にする.
# 例として、core.cpp だけで ${PROJECT_NAME}_utils を使う場合は次の行を有効にする.
# target_link_libraries(${PROJECT_NAME}_core PRIVATE ${PROJECT_NAME}_utils)
#
# 自作ライブラリが vcpkg のパッケージを使う場合の登録例. アプリ側での再登録は不要.
# target_link_libraries(${PROJECT_NAME}_core PRIVATE Boost::log)
# register_vcpkg_ports(${PROJECT_NAME}_core boost-log)
# find_package(Eigen3 CONFIG REQUIRED)
# target_link_libraries(${PROJECT_NAME}_utils INTERFACE Eigen3::Eigen)
# register_vcpkg_ports(${PROJECT_NAME}_utils eigen3)

# Build executable
add_executable(${TARGET_NAME})
target_sources(${TARGET_NAME}
    PRIVATE
        ${APP_SOURCES}
        ${TEMPLATE_FILES}
        ${GENERATED_FILES}
)
set_target_properties(${TARGET_NAME} PROPERTIES OUTPUT_NAME "${OUTPUT_NAME}")

# IDE 上のファイル分類. source_group() は USE_FOLDERS の設定に依存しない.
# 通常のファイルはディレクトリ構成に従い、生成元と生成物は別々に表示する.
source_group(TREE "${CMAKE_CURRENT_SOURCE_DIR}" FILES ${APP_SOURCES})
source_group("Templates" FILES ${TEMPLATE_FILES})
source_group("Generated" FILES ${GENERATED_FILES})

if(ENABLE_ASAN)
    enable_address_sanitizer(${TARGET_NAME})
endif()

# Include
# アプリから version.h を参照できるように、生成先を検索パスに追加する.
target_include_directories(${TARGET_NAME}
    PRIVATE
        "${GENERATED_DIR}"

        # 外部ライブラリのインクルードディレクトリは
        # 原則としてインポートターゲットから取得する.
        # 自動取得できない場合のみ手動で指定する.
        # ${OpenCV_INCLUDE_DIRS}
    # PUBLIC <foo> や INTERFACE <bar> といった指定も必要に応じて
)

# include_directories の設定は現在のディレクトリ内のターゲットと、
# その後に追加される子ディレクトリにも適用される.
# 意図しない依存関係を避けるため、原則として target_include_directories を使用する.
# include_directories("${CMAKE_CURRENT_SOURCE_DIR}/include")

# Link libraries
# 外部ライブラリは可能な限りインポートターゲットを使用する.
# インクルードディレクトリや依存ライブラリなどの設定も引き継がれる.
# vcpkg のライブラリの静的・動的リンク方式は
# CMakePresets.json の VCPKG_TARGET_TRIPLET で指定する.
# アプリが直接使う vcpkg のポートを登録する. 複数のポートをまとめて指定してもよい.
# register_vcpkg_ports(${TARGET_NAME} boost-log)
# register_vcpkg_ports(${TARGET_NAME} opencv4)
#
# vcpkg 以外で導入した外部ライブラリは、使用するターゲットに名前と任意のバージョンを登録する.
# VERSION を省略するとビルド情報では null になる. ライセンスの配置例は下の register_third_party_license を参照.
# register_third_party_library(${TARGET_NAME} example VERSION "1.2.3")
# register_third_party_library(${TARGET_NAME} another-library)
#
# アプリが直接使う自作ライブラリは下の PRIVATE に追加する.
# テストでも直接使う場合は tests/CMakeLists.txt にも追加する.
target_link_libraries(${TARGET_NAME}
    PRIVATE
        # ${PROJECT_NAME}_core
        # ${PROJECT_NAME}_utils

        # Boost::log
        # Boost::log_setup

        # opencv_core
        # opencv_imgproc
        # opencv_imgcodecs
)

# CMake の vcpkg ツールチェーン統合を使用するため無効化.
# set_target_properties(${TARGET_NAME} PROPERTIES VS_USER_PROPS ${VCPKG_ROOT}/scripts/buildsystems/msbuild/vcpkg.targets)

# Options
if(CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
  # Windows のプリセットでは CMAKE_MSVC_RUNTIME_LIBRARY と VCPKG_TARGET_TRIPLET を
  # CMakePresets.json で一緒に指定し、アプリと依存ライブラリのランタイムを揃える.

  # C++ 標準規格への準拠.
  # CMake 4.5.2 は C++26 で /std:c++latest を指定し、MSVC が暗黙的に /permissive- を有効にする.

  # C++ の例外処理.
  # Windows 向けの MSVC では CMake が既定で /EHsc を指定する.

  # プリプロセッサマクロの設定.
  # _DEBUG は MSVC のデバッグ用ランタイム (/MDd, /MTd) により定義される.
  # NDEBUG は CMake が Release, RelWithDebInfo, MinSizeRel で既定で定義する.
  # NDEBUG が定義されると標準の assert() は無効になる.

  # Disables inline expansion
  # Debug では CMake が既定で /Od /Ob0 を指定し、
  # 最適化とインライン展開を無効にする.

  # Enables run-time error checking.
  # Debug では CMake が既定で /RTC1 相当の実行時チェックを有効にする.
  # ASan と /RTC は併用できないため、enable_address_sanitizer() で対象ターゲットの /RTC を無効にする.
  # /RTCs: スタック領域の破壊などを検出する.
  # /RTCu: 未初期化変数の使用を検出する.
  # 最適化とは併用できないため、RelWithDebInfo と Release では有効にしない.

  # Generates complete debugging information.
  # Debug では CMake が既定で /Zi を指定し、デバッグ情報を PDB に出力する.

  # Creates fast code.
  # Generates intrinsic functions.
  # Favors fast code.
  # RelWithDebInfo では CMake が既定で /O2 を指定する.
  # /Oi と /Ot は /O2 に含まれる.

  # RelWithDebInfo でも Release と同じインライン展開を使用する.
  target_compile_options(${TARGET_NAME} PRIVATE
    $<$<CONFIG:RelWithDebInfo>:/Ob2>
  )

  # Generates complete debugging information.
  # RelWithDebInfo でも CMake の既定の /Zi を使用する.
  # MSVC は /Zi で /Zo も既定で有効にし、最適化後のローカル変数やインライン展開された関数の情報を補う.

  # Creates fast code.
  # Generates intrinsic functions.
  # Favors fast code.
  # Release では CMake が既定で /O2 /Ob2 を指定する.
  # /Oi と /Ot は /O2 に含まれる.
endif()

# Linux の RelWithDebInfo では実行ファイルと .debug を一緒に保管する.
# 下の install(TARGETS) では .debug を配布しない.
# 実行ファイルとデバッグ情報の確定後に、開発用の .build-info.json を生成する.
# テストには追加せず、インストールの対象にも含めない.
# このアプリ専用のテンプレートを指定する. 同じディレクトリの app.ico は任意.
configure_artifact(${TARGET_NAME} RESOURCE_TEMPLATE "resource.rc.in")

# テストオプションが有効な場合、テストを追加
if(BUILD_TESTING)
    add_subdirectory(tests)
endif()

# インストール
# Release プリセットでは install/${presetName}/ の下にアプリごとのディレクトリを作る.
# cmake --install に --component <プロジェクト名> を付けると、そのアプリだけを選択できる.
# --prefix で基点を変更できるように DESTINATION は相対パスで指定する.
set(APP_INSTALL_DIR "${PROJECT_NAME}")

# 同じビルドでリンクした SHARED ターゲットを依存先まで含めて配置する.
# vcpkg などのインポートターゲットは自動配置の対象外.
install(TARGETS ${TARGET_NAME}
    RUNTIME_DEPENDENCY_TARGETS
    RUNTIME DESTINATION "${APP_INSTALL_DIR}/bin" COMPONENT "${PROJECT_NAME}"
    LIBRARY DESTINATION "${APP_INSTALL_DIR}/lib" COMPONENT "${PROJECT_NAME}"
)

# 以下はアプリに必要な例だけコメントを外す. 同じ COMPONENT を指定して一緒に配置する.
# 内部の静的ライブラリやヘッダーオンリーライブラリはインストール不要.

# 上の ${PROJECT_NAME}_core を SHARED で作成し、リンクせず実行時に読み込む場合の手動配置例.
# Windows の DLL は実行ファイルと同じ bin に、Linux の共有ライブラリは lib に配置する.
# install(TARGETS ${PROJECT_NAME}_core
#     RUNTIME DESTINATION "${APP_INSTALL_DIR}/bin" COMPONENT "${PROJECT_NAME}"
#     LIBRARY DESTINATION "${APP_INSTALL_DIR}/lib" COMPONENT "${PROJECT_NAME}"
# )

# アプリ専用のリソースと初期設定ファイル.
# install(DIRECTORY resources/ DESTINATION "${APP_INSTALL_DIR}/resources" COMPONENT "${PROJECT_NAME}")
# install(FILES config/default.json DESTINATION "${APP_INSTALL_DIR}/config" COMPONENT "${PROJECT_NAME}")

# 利用者向けドキュメントとライセンス. パスはこの CMakeLists.txt からの相対パス.
# install(FILES docs/manual.pdf DESTINATION "${APP_INSTALL_DIR}/docs" COMPONENT "${PROJECT_NAME}")
# install(FILES LICENSE DESTINATION "${APP_INSTALL_DIR}/licenses" COMPONENT "${PROJECT_NAME}")

# 外部ライブラリのライセンスは licenses/third-party/<名前>/ に元のファイル名で配置する.
#
# vcpkg の share/<ポート名>/copyright の代わりに指定ファイルをすべて配置する例.
# register_vcpkg_license(example-library
#     "${CMAKE_CURRENT_SOURCE_DIR}/licenses/example-library/LICENSE"
#     "${CMAKE_CURRENT_SOURCE_DIR}/licenses/example-library/NOTICE"
# )
#
# vcpkg 以外の例. 内部ライブラリ側からも登録できる. 間接依存も必要に応じて個別に登録する.
# register_third_party_license(example
#     "${CMAKE_SOURCE_DIR}/external/example/LICENSE"
#     "${CMAKE_SOURCE_DIR}/external/example/NOTICE"
# )
#
# ファイルの有無と空ファイルを検査する. 各ライセンスの配布条件は個別に確認する.
# リンクした自作ライブラリの登録は自動収集する. リンクせず実行時に読み込むものはアプリ側で明示する.
# ファイルの登録を特定のターゲットに限定する例. TARGET を省略するとこのディレクトリ内で共通となる.
# register_third_party_license(example TARGET ${TARGET_NAME} "${CMAKE_SOURCE_DIR}/external/example/LICENSE")
# このアプリのすべての登録が済んだ後に呼ぶ.
install_third_party_licenses("${APP_INSTALL_DIR}")

# 配布を決めた外部共有ライブラリの例. DLL や .so の場所が定義されたインポートターゲットを指定する.
# Linux の Release で同梱する .so は、ビルド直後にも実行できるよう build/<presetName>/lib/ にも置く.
# 実行時に必要な名前 (SONAME) と一致するファイルを指定する. 必要な依存先だけ個別に追加する.
# get_target_property(use_install_rpath ${TARGET_NAME} BUILD_WITH_INSTALL_RPATH)
# if(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND use_install_rpath)
#     set(vendor_soname "libVendor.so.1")
#     configure_file("${CMAKE_SOURCE_DIR}/external/Vendor/lib/${vendor_soname}"
#         "${CMAKE_LIBRARY_OUTPUT_DIRECTORY}/${vendor_soname}" COPYONLY)
# endif()
# install(IMPORTED_RUNTIME_ARTIFACTS Vendor::Library
#     RUNTIME DESTINATION "${APP_INSTALL_DIR}/bin" COMPONENT "${PROJECT_NAME}"
#     LIBRARY DESTINATION "${APP_INSTALL_DIR}/lib" COMPONENT "${PROJECT_NAME}"
# )

# プロジェクト管理の外部ライブラリを検索するディレクトリ. 検査だけではコピーされない.
# vcpkg 以外の依存先は、実際に DLL や .so があるディレクトリを追加する.
set(APP_RUNTIME_DIRS
    # "${CMAKE_CURRENT_SOURCE_DIR}/vendor/bin"
)
if(VCPKG_INSTALLED_DIR AND VCPKG_TARGET_TRIPLET)
    set(triplet_dir "${VCPKG_INSTALLED_DIR}/${VCPKG_TARGET_TRIPLET}")
    if(WIN32)
        list(APPEND APP_RUNTIME_DIRS "${triplet_dir}/$<$<CONFIG:Debug>:debug/>bin")
    else()
        list(APPEND APP_RUNTIME_DIRS "${triplet_dir}/$<$<CONFIG:Debug>:debug/>lib")
    endif()
endif()

# ルートの CMakeLists.txt で、自作共有ライブラリの配置後にこのアプリを検査する.
set_target_properties(${TARGET_NAME} PROPERTIES
    APP_INSTALL_COMPONENT "${PROJECT_NAME}"
    APP_INSTALL_DIR "${APP_INSTALL_DIR}"
    APP_RUNTIME_DIRS "${APP_RUNTIME_DIRS}"
)
set_property(GLOBAL APPEND PROPERTY RUNTIME_INSPECTION_TARGETS "${TARGET_NAME}")
