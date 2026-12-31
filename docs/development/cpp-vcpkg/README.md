# cpp-vcpkg 開発ガイド

新規プロジェクトは [Installation](#installation) から、作成済みのプロジェクトをクローンした場合は [Initialize](#initialize) から始めます。

[Requirements](#requirements) · [Installation](#installation) · [Initialize](#initialize) · [Project Structure](#project-structure) · [Build](#build) · [Test](#test) · [Dependencies](#dependencies) · [Distribution](#distribution) · [VS Code](#vs-code) · [Design Decisions](#design-decisions)

## Requirements

| 項目 | Windows | Linux |
|---|---|---|
| アーキテクチャ | x64 | x64 |
| 言語 | C++26 | C++26 |
| コンパイラ | MSVC 19.52.37029 以上 | GCC 14 以上（`g++`） |
| ビルド環境 | Visual Studio 2026 | Ninja |
| CMake | 4.5.2 以上 | 4.5.2 以上 |
| バージョン管理 | Git | Git |
| パッケージ管理 | vcpkg | vcpkg |

コンパイラの下限は CMake 4.5.2 で C++26 を指定できるバージョンです。利用する言語機能の対応状況は個別に確認してください。

- Windows では「C++ によるデスクトップ開発」をインストールします。
- Linux では `curl`、`zip`、`unzip`、`tar` が必要です。Release ビルドではデバッグ情報を分離するため、`objcopy` または `llvm-objcopy` も必要です。
- vcpkg は初期化スクリプトで取得します。

### Optional

| ツール | 用途 |
|---|---|
| Visual Studio Code | 編集・ビルド・デバッグ |
| GDB | Linux でのデバッグ |
| AddressSanitizer（ASan） | メモリアクセスのエラー検出 |
| `readelf` または `llvm-readelf` | Linux のランタイム情報の記録と配布時の検索パス検査 |

## Installation

<!--
この章はテンプレートから新規プロジェクトを作成する際の手順です。
プロジェクト作成後は必要に応じて削除するか、対象リポジトリの取得手順に書き換えてください。
-->

Git または ZIP でテンプレートを取得します。

### Git

```sh
git clone -b cpp-vcpkg https://github.com/LiuToki/project-templates.git
```

### ZIP

[ZIP をダウンロード](https://github.com/LiuToki/project-templates/archive/refs/heads/cpp-vcpkg.zip)して展開します。コマンドで取得する場合は以下を実行します。

```sh
wget https://github.com/LiuToki/project-templates/archive/refs/heads/cpp-vcpkg.zip
unzip cpp-vcpkg.zip
```

### Copy

取得したテンプレートの中身を新規プロジェクトのルートにコピーします。
`.editorconfig`、`.gitignore`、`.vscode/` などの隠しファイル・ディレクトリも含めてください。

以下はコピー対象から除外します。

- `.git/`
- `.vs/`
- `build/`
- `install/`
- `dist/`
- `external/vcpkg/`
- `CMakeUserPresets.json`

## Initialize

以降のコマンドはプロジェクトのルートで実行します。新規作成時はコピー先で実行してください。

```sh
cmake -P scripts/Initialize.cmake
git status
```

- **新規作成時** — 必要に応じて Git を初期化し、vcpkg の既定ブランチの最新コミットを `external/vcpkg/` にサブモジュールとして登録します。`vcpkg.json` に `builtin-baseline` がない場合だけ、取得したコミットを設定します。
- **既存プロジェクト** — 登録済みのコミットを復元します。最新版への更新は行いません。手元の vcpkg が別のコミットを参照している場合は処理を停止します。

どちらの場合も [テレメトリー](https://learn.microsoft.com/en-us/vcpkg/about/privacy)を無効にして vcpkg をセットアップします。失敗した場合は原因を解消して同じコマンドを再実行してください。
`external/vcpkg` が新規追加としてステージされている間は、未設定の `builtin-baseline` を登録済みのコミットで補います。登録をコミットした後は、再実行しても `vcpkg.json` を変更しません。

新規登録時は `.gitmodules` とサブモジュールの参照がステージされます。[名称変更](#rename)と変更内容の確認を済ませ、`vcpkg.json` を含むプロジェクトのファイルを初回コミットに含めてください。

## Project Structure

ソフトウェアごとにプロジェクトルート直下にディレクトリを置きます。

```text
Project/
├── .vscode/           # VS Code 設定
├── build/             # ビルド成果物
├── cmake/             # 共通 CMake モジュール
├── cpp-vcpkg/         # ソフトウェア
│   ├── CHANGELOG.md   # ソフトウェアの変更履歴
│   └── tests/         # テスト
├── dist/              # 製品全体の最終配布物
├── docs/
│   └── development/   # ソフトウェア別の開発資料
├── external/          # 外部ライブラリ
│   └── vcpkg/         # vcpkg 本体
├── install/           # ソフトウェア別の配布用ファイル
├── scripts/           # 開発支援スクリプト
├── CMakeLists.txt     # 製品全体のビルド設定
├── CMakePresets.json  # ビルドプリセット
├── vcpkg.json         # 依存ライブラリ
├── VERSION            # 製品バージョン
├── CHANGELOG.md       # 製品の変更履歴と構成バージョン
└── README.md          # 製品の説明
```

`build/`、`install/`、`dist/` は Git の管理対象外です。

### Rename

<!-- テンプレートから派生した後は、実際のソフトウェア名と構成に合わせて更新してください。 -->

製品とソフトウェアの名前・バージョンは個別に設定できます。

| 対象 | 新規作成時の変更箇所 |
|---|---|
| `CMakeLists.txt` | `project()` の製品名、`add_subdirectory()` の参照先、製品共通の `PRODUCT_COMPANY_NAME`（会社名・組織名）と `PRODUCT_COPYRIGHT`（著作権表記） |
| `VERSION` | 製品バージョン |
| `cpp-vcpkg/` | ディレクトリ名をソフトウェア名に変更 |
| `cpp-vcpkg/CMakeLists.txt` | `project()` のソフトウェア名と `DESCRIPTION`（Windows のファイルの説明。省略時はソフトウェア名）、`parse_semver()` のバージョン。ビルドターゲット名をソフトウェア名と別に指定する場合は `TARGET_NAME`、実行ファイル名をターゲット名と別に指定する場合は `OUTPUT_NAME` を変更します。 |
| `.vscode/launch.json` | 各 `program` の実行ファイル名（テストを含む） |
| `docs/development/cpp-vcpkg/` | ディレクトリ名と本書のタイトル・参照先 |
| `CHANGELOG.md`、`cpp-vcpkg/CHANGELOG.md` | 製品名・ソフトウェア名と個別の変更履歴へのリンク先 |
| `README.md` | 製品の説明、各プレースホルダーの置換、開発ガイドへのリンク先 |

C++ ソース、CMake ファイル、リソースは UTF-8（BOM なし）で保存します。
Windows の実行ファイルのプロパティは日本語が既定です。英語（米国）に切り替える場合は、`cpp-vcpkg/resource.rc.in` のコメントに従って `LANGUAGE`、`Translation`、`BLOCK` の3か所を変更します。

### Version Format

製品の `VERSION` と各ソフトウェアの `parse_semver()` には、[Semantic Versioning](https://semver.org/spec/v2.0.0.html) に従ってバージョンを指定します。

| 指定例 | 用途 | Windows の数値版 |
|---|---|---|
| `1.2.3` | 通常リリース | `1.2.3.0` |
| `1.2.3-alpha.1` | プレリリース | `1.2.3.0` |
| `1.2.3+build.42` | ビルド番号付き | `1.2.3.42` |
| `1.2.3-rc.1+build.42` | ビルド番号付きのプレリリース | `1.2.3.42` |

Windows の製品バージョンとファイルバージョンの文字列には、指定した表記をそのまま使います。数値版の第4要素には、`+build.N` または `+build.N.xxx` の整数 `N` を使い、それ以外は `0` とします。先頭3要素のいずれかが 65535 を超えるとエラーになり、`N` が 65535 を超えると警告を出して第4要素を `0` にします。

### Windows Resources

Windows の実行ファイルと自作 DLL のファイルプロパティは、ターゲットごとに専用の `resource.rc.in` で管理します。

- 製品バージョンはルートの `VERSION` から取得します。
- ファイルバージョンは各ソフトウェアの `CMakeLists.txt` から取得します。
- 会社名・著作権表記はルートの `CMakeLists.txt` で指定します。

#### Application Icon

`cpp-vcpkg/` 直下に `app.ico` を配置すると、ビルド時に実行ファイルへ埋め込まれます。

- アイコンの配置は任意です。
- 追加・差し替え・削除は次回ビルド時に反映されます。
- アイコンファイルを個別に配布する必要はありません。

## Build

使用する OS と構成に合うコマンドを **1つ** 実行します。`--workflow` で構成とビルドを続けて行います。

### Windows

```sh
# Debug
cmake --workflow --preset build-windows-x64-debug

# Release
cmake --workflow --preset build-windows-x64-release
```

### Linux

```sh
# Debug
cmake --workflow --preset build-linux-x64-debug

# Release
cmake --workflow --preset build-linux-x64-release
```

### Build Configuration

| 項目 | Debug | Release |
|---|---|---|
| CMake 構成 | Debug | RelWithDebInfo |
| 最適化 | 無効 | 有効 |
| デバッグ情報 | あり | あり |
| vcpkg のリンク方式 | 動的 | 静的 |

ビルドの詳細ログを表示する場合は、上記のプリセット名の末尾に `-verbose` を付けます。

#### Compiler Warnings

コンパイラの警告は既定でエラーとして扱います。外部ヘッダーの警告は内容を確認し、必要な警告だけを対象の `#include` の前後で抑制します。コンパイラに応じた `push` と `pop` で設定を元に戻します。

警告をまとめて調べる場合は、対象の構成プリセットで `WARNINGS_AS_ERRORS` を一時的に `OFF` にします。設定はビルド先に保存されるため、調査後は同じプリセットで `ON` に戻します。以下は Windows の Debug の例です。Linux では `windows-x64-debug` を `linux-x64-debug` に置き換えます。

```sh
# 警告のままビルドする
cmake --preset windows-x64-debug -DWARNINGS_AS_ERRORS=OFF
cmake --build --preset windows-x64-debug

# 調査後に警告のエラー化を戻す
cmake --preset windows-x64-debug -DWARNINGS_AS_ERRORS=ON
cmake --build --preset windows-x64-debug
```

### Output

出力先は構成プリセット名で決まり、通常版と詳細ログ版で共通です。
例えば `build-windows-x64-debug` の実行ファイルは `build/windows-x64-debug/bin/` に生成されます。

```text
build/<presetName>/
├── bin/    # 実行ファイル・Windows の DLL
└── lib/    # 静的ライブラリ・Linux の共有ライブラリなど
```

### Build Information

実行ファイルと配布する自作共有ライブラリをリンクすると、同じ場所に `<出力名>.build-info.json` が生成されます。
製品とソフトウェアの版、成果物とデバッグ情報の SHA-256、ビルド環境、Git の状態、vcpkg と外部ライブラリの情報を記録します。
再リンクしないビルドでは更新しません。テスト実行ファイルと配布物には含めません。

`schema_version` が `2` の場合、`product` は製品全体、`software` はアプリまたは共通ライブラリ、`artifact` は個々の実行ファイルや共有ライブラリを表します。旧形式（`1`）を読む場合は、`software` に相当する情報を `application` から取得します。

自作共有ライブラリを追加するときは、`add_library()` と同じディレクトリで `configure_artifact(<ターゲット名>)` を1回呼びます。検索パスの設定、デバッグ情報の分離、ビルド情報の生成をまとめて行います。
静的・ヘッダーオンリーの依存情報はリンク先に含まれます。

#### ランタイム情報

`runtime` は成果物ごとに記録します。製品全体の動作要件を決めるときは、同梱する共有ライブラリも個別に確認してください。

- Windows では `runtime.msvc` に、ターゲットのリンク方式（`linkage`）とデバッグ用ランタイムの使用有無（`debug`）を記録します。設定を特定できない場合は `runtime` が `null` になります。
- Linux では `runtime.required_symbol_versions` に、成果物自身が要求する `GLIBC`、`GLIBCXX`、`CXXABI`、`GCC` の各系列の最大バージョンを記録します。該当する要求がない場合は `{}`、`readelf` で取得できない場合は警告を出して `null` とします。

#### ビルド情報の再生成

`.build-info.json` だけを削除した場合は、対象のビルドプリセットに `--clean-first` を付けて再ビルドします。以下は Release の例です。

> 既存の成果物はビルド前に削除されます。元のバイナリやデバッグ情報が必要な場合は、先に `build/<presetName>/` を別の場所にコピーしてください。新しい JSON には再ビルド時点の情報が記録されます。

```sh
# Windows
cmake --build --preset windows-x64-release --clean-first

# Linux
cmake --build --preset linux-x64-release --clean-first
```

#### コンパイラ更新時の手順

`--version` と `.build-info.json` の `build.compiler` は、CMake が構成時に検出したコンパイラ名とバージョンを使います。
コンパイラやツールセットを更新したら、使用するプリセットごとに `--fresh` で再検出し、`--clean-first` で再ビルドします。以下は Release の例です。

> 以前の成果物が必要な場合は、実行前に対象の `build/<presetName>/` を別の場所に保存してください。

```sh
# Windows
cmake --fresh --preset windows-x64-release
cmake --build --preset windows-x64-release --clean-first

# Linux
cmake --fresh --preset linux-x64-release
cmake --build --preset linux-x64-release --clean-first
```

更新後は、実行ファイルの `--version` で `Compiler` が意図したバージョンになっていることを確認します。

### Presets

利用可能なプリセットを確認します。

```sh
cmake --list-presets=all
```

構成とビルドを個別に実行する場合の例です。

```sh
cmake --preset windows-x64-debug
cmake --build --preset windows-x64-debug
```

## Test

### Build and Test

初回やソース変更後は、構成・ビルド・テストを一括実行します。

```sh
# Windows
cmake --workflow --preset verify-windows-x64

# Linux
cmake --workflow --preset verify-linux-x64
```

### AddressSanitizer

ASan を有効にして、テスト実行中のメモリアクセスを検査します。

```sh
# Windows
cmake --workflow --preset verify-windows-x64-asan

# Linux
cmake --workflow --preset verify-linux-x64-asan
```

### Build Only

アプリとテストをビルドします。テストの実行は省略します。

```sh
# Windows
cmake --workflow --preset build-windows-x64-debug-test

# Linux
cmake --workflow --preset build-linux-x64-debug-test
```

ASan 用のビルドには、末尾に `-asan` が付いたプリセットを使います。

### Test Only

ビルド済みのテストを再実行します。ソースの変更を反映するには、先にビルドが必要です。

```sh
# Windows
ctest --preset test-windows-x64

# Linux
ctest --preset test-linux-x64
```

ASan 用の成果物を実行する場合は、末尾に `-asan` が付いたプリセットを使います。

### Preset Variants

`-asan` と `-verbose` はプリセット名の一部です。両方を使う場合は `-asan-verbose` の順で指定します。

| Windows の例 | ASan | 詳細ログ |
|---|---|---|
| `verify-windows-x64` | 無効 | 無効 |
| `verify-windows-x64-asan` | 有効 | 無効 |
| `verify-windows-x64-verbose` | 無効 | 有効 |
| `verify-windows-x64-asan-verbose` | 有効 | 有効 |

Linux では `windows` を `linux` に置き換えます。`test-*` も同じ4種類です。

テストを実行せずにビルドの詳細ログを確認する場合は、構成とビルドを分けて実行します。`build-*-debug-test` と `build-*-debug-test-asan` のワークフローには詳細ログ版がないため、ビルドプリセットにだけ `-verbose` を付けます。

```sh
cmake --preset windows-x64-debug-test
cmake --build --preset windows-x64-debug-test-verbose
```

ASan を使う場合は、構成に `windows-x64-debug-test-asan`、ビルドに `windows-x64-debug-test-asan-verbose` を指定します。

テストが 0 件の場合はエラーになります。最初の失敗で停止し、失敗したテストの出力を表示します。
テストの追加方法は `cpp-vcpkg/tests/CMakeLists.txt` を参照してください。

## Dependencies

### Add Libraries

1. ルートの `vcpkg.json` の `dependencies` に依存ライブラリを追加します。テスト専用の場合は `features.tests.dependencies` に追加します。
2. 使用するアプリ・自作ライブラリ・テストの `CMakeLists.txt` に `find_package()` と `target_link_libraries()` を記述します。
3. `add_executable()` または `add_library()` の後で、直接使うポートを `register_vcpkg_ports(<ターゲット名> <ポート名>...)` に登録します。静的・ヘッダーオンリーも対象です。テスト専用の依存先は除きます。
4. 対象の [Build](#build) または [Test](#test) のワークフローを実行して再構成します。

#### Example

[fmt](https://github.com/fmtlib/fmt) を追加する例です。`vcpkg.json` の既存の `dependencies` に `"fmt"` を加えます。以下は該当部分の抜粋です。

```json
"dependencies": ["fmt"]
```

`cpp-vcpkg/CMakeLists.txt` のライブラリ検索箇所でパッケージを検索します。

```cmake
find_package(fmt CONFIG REQUIRED)
```

アプリのターゲット作成後にポートを登録し、既存の `target_link_libraries()` の `PRIVATE` に `fmt::fmt` を追加します。

```cmake
register_vcpkg_ports(${TARGET_NAME} fmt)
target_link_libraries(${TARGET_NAME}
    PRIVATE
        fmt::fmt
)
```

自作ライブラリだけが使うポートはそのライブラリに登録します。アプリ側での再登録は不要です。インストール時にアプリごとのリンク関係をたどり、共通ライブラリや共有ライブラリの内部で使う依存先のライセンスも収集します。リンクせずに実行時に読み込むライブラリの依存先は、配布するアプリ側で明示的に登録します。

#### Libraries Outside vcpkg

vcpkg 以外で導入した外部ライブラリは、直接使うアプリまたは自作ライブラリのターゲット作成後に名前を登録します。ビルド情報のバージョンは `VERSION` を省略すると `null` になります。

```cmake
register_third_party_library(${TARGET_NAME} example VERSION "1.2.3")
register_third_party_library(${TARGET_NAME} another-library)
```

配布するライセンスファイルは `register_third_party_license()` で別途指定します。OS 標準ライブラリ、C++ ランタイム、テスト専用の依存先は登録しません。

### Internal Libraries

ルート直下に C++ アプリや共通ライブラリを追加する場合は、各 `CMakeLists.txt` でターゲットや子ディレクトリを追加する前に共通設定を読み込みます。

```cmake
include("${CMAKE_SOURCE_DIR}/cmake/CppSettings.cmake")
```

配下のライブラリやテストは C++ の標準規格や警告設定を引き継ぎます。ヘッダーオンリーライブラリは、そのヘッダーを読み込むターゲットの設定でコンパイルされます。

アプリケーション専用の自作ライブラリは、各ソフトウェアの `CMakeLists.txt` で定義します。

| 種類 | CMake の指定 | ビルド情報 |
|---|---|---|
| 静的ライブラリ | `STATIC` | リンク先に含める |
| 共有ライブラリ | `SHARED` | 個別に生成 |
| ヘッダーオンリー | `INTERFACE` | リンク先に含める |

各ライブラリの追加例は `cpp-vcpkg/CMakeLists.txt` のコメントを参照してください。

#### 共通ライブラリのバージョン

ルート直下の共通ライブラリは、アプリと同じく独自のバージョンと `CHANGELOG.md` を持ちます。ルートで利用側のアプリより先に `add_subdirectory(common)` を呼び、例えば `common/CMakeLists.txt` に次のように記述します。

```cmake
parse_semver("0.3.0" SOFTWARE_VERSION)
project(common VERSION "${SOFTWARE_VERSION_CORE}" LANGUAGES CXX)
include("${CMAKE_SOURCE_DIR}/cmake/CppSettings.cmake")

add_library(${PROJECT_NAME} SHARED src/common.cpp)
configure_artifact(${PROJECT_NAME} RESOURCE_TEMPLATE "resource.rc.in")
```

この例では共通ライブラリの版が `.build-info.json` の `software.version` と DLL のファイルバージョンに入ります。DLL 専用の `resource.rc.in` を用意しない場合は `RESOURCE_TEMPLATE "resource.rc.in"` を省略します。

アプリ専用の内部ライブラリは、別ディレクトリに分けても所属アプリの版と変更履歴を使います。内部ライブラリ側で `parse_semver()` や `project()` を指定する必要はありません。

#### 共通ライブラリのライセンス

共通ライブラリはルートの `prepare_license_dependencies()` より前に `add_subdirectory()` で追加します。各アプリは通常どおり `target_link_libraries()` でリンクします。

`register_third_party_license()` と `register_vcpkg_license()` は、既定では同じディレクトリで定義したターゲットに共通の指定です。特定のライブラリだけに適用する場合は、ライブラリを定義した後に `TARGET` で指定します。

```cmake
register_third_party_license(example TARGET ${PROJECT_NAME}_core
    "${CMAKE_SOURCE_DIR}/external/example/LICENSE"
)
```

#### Windows DLL Resources

自作 DLL にファイルプロパティを埋め込む場合は、`resource.rc.in` を DLL 専用に複製し、以下のように指定します。

```cmake
configure_artifact(${PROJECT_NAME}_core
    RESOURCE_TEMPLATE "core/resource.rc.in"
    DESCRIPTION "Core Library"
)
```

- `RESOURCE_TEMPLATE` は呼び出し元の `CMakeLists.txt` からの相対パスまたは絶対パスで指定します。
- `RESOURCE_TEMPLATE` を省略するとリソースを生成しません。
- `DESCRIPTION` を省略するとターゲット名を使用します。

### Version Management

vcpkg で導入する依存ライブラリのバージョンは `vcpkg.json` で管理します。変更後は対象のプリセットで再構成してください。

| 項目 | 用途 |
|---|---|
| `builtin-baseline` | vcpkg 本体の更新とは独立して管理する、依存ライブラリ全体のバージョン基準 |
| `version>=` | 個別ライブラリの最低バージョン |
| `overrides` | 個別ライブラリのバージョン固定 |

詳細は [vcpkg のバージョン管理](https://learn.microsoft.com/en-us/vcpkg/users/versioning)を参照してください。

### Update vcpkg

vcpkg 本体やポート定義を更新するときだけ実行します。

```sh
cmake -P scripts/UpdateVcpkg.cmake
git diff --submodule=log -- external/vcpkg
```

手元の vcpkg が登録済みのコミットと異なる場合や、追跡ファイルに変更がある場合は更新前に停止します。
更新時もテレメトリーを無効にします。`vcpkg.json` の編集、ステージ、コミットは行いません。

再構成・ビルド・テストの結果を確認し、更新を採用する場合は以下で参照をステージしてからコミットします。

```sh
git add external/vcpkg
```

### Restore vcpkg

ステージ前に元の版へ戻す場合は以下を実行し、CMake を再構成します。コミット切り替え後にセットアップが失敗した場合も同じ手順で復元できます。

```sh
git submodule update --checkout -- external/vcpkg
cmake -P scripts/Initialize.cmake
```

### Troubleshooting

#### Linux の Debug ビルドで間接依存の共有ライブラリが見つからない

アプリのリンク時に `libfmtd.so.12, needed by libcommon.so, not found` と表示された場合、リンカーが `libcommon.so` の依存先を見つけられていません。次の例では、`NEEDED` にあるファイル名と、vcpkg が導入したファイル名を照合します。

```sh
build_dir=build/linux-x64-debug
readelf -d "$build_dir/lib/libcommon.so" | grep -E 'NEEDED|RPATH|RUNPATH'
ls -l "$build_dir"/vcpkg_installed/x64-linux-dynamic/debug/lib/libfmtd.so*
```

ファイルが存在しても GNU ld が見つけられない場合は、対象アプリの `CMakeLists.txt` で `add_executable()` の後に次の設定を追加します。`fmt::fmt` が共通ライブラリ側でしか参照できない場合に備え、アプリ側でも必要に応じて検索します。

```cmake
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    if(NOT TARGET fmt::fmt)
        find_package(fmt CONFIG REQUIRED)
    endif()
    target_link_options(${TARGET_NAME} PRIVATE
        "$<$<CONFIG:Debug>:LINKER:-rpath-link,$<TARGET_FILE_DIR:fmt::fmt>>"
    )
endif()
```

`cmake --workflow --preset build-linux-x64-debug-verbose` で再ビルドし、アプリのリンク時に fmt のディレクトリが指定されることを確認します。[GNU ld の `-rpath-link`](https://sourceware.org/binutils/docs/ld/Options.html) はリンク時だけ有効です。起動時のエラーは [Linux の共有ライブラリ検索パス](#linux-の共有ライブラリ検索パス) を確認してください。

## Distribution

### Build and Install

対象 OS の Release ビルドを実行してから、配布用ファイルを配置します。

```sh
# Windows
cmake --workflow --preset build-windows-x64-release
cmake --install build/windows-x64-release --config RelWithDebInfo

# Linux
cmake --workflow --preset build-linux-x64-release
cmake --install build/linux-x64-release
```

特定のソフトウェアだけを配置する場合は `cmake --install` に `--component <プロジェクト名>` を追加します。

### Output

| ディレクトリ | 用途 |
|---|---|
| `build/` | デバッグ情報を含むビルド成果物 |
| `install/` | ソフトウェアごとの配布用ファイル |
| `dist/` | 製品全体の最終配布物。製品ごとに別途配置 |

各ソフトウェアの `CMakeLists.txt` で指定したファイルを配置します。以下はリソースなどを追加した場合の例です。

```text
install/<presetName>/<projectName>/
├── bin/
├── lib/
├── resources/
├── config/
├── docs/
└── licenses/
    └── third-party/
```

> `cmake --install` は以前配置した不要なファイルを自動削除しません。配布前に配置先の内容を確認してください。

### Runtime Dependencies

インストール時の依存関係検査では、ライブラリが見つかってもシンボルバージョンの互換性までは確認できません。配布前に各成果物の [ランタイム情報](#ランタイム情報)（`.build-info.json` の `runtime`）を確認し、配布対象の環境でアプリを起動してください。

- 配布する外部共有ライブラリは明示的に登録します。インストール時の依存関係の検査では自動コピーされません。
- Linux の Release プリセットでは、ビルド時から配布用の検索パスを使います。外部の `.so` を同梱する場合は、実行時に必要な名前でビルド先とインストール先の `lib/` に配置します。設定例は `cpp-vcpkg/CMakeLists.txt` を参照してください。
- 外部ライブラリのライセンスは `licenses/third-party/` に配置します。
- OS 標準ライブラリや C++ ランタイムは、必要に応じて利用者側で準備します。
- Windows のデバッグ用ランタイムは、Debug では `Environment (Debug)` として表示します。Release 系の構成（`RelWithDebInfo` を含む）で検出すると警告します。配布前に依存元のビルド構成を確認してください。
- ASan の共有ランタイムを検出すると、`ENABLE_ASAN=ON` では `Environment (ASan)` と表示し、`OFF` では意図しない依存として警告します。Release 系で ASan が有効な場合は、静的リンクでも配布前に無効化するよう警告します。
- MSVC では ASan の DLL をビルド先にコピーします。インストール先には自動で配置しないため、そこで実行する場合は DLL を参照できるように `PATH` を設定してください。

#### Linux のランタイム要件

**開発環境で要求バージョンを確認します。** Release ビルド後、`build/linux-x64-release/` の `bin/` と `lib/` で、配布する実行ファイルと自作共有ライブラリの `.build-info.json` を開きます。`runtime.required_symbol_versions` は各ファイルが直接要求するシンボルバージョン（ライブラリの機能を識別する版）の系列別の最大値です。`null` の場合は取得できていません。

同梱する外部共有ライブラリも確認します。次の例では、配布するファイルに合わせてパスを変更し、[GNU readelf](https://sourceware.org/binutils/docs/binutils/readelf.html) の `Version needs section` で依存先（`File`）と要求する版（`Name`）を確認します。

```sh
LC_ALL=C readelf --version-info --wide install/linux-x64-release/cpp-vcpkg/lib/libVendor.so.1 |
    sed -n '/^Version needs section/,$p'
```

**配布先で実際に使われるランタイムを確認します。** 信頼できる自作の配布物に限り、アプリの配布ディレクトリで [`ldd -v`](https://man7.org/linux/man-pages/man1/ldd.1.html) を実行します。`not found` の有無と、各要求を満たすライブラリのパスを確認します。

```sh
LC_ALL=C ldd -v ./bin/cpp-vcpkg
```

例えば `GLIBCXX_3.4.32` が見つからない場合は、上で表示された `libstdc++.so.6` のパスを使い、提供する版の一覧に `GLIBCXX_3.4.32` があるか確認します。

```sh
LC_ALL=C readelf --version-info --wide /lib/x86_64-linux-gnu/libstdc++.so.6 |
    sed -n '/^Version definition section/,/^Version needs section/p' |
    grep -F 'Name: GLIBCXX_'
```

要求を満たさない場合は、配布先のパッケージ管理ツールで対応するランタイムを導入するか、対象環境に合わせてアプリと依存ライブラリを再ビルドします。配布前に、サポートする最も古い Linux 環境で開発用の検索パスに頼らずにアプリを起動し、外部ライブラリを使う機能もテストしてください。

#### Linux の共有ライブラリ検索パス

Release 系（`Release`、`RelWithDebInfo`、`MinSizeRel`）のインストール時に、配置先の実行ファイルと `lib/` の共有ライブラリ（外部ライブラリを含む）の `RPATH` と `RUNPATH` を検査します。

- `$ORIGIN` は、その実行ファイルまたは共有ライブラリがあるディレクトリを表します。標準の設定は実行ファイルが `$ORIGIN/../lib`、共有ライブラリが `$ORIGIN` です。検索パスの指定がない場合も許容します。
- 絶対パス、作業ディレクトリ基準の相対パス、空の要素がある場合はファイル名と検索パスを警告します。検査できない場合も警告します。検索パスの検査ではインストールを止めず、ファイルを書き換えません。

コンパイラや外部ライブラリの設定によって開発環境固有のパスが残ることがあります。警告が出たら `readelf -d <対象ファイル>` で確認し、必要に応じてリンク設定やビルド環境を見直してください。再ビルド後は空の配置先にインストールし、開発環境のライブラリに依存せず起動できるか確認します。

### Debug Information

Windows の `.pdb` と Linux の `.debug` は配布対象から外し、開発側で対応するビルド成果物と一緒に保管します。

## VS Code

プロジェクトのルートディレクトリを VS Code で開きます。

### Recommended Extensions

| 拡張機能 | 用途 |
|---|---|
| [C/C++](https://marketplace.visualstudio.com/items?itemName=ms-vscode.cpptools) | コード補完・デバッグ |
| [CMake Tools](https://marketplace.visualstudio.com/items?itemName=ms-vscode.cmake-tools) | CMake 連携 |

### Tasks

「ターミナル」→「タスクの実行」から選択します。Windows と Linux でタスク名は共通です。

| タスク名 | 処理 |
|---|---|
| `vcpkg-initialize` | 開発環境の初期化・復元 |
| `vcpkg-update` | vcpkg 本体の更新 |
| `build-x64-debug` | Debug ビルド（既定のビルド） |
| `build-x64-release` | Release ビルド |
| `build-x64-debug-test` | テストを含む Debug ビルド |
| `build-x64-debug-test-asan` | ASan を有効にしてアプリとテストをビルド |
| `verify-x64` | 構成・ビルド・テスト（既定のテスト） |
| `verify-x64-asan` | ASan を有効にして構成・ビルド・テスト |
| `test-x64` | ビルド済みのテストを実行 |
| `test-x64-asan` | ASan 構成のビルド済みテストを実行 |
| `install-x64-release` | Release ビルド後に配布用ファイルを配置 |

詳細ログが必要な場合は、対応するタスク名の末尾に `-verbose` が付いたものを選択します。

### Debugging

「実行とデバッグ」で対象 OS の構成を選び、`F5` で開始します。起動前に対応するビルドが自動実行されます。

| 構成 | デバッグ対象 |
|---|---|
| Debug | アプリ |
| Debug (ASan) | ASan を有効にしたアプリ |
| Release | 最適化されたアプリ（RelWithDebInfo） |
| Test | テスト実行ファイル |
| Test (ASan) | ASan を有効にしたテスト実行ファイル |

Linux の GDB によるデバッグ中はリーク検査を無効にしています。テストでリークを検査するには `verify-x64-asan` を使用してください。

## Design Decisions

### Project Structure

アプリや自作ライブラリを個別に追加・変更できるよう、ソフトウェアごとにルート直下のディレクトリを使います。
別の言語を使うソフトウェアも同じ階層に追加でき、開発手順は `docs/development/` 以下でソフトウェアごとに管理できます。

### CMake Presets

コマンドラインと IDE で同じビルド条件を使えるよう、OS・コンパイラ・vcpkg の設定を `CMakePresets.json` にまとめています。
プリセットを使わない場合は、呼び出し側でツールチェーンなどの環境を指定します。

### Dependency Management

新規作成時に vcpkg の最新コミットを取得し、Git サブモジュールで固定します。既存プロジェクトでは同じ版を復元できます。
依存ライブラリのバージョン指定は `vcpkg.json` に分け、vcpkg 本体の更新とは別に見直せるようにしています。

### Build Configuration

Debug では開発中のライブラリの差し替えを容易にするため、vcpkg の動的リンク構成を使います。
Release では配布する共有ライブラリを減らすため、静的リンク構成を使います。OS や C++ ランタイムへの動的依存は残る場合があります。

### Debug Information

最適化した状態でのみ起きる不具合も後から調査できるよう、Release には `RelWithDebInfo` を使います。
実行ファイルと対応するデバッグ情報を `build/` に残し、`install/` には配布に必要なファイルだけを配置します。

### Version Management

一部のソフトウェアだけを更新した場合でも製品の構成を追跡できるよう、製品の版は `VERSION`、各アプリとルート直下の共通ライブラリの版はそれぞれの `CMakeLists.txt` で管理します。
[製品の変更履歴](../../../CHANGELOG.md) にはリリース時の構成を、[ソフトウェアの変更履歴](../../../cpp-vcpkg/CHANGELOG.md) には個別の変更を記録します。

### Build Information

同じソースコードでも、コンパイラや依存ライブラリの更新によって生成されるバイナリが変わる場合があります。
ビルド環境や成果物のハッシュを `.build-info.json` に記録し、後からビルド条件を確認できるようにしています。

### Windows Resources

実行ファイルや DLL ごとに固有のリソースを追加できるよう、リソースの定義はターゲットごとに管理します。
バージョン情報の取得やリソースの生成処理は CMake 側で共通化し、設定の重複を抑えています。
