include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)

include(CheckCXXSourceCompiles)

macro(MemLens_supports_sanitizers)
  # Emscripten doesn't support sanitizers
  if(EMSCRIPTEN)
    set(SUPPORTS_UBSAN OFF)
    set(SUPPORTS_ASAN OFF)
  elseif((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if(NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(MemLens_setup_options)
  option(MemLens_ENABLE_HARDENING "Enable hardening" ON)
  option(MemLens_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    MemLens_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    MemLens_ENABLE_HARDENING
    OFF)

  MemLens_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR MemLens_PACKAGING_MAINTAINER_MODE)
    option(MemLens_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(MemLens_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(MemLens_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(MemLens_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(MemLens_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(MemLens_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(MemLens_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(MemLens_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(MemLens_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(MemLens_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(MemLens_ENABLE_PCH "Enable precompiled headers" OFF)
    option(MemLens_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(MemLens_ENABLE_IPO "Enable IPO/LTO" ON)
    option(MemLens_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(MemLens_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(MemLens_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(MemLens_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(MemLens_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(MemLens_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(MemLens_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(MemLens_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(MemLens_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(MemLens_ENABLE_PCH "Enable precompiled headers" OFF)
    option(MemLens_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      MemLens_ENABLE_IPO
      MemLens_WARNINGS_AS_ERRORS
      MemLens_ENABLE_SANITIZER_ADDRESS
      MemLens_ENABLE_SANITIZER_LEAK
      MemLens_ENABLE_SANITIZER_UNDEFINED
      MemLens_ENABLE_SANITIZER_THREAD
      MemLens_ENABLE_SANITIZER_MEMORY
      MemLens_ENABLE_UNITY_BUILD
      MemLens_ENABLE_CLANG_TIDY
      MemLens_ENABLE_CPPCHECK
      MemLens_ENABLE_COVERAGE
      MemLens_ENABLE_PCH
      MemLens_ENABLE_CACHE)
  endif()

  MemLens_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED
     AND (MemLens_ENABLE_SANITIZER_ADDRESS
          OR MemLens_ENABLE_SANITIZER_THREAD
          OR MemLens_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(MemLens_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(MemLens_global_options)
  if(MemLens_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    MemLens_enable_ipo()
  endif()

  MemLens_supports_sanitizers()

  if(MemLens_ENABLE_HARDENING AND MemLens_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN
       OR MemLens_ENABLE_SANITIZER_UNDEFINED
       OR MemLens_ENABLE_SANITIZER_ADDRESS
       OR MemLens_ENABLE_SANITIZER_THREAD
       OR MemLens_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${MemLens_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${MemLens_ENABLE_SANITIZER_UNDEFINED}")
    MemLens_enable_hardening(MemLens_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(MemLens_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(MemLens_warnings INTERFACE)
  add_library(MemLens_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  MemLens_set_project_warnings(
    MemLens_warnings
    ${MemLens_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  include(cmake/Linker.cmake)
  # Must configure each target with linker options, we're avoiding setting it globally for now

  if(NOT EMSCRIPTEN)
    include(cmake/Sanitizers.cmake)
    MemLens_enable_sanitizers(
      MemLens_options
      ${MemLens_ENABLE_SANITIZER_ADDRESS}
      ${MemLens_ENABLE_SANITIZER_LEAK}
      ${MemLens_ENABLE_SANITIZER_UNDEFINED}
      ${MemLens_ENABLE_SANITIZER_THREAD}
      ${MemLens_ENABLE_SANITIZER_MEMORY})
  endif()

  set_target_properties(MemLens_options PROPERTIES UNITY_BUILD ${MemLens_ENABLE_UNITY_BUILD})

  if(MemLens_ENABLE_PCH)
    target_precompile_headers(
      MemLens_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(MemLens_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    MemLens_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(MemLens_ENABLE_CLANG_TIDY)
    MemLens_enable_clang_tidy(MemLens_options ${MemLens_WARNINGS_AS_ERRORS})
  endif()

  if(MemLens_ENABLE_CPPCHECK)
    MemLens_enable_cppcheck(${MemLens_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(MemLens_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    MemLens_enable_coverage(MemLens_options)
  endif()

  if(MemLens_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(MemLens_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(MemLens_ENABLE_HARDENING AND NOT MemLens_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN
       OR MemLens_ENABLE_SANITIZER_UNDEFINED
       OR MemLens_ENABLE_SANITIZER_ADDRESS
       OR MemLens_ENABLE_SANITIZER_THREAD
       OR MemLens_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    MemLens_enable_hardening(MemLens_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
