cmake_minimum_required(VERSION 3.22)
project(colibry_agent LANGUAGES C CXX)
include(FetchContent)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_OBJECT_PATH_MAX 240)
foreach(option BUILD_SHARED_LIBS GGML_NATIVE GGML_OPENMP GGML_LLAMAFILE GGML_BACKEND_DL
        LLAMA_BUILD_TESTS LLAMA_BUILD_EXAMPLES LLAMA_BUILD_TOOLS LLAMA_BUILD_SERVER
        LLAMA_OPENSSL LLAMA_SUBPROCESS MTMD_VIDEO LLAMA_BUILD_APP)
    set(${option} OFF CACHE BOOL "" FORCE)
endforeach()
set(LLAMA_BUILD_COMMON ON CACHE BOOL "" FORCE)
set(LLAMA_BUILD_MTMD ON CACHE BOOL "" FORCE)
set(LLAMA_BUILD_IS_DEV OFF CACHE BOOL "" FORCE)
set(GGML_CPU_REPACK ON CACHE BOOL "" FORCE)
set(GGML_CPU_KLEIDIAI ON CACHE BOOL "" FORCE)
# Android exposes OpenCL through an optional vendor library. Compile the backend
# against Khronos declarations and resolve the driver at runtime through libdl.
FetchContent_Declare(cl_headers
    URL https://codeload.github.com/KhronosGroup/OpenCL-Headers/tar.gz/refs/tags/v2025.07.22
    URL_HASH SHA256=98f0a3ea26b4aec051e533cb1750db2998ab8e82eda97269ed6efe66ec94a240
    TLS_VERIFY ON)
FetchContent_Populate(cl_headers)
find_library(agent_dl dl REQUIRED)
set(OpenCL_LIBRARY "${agent_dl}" CACHE FILEPATH "" FORCE)
set(OpenCL_INCLUDE_DIR "${cl_headers_SOURCE_DIR}" CACHE PATH "" FORCE)
set(GGML_OPENCL ON CACHE BOOL "" FORCE)
set(GGML_OPENCL_TARGET_VERSION 220 CACHE STRING "" FORCE)
set(GGML_OPENCL_EMBED_KERNELS ON CACHE BOOL "" FORCE)
set(GGML_OPENCL_USE_ADRENO_KERNELS ON CACHE BOOL "" FORCE)
set(GGML_OPENCL_USE_ADRENO_BIN_KERNELS OFF CACHE BOOL "" FORCE)
set(GGML_OPENCL_ADRENO_BIN_KERNELS_FETCH OFF CACHE BOOL "" FORCE)
if(CMAKE_HOST_WIN32 AND DEFINED ENV{USERPROFILE})
    # Ninja checks absolute source paths as well as object paths. Isolate
    # KleidiAI by checkout, build type and ABI without the long .cxx prefix.
    file(TO_CMAKE_PATH "$ENV{USERPROFILE}" agent_home)
    string(SHA256 agent_build_id "${CMAKE_BINARY_DIR}")
    string(SUBSTRING "${agent_build_id}" 0 12 agent_build_id)
    set(kai_root "${agent_home}/.colibry/kai/${agent_build_id}")
    set(agent_kai_dirs
        SOURCE_DIR "${kai_root}/src"
        BINARY_DIR "${kai_root}/obj"
        SUBBUILD_DIR "${kai_root}/fetch")
endif()
# ggml chooses supported ARM microkernels at runtime. Pin its transitive
# source dependency here before llama.cpp declares it.
FetchContent_Declare(kleidiai
    ${agent_kai_dirs}
    URL https://github.com/ARM-software/kleidiai/releases/download/v1.32.0/kleidiai-v1.32.0-src.tar.gz
    URL_HASH SHA256=a48d373e7c5d721a0aecbf5ddaf0bdf245bc8064e6b84086f13db0e102b553a6
    TLS_VERIFY ON)
# Source only. CMake verifies the reviewed v1.2.0 archive before extracting it.
FetchContent_Declare(llama_cpp
    DOWNLOAD_NAME llama-v1.2.0.tar.gz
    TLS_VERIFY ON
    URL https://codeload.github.com/ggml-org/llama.cpp/tar.gz/7b923e60af99239b876f33c192b736623ab573cf
    URL_HASH SHA256=f9de435f3b356d0be32198a3db551c100dcf2f6a4c85afb9c0f69a986a422fc0)
FetchContent_MakeAvailable(llama_cpp)
# Defer vendor probing until a GPU request. CPU-only runs, including crash
# recovery and verification of new downloads, must never initialize the driver.
target_compile_options(ggml PRIVATE -UGGML_USE_OPENCL)
target_compile_options(ggml-opencl PRIVATE -include "${CMAKE_CURRENT_SOURCE_DIR}/android_opencl.h" -fvisibility=hidden)
if(CMAKE_HOST_WIN32 AND kai_root MATCHES " ")
    # CMake 3.22 leaves absolute -o paths unquoted in compile_commands.json.
    # AGP splits them at spaces (CXX1406). Keep the Ninja target and its link.
    set_property(TARGET kleidiai PROPERTY EXPORT_COMPILE_COMMANDS OFF)
endif()

# Only the standalone C detector and signal processing code, no Python runtime.
FetchContent_Declare(vad
    DOWNLOAD_NAME webrtcvad-2.0.10.tar.gz
    TLS_VERIFY ON
    URL https://files.pythonhosted.org/packages/source/w/webrtcvad/webrtcvad-2.0.10.tar.gz
    URL_HASH SHA256=f1bed2fb25b63fb7b1a55d64090c993c9c9167b28485ae0bcdd81cf6ede96aea)
FetchContent_MakeAvailable(vad)
set(webrtc "${vad_SOURCE_DIR}/cbits/webrtc/common_audio")
file(GLOB vad_sources "${webrtc}/signal_processing/*.c" "${webrtc}/vad/*.c")
add_library(speech_detector STATIC ${vad_sources})
target_compile_definitions(speech_detector PRIVATE WEBRTC_POSIX)
target_compile_options(speech_detector PRIVATE -fvisibility=hidden -fwrapv)
target_include_directories(speech_detector PUBLIC "${vad_SOURCE_DIR}/cbits")
add_library(agent SHARED agent.cpp voices.c)
target_link_libraries(agent PRIVATE speech_detector llama-common mtmd llama ggml android log m)
target_link_options(agent PRIVATE "-Wl,-z,max-page-size=16384")
