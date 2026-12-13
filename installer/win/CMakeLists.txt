cmake_minimum_required(VERSION 3.16)
project(shubka_setup LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
endif()

add_compile_options(/utf-8 /EHsc /W3)
add_compile_definitions(UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)

add_executable(uninstaller WIN32 uninstaller.cpp uninstaller.rc)
target_link_libraries(uninstaller PRIVATE shell32 shlwapi advapi32 user32 comdlg32)

add_executable(setup WIN32 main.cpp miniz.c installer.rc)
target_include_directories(setup PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(setup PRIVATE
  gdiplus shell32 shlwapi advapi32 ole32 dwmapi user32 gdi32 comdlg32)

set_target_properties(uninstaller PROPERTIES OUTPUT_NAME "uninstaller")
set_target_properties(setup PROPERTIES OUTPUT_NAME "setup")

# The linker embeds its own default manifest; replace it with our own so the
# installer always asks for administrator rights.
if(CMAKE_MT)
  add_custom_command(TARGET setup POST_BUILD
    COMMAND "${CMAKE_MT}" -nologo
            -manifest "${CMAKE_CURRENT_SOURCE_DIR}/installer.manifest"
            "-outputresource:$<TARGET_FILE:setup>;#1"
    COMMENT "Embedding administrator manifest into setup.exe")

  add_custom_command(TARGET uninstaller POST_BUILD
    COMMAND "${CMAKE_MT}" -nologo
            -manifest "${CMAKE_CURRENT_SOURCE_DIR}/uninstaller.manifest"
            "-outputresource:$<TARGET_FILE:uninstaller>;#1"
    COMMENT "Embedding administrator manifest into uninstaller.exe")
endif()
