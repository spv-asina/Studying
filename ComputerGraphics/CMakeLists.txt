cmake_minimum_required(VERSION 3.21)
project(ComputerGraphics LANGUAGES CXX)

if(NOT WIN32 OR NOT (MSVC OR MINGW))
    message(FATAL_ERROR "Build Windows applications with MSVC or MinGW-w64.")
endif()

set(DIRECTXMATH_INCLUDE_DIR "" CACHE PATH "Optional directory containing DirectXMath.h and DirectXColors.h")
if(DIRECTXMATH_INCLUDE_DIR)
    if(NOT EXISTS "${DIRECTXMATH_INCLUDE_DIR}/DirectXMath.h" OR
       NOT EXISTS "${DIRECTXMATH_INCLUDE_DIR}/DirectXColors.h")
        message(FATAL_ERROR "DIRECTXMATH_INCLUDE_DIR must point to the DirectXMath Inc directory.")
    endif()
endif()
enable_language(RC)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

foreach(name IN ITEMS Tutorial01 Tutorial02 Tutorial04 Tutorial06 Tutorial07)
    add_executable(${name} WIN32
        ${name}/${name}.cpp
        ${name}/${name}.rc
        ${name}/resource.h
        StudentName.h)
    target_include_directories(${name} PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/${name}")
    target_compile_definitions(${name} PRIVATE UNICODE _UNICODE NOMINMAX WIN32_LEAN_AND_MEAN _WIN32_WINNT=0x0601)
    if(DIRECTXMATH_INCLUDE_DIR)
        target_include_directories(${name} BEFORE PRIVATE "${DIRECTXMATH_INCLUDE_DIR}")
    endif()
    if(MSVC)
        target_compile_options(${name} PRIVATE $<$<COMPILE_LANGUAGE:CXX>:/utf-8>)
    elseif(MINGW)
        target_compile_options(${name} PRIVATE
            $<$<COMPILE_LANGUAGE:CXX>:-finput-charset=UTF-8>)
        target_link_options(${name} PRIVATE -municode -static)
    endif()
    target_link_libraries(${name} PRIVATE d3d11 dxgi d3dcompiler dxguid user32 gdi32)
    set_target_properties(${name} PROPERTIES
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin/$<CONFIG>/${name}"
        VS_DEBUGGER_WORKING_DIRECTORY "$<TARGET_FILE_DIR:${name}>")
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${name}/${name}.fx")
        add_custom_command(TARGET ${name} POST_BUILD
            COMMAND ${CMAKE_COMMAND} -E copy_if_different
                "${CMAKE_CURRENT_SOURCE_DIR}/${name}/${name}.fx" "$<TARGET_FILE_DIR:${name}>/${name}.fx")
    endif()
endforeach()

target_sources(Tutorial07 PRIVATE Tutorial07/DDSTextureLoader.cpp Tutorial07/DDSTextureLoader.h)
add_custom_command(TARGET Tutorial07 POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
        "${CMAKE_CURRENT_SOURCE_DIR}/Tutorial07/seafloor.dds" "$<TARGET_FILE_DIR:Tutorial07>/seafloor.dds")
set_property(DIRECTORY PROPERTY VS_STARTUP_PROJECT Tutorial01)
