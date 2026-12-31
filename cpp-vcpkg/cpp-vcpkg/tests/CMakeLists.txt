# テストが直接使うパッケージは、アプリと共通でも必要なコンポーネントをここで指定する.
# 親の CMakeLists.txt が BUILD_TESTING=ON のときだけこのディレクトリを追加する.

# Boostを探す
# find_package(Boost CONFIG REQUIRED COMPONENTS unit_test_framework)

# このソフトウェアのテストを IDE 上でまとめる.
set(CMAKE_FOLDER "${PROJECT_NAME}/Tests")

# テスト実行ファイルを作成
# 他のソフトウェアと同じ機能名を使えるよう、親のプロジェクト名を先頭に付ける.
set(TEST_TARGET_NAME "${PROJECT_NAME}_feature1_test")
set(TEST_SOURCES
    feature1_test.cpp
)
add_executable(${TEST_TARGET_NAME})
target_sources(${TEST_TARGET_NAME} PRIVATE ${TEST_SOURCES})
source_group(TREE "${CMAKE_CURRENT_SOURCE_DIR}" FILES ${TEST_SOURCES})

if(ENABLE_ASAN)
    enable_address_sanitizer(${TEST_TARGET_NAME})
endif()

# テスト実行ファイルにライブラリをリンク
# 自作ライブラリは親の CMakeLists.txt で定義し、テストが直接使うものを PRIVATE に追加する.
# 下の呼び出しと必要なターゲット名の行だけコメントを外す.
# target_link_libraries(${TEST_TARGET_NAME}
#     PRIVATE
#         ${PROJECT_NAME}_core
#         ${PROJECT_NAME}_utils
#         Boost::unit_test_framework
#         # 他の必要なライブラリもここに追加
# )

# テストを登録
add_test(NAME "${PROJECT_NAME}.Feature1Test" COMMAND ${TEST_TARGET_NAME})
