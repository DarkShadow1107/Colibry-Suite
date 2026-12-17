cmake_minimum_required(VERSION 3.10.2)

project("zenith_audio")

add_library(zenith_audio_engine SHARED
  "../../../../../src/zenith_audio_engine.cpp"
  "../../../../../src/zenith_audio_engine.h"
)

target_link_libraries(zenith_audio_engine
  OpenSLES
  log
)
