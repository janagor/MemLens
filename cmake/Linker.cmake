macro(MemLens_configure_linker project_name)
  set(MemLens_USER_LINKER_OPTION
      "DEFAULT"
      CACHE STRING "Linker to be used")
  set(MemLens_USER_LINKER_OPTION_VALUES
      "DEFAULT"
      "SYSTEM"
      "LLD"
      "GOLD"
      "BFD"
      "MOLD"
      "SOLD"
      "APPLE_CLASSIC"
      "MSVC")
  set_property(CACHE MemLens_USER_LINKER_OPTION PROPERTY STRINGS ${MemLens_USER_LINKER_OPTION_VALUES})
  list(
    FIND
    MemLens_USER_LINKER_OPTION_VALUES
    ${MemLens_USER_LINKER_OPTION}
    MemLens_USER_LINKER_OPTION_INDEX)

  if(${MemLens_USER_LINKER_OPTION_INDEX} EQUAL -1)
    message(
      STATUS
        "Using custom linker: '${MemLens_USER_LINKER_OPTION}', explicitly supported entries are ${MemLens_USER_LINKER_OPTION_VALUES}"
    )
  endif()

  set_target_properties(${project_name} PROPERTIES LINKER_TYPE "${MemLens_USER_LINKER_OPTION}")
endmacro()
