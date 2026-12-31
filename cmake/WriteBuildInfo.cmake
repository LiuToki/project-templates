cmake_minimum_required(VERSION 4.5.2)
include("${CMAKE_CURRENT_LIST_DIR}/ThirdPartyLicenses.cmake")

file(READ "${input}" data)
string(JSON settings GET "${data}" settings)
string(JSON ports GET "${data}" ports)
string(JSON external GET_RAW "${data}" external)
foreach(key IN ITEMS source_dir vcpkg vcpkg_root installed triplet VCPKG_HOST_TRIPLET excluded manifest)
    string(JSON ${key} GET "${settings}" "${key}")
endforeach()
# 構成時に確定した値は JSON のまま使い、スクリプトの CMAKE_* 変数とは区別する.
foreach(key IN ITEMS CMAKE_PROJECT_NAME PRODUCT_VERSION_FULL PROJECT_NAME SOFTWARE_VERSION_FULL
        CMAKE_SYSTEM_NAME architecture CMAKE_CXX_COMPILER_ID CMAKE_CXX_COMPILER_VERSION
        CMAKE_VERSION CMAKE_GENERATOR artifact_type)
    string(JSON ${key}_json GET_RAW "${settings}" "${key}")
endforeach()

# 値を取得できない項目を、空文字列や false と区別する.
function(json_string output value)
    if("${value}" STREQUAL "")
        set(encoded null)
    else()
        string(JSON encoded STRING_ENCODE "${value}")
    endif()
    set(${output} "${encoded}" PARENT_SCOPE)
endfunction()

function(file_info output path)
    cmake_path(GET path FILENAME filename)
    string(JSON filename STRING_ENCODE "${filename}")
    file(SHA256 "${path}" hash)
    set(${output} "{\"file\": ${filename}, \"sha256\": \"${hash}\"}" PARENT_SCOPE)
endfunction()

# Git が使えない環境やソースアーカイブでもビルドできるようにする.
find_program(git NAMES git)
function(git_read output directory)
    unset(${output} PARENT_SCOPE)
    if(NOT git OR NOT directory OR NOT EXISTS "${directory}/.git")
        return()
    endif()
    execute_process(
        COMMAND "${git}" --no-optional-locks -C "${directory}" ${ARGN}
        RESULT_VARIABLE result OUTPUT_VARIABLE value ERROR_QUIET ENCODING UTF-8
    )
    if(result STREQUAL "0")
        string(REGEX REPLACE "[\r\n]+$" "" value "${value}")
        set(${output} "${value}" PARENT_SCOPE)
    endif()
endfunction()

git_read(commit "${source_dir}" rev-parse --verify HEAD)
git_read(branch "${source_dir}" symbolic-ref --quiet --short HEAD)
set(tags null)
set(modified null)
set(untracked null)
if(commit)
    git_read(refs "${source_dir}" tag --points-at HEAD)
    if(DEFINED refs)
        set(tags "[]")
        if(NOT refs STREQUAL "")
            # Git の参照名には改行とバックスラッシュを使用できない.
            string(JSON refs STRING_ENCODE "${refs}")
            string(REPLACE "\\n" "\",\"" refs "${refs}")
            set(tags "[${refs}]")
        endif()
    endif()
endif()
git_read(status "${source_dir}" status --porcelain=v1 --untracked-files=normal --ignore-submodules=untracked)
if(DEFINED status)
    set(modified false)
    set(untracked false)
    if(status MATCHES "(^|\n)[^?\n]")
        set(modified true)
    endif()
    if(status MATCHES "(^|\n)[?][?] ")
        set(untracked true)
    endif()
endif()

# vcpkg 本体のリビジョンとポートの基準は独立している.
git_read(vcpkg_commit "${vcpkg_root}" rev-parse --verify HEAD)
set(baseline null)
if(EXISTS "${manifest}")
    file(READ "${manifest}" manifest_json)
    string(JSON baseline ERROR_VARIABLE missing GET_RAW "${manifest_json}" builtin-baseline)
    if(missing)
        set(baseline null)
    endif()
endif()
# 明示されていないホストのトリプレットは vcpkg に問い合わせる.
if(NOT VCPKG_HOST_TRIPLET AND vcpkg AND triplet)
    execute_process(COMMAND "${vcpkg}" z-print-config
        WORKING_DIRECTORY "${source_dir}" RESULT_VARIABLE result
        OUTPUT_VARIABLE config ERROR_QUIET ENCODING UTF-8)
    if(result STREQUAL "0")
        string(JSON host ERROR_VARIABLE missing GET "${config}" host-triplet)
        if(NOT missing)
            set(VCPKG_HOST_TRIPLET "${host}")
        endif()
    endif()
endif()

set(packages "[]")
if(NOT ports STREQUAL "")
    set(app_dir "${name}")
    _collect_vcpkg_ports(found packages)
endif()

