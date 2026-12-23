idf_component_register(SRCS "main.c" "../first_game.c" "../person.c" INCLUDE_DIRS "..")
target_compile_options(${COMPONENT_LIB} PRIVATE -Wall -Wextra)
