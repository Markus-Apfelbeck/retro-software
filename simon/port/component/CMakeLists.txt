# ESP-IDF component.  Put this directory into the project's components/.
idf_component_register(SRC_DIRS "src" INCLUDE_DIRS "src")
target_compile_options(${COMPONENT_LIB} PRIVATE -O2 -Wall -Wextra)
