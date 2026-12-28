# One UI, two builds:
#   the simulator for Windows      build.ps1 sim
#   the program for the STM32U575  build.ps1 firmware
cmake_minimum_required(VERSION 3.20)
project(desk_cube C)
set(CMAKE_C_STANDARD 11)

set(LVGL ${CMAKE_SOURCE_DIR}/packages/lvgl/lvgl-9.6.1)
file(GLOB_RECURSE LVGL_SOURCES ${LVGL}/src/*.c)
add_library(lvgl STATIC ${LVGL_SOURCES})
target_include_directories(lvgl PUBLIC ${LVGL} ${CMAKE_SOURCE_DIR}/app)
target_compile_definitions(lvgl PUBLIC LV_CONF_INCLUDE_SIMPLE LV_LVGL_H_INCLUDE_SIMPLE)

file(GLOB APP_SOURCES app/*.c app/ui/*.c app/assets/*.c)

if(CMAKE_CROSSCOMPILING)
  include(stm32/firmware.cmake)
else()
  target_compile_definitions(lvgl PUBLIC CUBE_SIM LV_MEM_SIZE=1048576 _CRT_SECURE_NO_WARNINGS)
  if(MSVC)
    target_compile_options(lvgl PRIVATE /W0)
    add_compile_options(/utf-8)
  endif()
  add_executable(cube_sim ${APP_SOURCES} sim/main.c sim/view.c sim/local.c sim/renode.c sim/assets/font_text.c sim/assets/font_title.c)
  target_compile_definitions(cube_sim PRIVATE FIRMWARE_ROOT="${CMAKE_SOURCE_DIR}")
  target_link_libraries(cube_sim PRIVATE lvgl user32 gdi32 ws2_32 winmm)
  if(MSVC)
    target_compile_options(cube_sim PRIVATE /W3)
    target_link_options(cube_sim PRIVATE /SUBSYSTEM:WINDOWS /ENTRY:mainCRTStartup)   # no console window
  endif()
endif()
