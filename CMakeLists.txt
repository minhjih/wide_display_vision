cmake_minimum_required(VERSION 3.20)
project(WideDisplayVision LANGUAGES CXX OBJCXX)

# ─── C++ / Obj-C++ standard ─────────────────────────────────────────
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_OBJCXX_STANDARD 17)
set(CMAKE_OBJCXX_STANDARD_REQUIRED ON)

# ARC for Objective-C++
add_compile_options(-fobjc-arc)

# Minimum macOS deployment target (ScreenCaptureKit requires 13.0)
set(CMAKE_OSX_DEPLOYMENT_TARGET "13.0" CACHE STRING "" FORCE)

# ─── sources ─────────────────────────────────────────────────────────
set(CPP_SOURCES
    src/ConcaveMesh.cpp
    src/Camera.cpp
    src/Raycaster.cpp
)

set(OBJCXX_SOURCES
    src/main.mm
    src/AppDelegate.mm
    src/OverlayWindow.mm
    src/Renderer.mm
    src/ScreenCapture.mm
    src/HeadTracker.mm
    src/EventPassthrough.mm
)

set(HEADERS
    src/MathUtils.h
    src/ConcaveMesh.h
    src/Camera.h
    src/Raycaster.h
    src/Renderer.h
    src/ScreenCapture.h
    src/HeadTracker.h
    src/EventPassthrough.h
    src/OverlayWindow.h
    src/AppDelegate.h
)

set(METAL_SOURCES
    src/Shaders.metal
)

# ─── executable ──────────────────────────────────────────────────────
add_executable(${PROJECT_NAME}
    ${CPP_SOURCES}
    ${OBJCXX_SOURCES}
    ${HEADERS}
    ${METAL_SOURCES}
)

target_include_directories(${PROJECT_NAME} PRIVATE ${CMAKE_SOURCE_DIR}/src)

# ─── Metal-cpp (optional — download from https://developer.apple.com/metal/cpp/)
# Extract to external/metal-cpp/ so that external/metal-cpp/Metal/Metal.hpp exists.
set(METAL_CPP_DIR ${CMAKE_SOURCE_DIR}/external/metal-cpp)
if(EXISTS ${METAL_CPP_DIR}/Metal/Metal.hpp)
    target_include_directories(${PROJECT_NAME} PRIVATE ${METAL_CPP_DIR})
    target_compile_definitions(${PROJECT_NAME} PRIVATE WDV_HAS_METAL_CPP=1)
    message(STATUS "metal-cpp found at ${METAL_CPP_DIR}")
else()
    message(STATUS "metal-cpp not found — using Obj-C Metal API only")
endif()

# ─── frameworks ──────────────────────────────────────────────────────
find_library(METAL_FW        Metal)
find_library(METALKIT_FW     MetalKit)
find_library(COCOA_FW        Cocoa)
find_library(QUARTZCORE_FW   QuartzCore)
find_library(COREMEDIA_FW    CoreMedia)
find_library(COREVIDEO_FW    CoreVideo)
find_library(IOSURFACE_FW    IOSurface)
find_library(AVFOUNDATION_FW AVFoundation)
find_library(VISION_FW       Vision)
find_library(SCREENCAPTURE_FW ScreenCaptureKit)
find_library(APPSERVICES_FW  ApplicationServices)
find_library(COREGRAPHICS_FW CoreGraphics)

target_link_libraries(${PROJECT_NAME} PRIVATE
    ${METAL_FW}
    ${METALKIT_FW}
    ${COCOA_FW}
    ${QUARTZCORE_FW}
    ${COREMEDIA_FW}
    ${COREVIDEO_FW}
    ${IOSURFACE_FW}
    ${AVFOUNDATION_FW}
    ${VISION_FW}
    ${SCREENCAPTURE_FW}
    ${APPSERVICES_FW}
    ${COREGRAPHICS_FW}
    "-lobjc"
)

# ─── compile Metal shaders to .metallib ──────────────────────────────
set(SHADER_SRC ${CMAKE_SOURCE_DIR}/src/Shaders.metal)
set(SHADER_AIR ${CMAKE_BINARY_DIR}/Shaders.air)
set(SHADER_LIB ${CMAKE_BINARY_DIR}/default.metallib)

add_custom_command(
    OUTPUT ${SHADER_AIR}
    COMMAND xcrun -sdk macosx metal -c ${SHADER_SRC} -o ${SHADER_AIR}
    DEPENDS ${SHADER_SRC}
    COMMENT "Compiling Metal shaders → .air"
)
add_custom_command(
    OUTPUT ${SHADER_LIB}
    COMMAND xcrun -sdk macosx metallib ${SHADER_AIR} -o ${SHADER_LIB}
    DEPENDS ${SHADER_AIR}
    COMMENT "Linking Metal shaders → .metallib"
)
add_custom_target(MetalShaders ALL DEPENDS ${SHADER_LIB})
add_dependencies(${PROJECT_NAME} MetalShaders)

# ─── Info.plist ──────────────────────────────────────────────────────
set_target_properties(${PROJECT_NAME} PROPERTIES
    MACOSX_BUNDLE TRUE
    MACOSX_BUNDLE_INFO_PLIST ${CMAKE_SOURCE_DIR}/Info.plist
)

# ─── install ─────────────────────────────────────────────────────────
install(TARGETS ${PROJECT_NAME} BUNDLE DESTINATION .)
