idf_component_register(
    SRCS "main.c" "../bench.c" "../workload.c" "../abi_test.c" "../rules.c" "../esp32.c"
    INCLUDE_DIRS "..")
target_compile_options(${COMPONENT_LIB} PRIVATE -Wall -Wextra)
