# コピー先のプロジェクトで cmake -P scripts/Initialize.cmake を実行する.
cmake_minimum_required(VERSION 4.5.2)
include("${CMAKE_CURRENT_LIST_DIR}/VcpkgCommon.cmake")
set(vcpkg_url "https://github.com/microsoft/vcpkg.git")

if(NOT EXISTS "${root}/.git")
    run_git(init)
endif()

get_vcpkg_pin(pinned)
if(pinned STREQUAL "")
    # 既存の作業ディレクトリを誤って別のプロジェクトに登録しない.
    if(EXISTS "${vcpkg_dir}" OR IS_SYMLINK "${vcpkg_dir}")
        message(FATAL_ERROR "${vcpkg_dir} already exists. Copy the template without ${vcpkg_path}.")
    endif()
else()
    # 既存プロジェクトでは --remote を付けない. 作業中の別コミットも勝手に切り替えない.
    if(EXISTS "${vcpkg_dir}/.git")
        check_vcpkg_checkout("${pinned}")
    else()
        run_git(submodule update --init --checkout -- "${vcpkg_path}")
    endif()

    # 登録後に中断した場合も、新規追加 (A) のステージ中だけ初期設定を再開する.
    # 既存のサブモジュールの更新 (M) では、baseline がなくても追加しない.
    read_git(added diff --cached --name-only --diff-filter=A --ignore-submodules=none -- "${vcpkg_path}")
endif()

if(pinned STREQUAL "" OR added STREQUAL vcpkg_path)
    # マニフェストを登録前に検査する. 既存の baseline は変更しない.
    set(manifest "${root}/vcpkg.json")
    file(READ "${manifest}" json)
    string(JSON type TYPE "${json}")
    if(NOT type STREQUAL "OBJECT")
        message(FATAL_ERROR "Expected a JSON object in ${manifest}")
    endif()
    string(JSON baseline_type ERROR_VARIABLE missing TYPE "${json}" builtin-baseline)

    if(pinned STREQUAL "")
        # 新規プロジェクトでだけ、既定ブランチの最新コミットを取得する.
        run_git(submodule add -- "${vcpkg_url}" "${vcpkg_path}")
        run_git(config --file .gitmodules "submodule.${vcpkg_path}.ignore" untracked)
        run_git(add -- .gitmodules)
    endif()

    if(missing)
        get_vcpkg_pin(revision)
        # JSON 全体の再整形を避け、先頭の項目と同じ字下げで追加する.
        string(JSON count LENGTH "${json}")
        set(comma "")
        if(count GREATER 0)
            set(comma ",")
        endif()
        string(REGEX REPLACE "^([ \t\r\n]*[{])([ \t\r\n]*)"
            "\\1\\2\"builtin-baseline\": \"${revision}\"${comma}\\2" updated "${json}")
        string(JSON baseline GET "${updated}" builtin-baseline)
        if(NOT baseline STREQUAL revision)
            message(FATAL_ERROR "Could not set builtin-baseline in ${manifest}")
        endif()
        file(WRITE "${manifest}" "${updated}")
        message(STATUS "Initial builtin-baseline: ${revision}")
    endif()
endif()

run_git(submodule status -- "${vcpkg_path}")
bootstrap_vcpkg()

# プロジェクト本体の追加と初回コミットは開発者が行う.
message(STATUS "vcpkg is ready. Review the project with git status.")
