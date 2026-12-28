# The program for the STM32U575CIT6 on board 3.
enable_language(ASM)
set(HAL ${CMAKE_SOURCE_DIR}/packages/stm32u5xx-hal-driver)
set(DEVICE ${CMAKE_SOURCE_DIR}/packages/cmsis-device-u5)

add_compile_options(-mcpu=cortex-m33 -mthumb -mfpu=fpv5-sp-d16 -mfloat-abi=hard -O2 -g -ffunction-sections -fdata-sections)
add_compile_definitions(STM32U575xx USE_HAL_DRIVER)
target_compile_options(lvgl PUBLIC -mcpu=cortex-m33 -mthumb -mfpu=fpv5-sp-d16 -mfloat-abi=hard -O2 -ffunction-sections -fdata-sections)

set(HAL_SOURCES)
foreach(part "" _cortex _dma _dma_ex _exti _flash _flash_ex _gpio _i2c _i2c_ex _icache _ospi _pwr _pwr_ex _rcc _rcc_ex _tim _tim_ex)
  list(APPEND HAL_SOURCES ${HAL}/Src/stm32u5xx_hal${part}.c)
endforeach()

add_executable(desk_cube
  ${APP_SOURCES} ${HAL_SOURCES}
  stm32/main.c stm32/board.c stm32/screen.c stm32/touch.c stm32/sensors.c stm32/syscalls.c
  ${DEVICE}/Source/Templates/system_stm32u5xx.c
  ${DEVICE}/Source/Templates/gcc/startup_stm32u575xx.s)
target_include_directories(desk_cube PRIVATE stm32 ${HAL}/Inc ${DEVICE}/Include packages/cmsis-core/Core/Include)
target_link_libraries(desk_cube PRIVATE lvgl)
set_source_files_properties(stm32/main.c stm32/board.c stm32/screen.c stm32/touch.c stm32/sensors.c stm32/syscalls.c ${APP_SOURCES} PROPERTIES COMPILE_OPTIONS "-Wall;-Wextra")
target_link_options(desk_cube PRIVATE -mcpu=cortex-m33 -mthumb -mfpu=fpv5-sp-d16 -mfloat-abi=hard
  -T${DEVICE}/Source/Templates/gcc/linker/STM32U575xx_FLASH.ld --specs=nano.specs --specs=nosys.specs
  -Wl,--gc-sections -Wl,-Map=desk_cube.map -Wl,--print-memory-usage -Wl,--no-warn-rwx-segments)
set_target_properties(desk_cube PROPERTIES SUFFIX .elf)
add_custom_command(TARGET desk_cube POST_BUILD COMMAND arm-none-eabi-objcopy -O binary desk_cube.elf desk_cube.bin)
