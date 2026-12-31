# 各 C++ アプリと共通ライブラリの CMakeLists.txt で、ターゲットや子ディレクトリを追加する前に読み込む.
# 配下のライブラリやテストは設定を引き継ぐ. 同階層のプロジェクトでも読み込めるようにする.
include_guard(DIRECTORY)

# C++の標準規格の指定.
set(CMAKE_CXX_STANDARD 26)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# MSVC では C++ のソースと実行文字セットに UTF-8 を使用する.
# Windows リソースの入力文字コードは resource.rc.in で指定する.
add_compile_options("$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/utf-8>")

# アプリケーション、自作ライブラリ、テストに共通の警告設定
# 警告は既定でエラーとして扱う. 警告をまとめて調査するときは WARNINGS_AS_ERRORS=OFF を指定する.
option(WARNINGS_AS_ERRORS "Treat compiler warnings as errors" ON)
set(CMAKE_COMPILE_WARNING_AS_ERROR "${WARNINGS_AS_ERRORS}")

# インポートターゲットから取得したインクルードディレクトリを通常の検索パスとして扱い、
# 外部ヘッダーの警告も確認する. OFF にすると CMake 既定の扱いに戻る.
# INTERFACE_SYSTEM_INCLUDE_DIRECTORIES に明示されたパスは引き続きシステム扱いとなる.
# 外部ヘッダーの警告は内容を確認し、必要なものだけをソース側で抑制する.
# 対象の #include をコンパイラ別の診断設定 (push / pop) で囲み、自作コードに設定を持ち越さない.
option(CMAKE_NO_SYSTEM_FROM_IMPORTED
    "Treat imported include directories as regular include directories"
    ON
)

# 暗黙の型変換によるデータ欠損や符号の変化を検出する.
# MSVC では /W4 だけでは無効な C4365 (符号の異なる整数への変換) を /w44365 で有効にする.
# Clang では -Wconversion に -Wsign-conversion が含まれる.
add_compile_options(
    "$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/W4;/w44365>"
    "$<$<COMPILE_LANG_AND_ID:CXX,GNU,Clang,AppleClang>:-Wall;-Wextra;-Wpedantic;-Wconversion>"
    "$<$<COMPILE_LANG_AND_ID:CXX,GNU>:-Wsign-conversion>"
)

# MSVC ではアプリケーション、自作ライブラリ、テストのコンパイル時に /bigobj を指定し、
# オブジェクトファイルのセクション数の上限を拡張する.
# テンプレートの大量のインスタンス化などによるコンパイルエラー C1128 を予防する.
add_compile_options("$<$<COMPILE_LANG_AND_ID:CXX,MSVC>:/bigobj>")
