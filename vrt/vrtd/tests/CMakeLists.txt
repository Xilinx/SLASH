include(FetchContent)
FetchContent_Declare(
  googletest
  URL https://github.com/google/googletest/archive/refs/tags/v1.17.0.zip
)
FetchContent_MakeAvailable(googletest)

enable_testing()

include(GoogleTest)

add_custom_target(unit_tests)

macro(add_vrtd_test test_name test_source)
  add_executable(${test_name} ${test_source})
  target_link_libraries(${test_name} PRIVATE GTest::gtest_main GTest::gmock vrtd_core)
  set_target_properties(${test_name} PROPERTIES
    CXX_STANDARD 20
    CXX_STANDARD_REQUIRED YES
  )
  gtest_discover_tests(${test_name})
  add_dependencies(unit_tests ${test_name})
endmacro()

add_vrtd_test(allocator_test allocator_test.cpp)
add_vrtd_test(array_test array_test.cpp)
add_vrtd_test(utils_test utils_test.cpp)
add_vrtd_test(hotplug_test hotplug_test.cpp)
add_vrtd_test(config_test config_test.cpp)
add_vrtd_test(auth_test auth_test.cpp)
add_vrtd_test(buffer_test buffer_test.cpp)
add_vrtd_test(v80_policy_test v80_policy_test.cpp)
add_vrtd_test(design_writer_test design_writer_test.cpp)
add_vrtd_test(device_test device_test.cpp)
add_vrtd_test(flash_worker_test flash_worker_test.cpp)
add_vrtd_test(reset_test reset_test.cpp)
add_vrtd_test(clock_test clock_test.cpp)
add_vrtd_test(shell_build_id_test shell_build_id_test.cpp)
add_vrtd_test(hbm_strip_test hbm_strip_test.cpp)

add_executable(libvrtdpp_test libvrtdpp_test.cpp)
target_link_libraries(
  libvrtdpp_test
  PRIVATE
    GTest::gtest_main
    vrtd::libvrtdpp
    Threads::Threads
)
set_target_properties(libvrtdpp_test PROPERTIES
  CXX_STANDARD 17
  CXX_STANDARD_REQUIRED YES
)
gtest_discover_tests(libvrtdpp_test)
add_dependencies(unit_tests libvrtdpp_test)

# Compile Connection here so linker wrapping also intercepts calls in shared builds.
add_executable(connection_dma_test
  connection_dma_test.cpp
  ../libvrtdpp/src/connection.cpp
  ../libvrtdpp/src/error.cpp
)
target_compile_features(connection_dma_test PRIVATE cxx_std_17)
target_include_directories(connection_dma_test PRIVATE ../libvrtdpp/include)
target_link_libraries(connection_dma_test PRIVATE GTest::gtest_main libvrtd Threads::Threads)
target_link_options(connection_dma_test PRIVATE
  -Wl,--wrap=vrtd_connect
  -Wl,--wrap=vrtd_buffer_sync_to_device
  -Wl,--wrap=vrtd_buffer_sync_from_device
)
gtest_discover_tests(connection_dma_test)
add_dependencies(unit_tests connection_dma_test)