# 成果物自身が要求する数値版だけを集計する. そのファイルが提供する版や依存先の要求は含めない.
function(read_symbol_versions output)
    set(${output} null PARENT_SCOPE)
    if(NOT readelf)
        message(WARNING "readelf not found. Runtime requirements unavailable for ${binary}")
        return()
    endif()
    execute_process(
        COMMAND "${CMAKE_COMMAND}" -E env LC_ALL=C "${readelf}" --version-info --wide "${binary}"
        RESULT_VARIABLE result OUTPUT_VARIABLE info ERROR_VARIABLE error
    )
    if(NOT result STREQUAL "0")
        message(WARNING "Cannot read runtime requirements for ${binary}: ${error}")
        return()
    endif()

    set(versions "{}")
    set(needs FALSE)
    string(REPLACE "\n" ";" lines "${info}")
    foreach(line IN LISTS lines)
        if(line MATCHES "^Version (.*) section ")
            set(needs FALSE)
            if(CMAKE_MATCH_1 STREQUAL "needs")
                set(needs TRUE)
            endif()
        elseif(needs AND line MATCHES "Name: +(GLIBC|GLIBCXX|CXXABI|GCC)_([0-9]+([.][0-9]+)*)([ \t]|$)")
            set(family "${CMAKE_MATCH_1}")
            set(version "${CMAKE_MATCH_2}")
            if(NOT DEFINED max_${family} OR version VERSION_GREATER max_${family})
                set(max_${family} "${version}")
                string(JSON versions SET "${versions}" "${family}" "\"${version}\"")
            endif()
        endif()
    endforeach()
    set(${output} "${versions}" PARENT_SCOPE)
endfunction()

set(runtime null)
if(msvc_runtime MATCHES "^MultiThreaded(Debug)?(DLL)?$")
    set(linkage static)
    set(debug false)
    if(msvc_runtime MATCHES "DLL$")
        set(linkage dynamic)
    endif()
    if(msvc_runtime MATCHES "Debug")
        set(debug true)
    endif()
    set(runtime "{\"msvc\": {\"linkage\": \"${linkage}\", \"debug\": ${debug}}}")
elseif(DEFINED readelf)
    read_symbol_versions(required)
    set(runtime "{\"required_symbol_versions\": ${required}}")
endif()
string(JSON runtime GET_RAW "${runtime}")
string(REPLACE "\n" "\n  " runtime "${runtime}")

file_info(binary_info "${binary}")
set(debug_info null)
if(symbols AND EXISTS "${symbols}")
    file_info(debug_info "${symbols}")
endif()
string(TIMESTAMP timestamp "%Y-%m-%dT%H:%M:%SZ" UTC)
foreach(key IN ITEMS name configuration commit branch vcpkg_commit triplet VCPKG_HOST_TRIPLET)
    json_string(${key}_json "${${key}}")
endforeach()
if(NOT cpp_standard)
    set(cpp_standard null)
endif()

# CMake の JSON 出力に合わせて入れ子の配列とオブジェクトを字下げする.
foreach(key IN ITEMS binary_info debug_info packages external)
    string(JSON formatted GET_RAW "${${key}}")
    string(REPLACE "\n" "\n    " ${key} "${formatted}")
endforeach()

string(CONFIGURE [=[
{
  "schema_version": 2,
  "product": {
    "name": @CMAKE_PROJECT_NAME_json@,
    "version": @PRODUCT_VERSION_FULL_json@
  },
  "software": {
    "name": @PROJECT_NAME_json@,
    "version": @SOFTWARE_VERSION_FULL_json@
  },
  "artifact": {
    "name": @name_json@,
    "type": @artifact_type_json@,
    "binary": @binary_info@,
    "debug_info": @debug_info@
  },
  "build": {
    "timestamp": "@timestamp@",
    "configuration": @configuration_json@,
    "os": @CMAKE_SYSTEM_NAME_json@,
    "architecture": @architecture_json@,
    "cpp_standard": @cpp_standard@,
    "compiler": {
      "id": @CMAKE_CXX_COMPILER_ID_json@,
      "version": @CMAKE_CXX_COMPILER_VERSION_json@
    },
    "cmake": {
      "version": @CMAKE_VERSION_json@,
      "generator": @CMAKE_GENERATOR_json@
    },
    "asan": @asan@
  },
  "runtime": @runtime@,
  "git": {
    "commit": @commit_json@,
    "branch": @branch_json@,
    "tags": @tags@,
    "modified": @modified@,
    "untracked": @untracked@
  },
  "vcpkg": {
    "commit": @vcpkg_commit_json@,
    "builtin_baseline": @baseline@,
    "target_triplet": @triplet_json@,
    "host_triplet": @VCPKG_HOST_TRIPLET_json@
  },
  "dependencies": {
    "vcpkg": @packages@,
    "external": @external@
  }
}
]=] info @ONLY)
# 検証を通過した JSON だけを書き出す.
string(JSON type TYPE "${info}")
file(WRITE "${output}" "${info}")
