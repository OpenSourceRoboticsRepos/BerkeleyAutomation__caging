# [replication] Linux build of PQP + C2A + PolyDepth (Windows-only upstream: VC++ projects only).
# Produces the three libraries the caging CMakeLists links against:
#   polydepth_PQP, polydepth_C2A, polydepth_Core
# Expected layout:  ./PQP (GammaUNC/PQP)  ./C2A (EwhaGlab/C2A)  ./PolyDepth (EwhaGlab/PolyDepth)
cmake_minimum_required(VERSION 2.8)
project(polydepth CXX)
set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -std=c++11 -O2 -fPIC -w -fpermissive -Dsprintf_s=snprintf -include cstdlib -include cstring -include cstdio")
find_package(OpenGL REQUIRED)

include_directories(
  ${CMAKE_SOURCE_DIR}/PQP/src
  ${CMAKE_SOURCE_DIR}/C2A
  ${CMAKE_SOURCE_DIR}/C2A/C2A
  ${CMAKE_SOURCE_DIR}/PolyDepth
)

add_library(polydepth_PQP SHARED
  PQP/src/PQP.cpp PQP/src/BV.cpp PQP/src/Build.cpp PQP/src/TriDist.cpp)
# C2A calls PQP's TriDistance(), which PQP.cpp declares 'inline' (MSVC exported it anyway)
set_target_properties(polydepth_PQP PROPERTIES COMPILE_FLAGS "-fkeep-inline-functions")

file(GLOB C2A_SRC C2A/C2A/src/*.cpp)
add_library(polydepth_C2A SHARED ${C2A_SRC})
target_link_libraries(polydepth_C2A polydepth_PQP)

add_library(polydepth_Core SHARED
  PolyDepth/PolyDepth/src/PolyDepth.cpp
  PolyDepth/PolyDepth/src/MeshObject.cpp
  PolyDepth/PolyDepthDemo/stopwatch.cpp)
target_link_libraries(polydepth_Core polydepth_C2A polydepth_PQP ${OPENGL_LIBRARIES})

install(TARGETS polydepth_PQP polydepth_C2A polydepth_Core LIBRARY DESTINATION lib)
# headers: PQP flat (caging uses <PQP.h>; C2A uses <BV.h>, <MatVec.h>, ...), C2A/ and PolyDepth/ as dirs
file(GLOB PQP_HDR PQP/src/*.h)
install(FILES ${PQP_HDR} DESTINATION include)
install(DIRECTORY C2A/C2A DESTINATION include FILES_MATCHING PATTERN "*.h")
install(DIRECTORY PolyDepth/PolyDepth DESTINATION include FILES_MATCHING PATTERN "*.h")
install(FILES PolyDepth/PolyDepthDemo/stopwatch.h DESTINATION include/PolyDepthDemo)
