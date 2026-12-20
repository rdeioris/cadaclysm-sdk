# The C++ wrapper's own tests. Not needed to *use* the headers -- a customer links
# cadaclysm::reader / cadaclysm::blacksmith from cmake/cadaclysmConfig.cmake instead.
# CADACLYSM_FLAVOUR (full, kernel, formats or separate) picks the library they link, as
# that file says; under formats only the tests that need no kernel are built. The kernel
# flavour has no reader, which most of these tests open files through: it is not built here.
cmake_minimum_required(VERSION 3.16)
project(cadaclysm_cpp LANGUAGES CXX)

if(NOT DEFINED CMAKE_CXX_STANDARD)
  set(CMAKE_CXX_STANDARD 17)
endif()
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
option(CADACLYSM_NO_EXCEPTIONS "Build everything here with exceptions off" OFF)

if(MSVC)
  add_compile_options(/W4 /WX /permissive- /utf-8)
  if(CADACLYSM_NO_EXCEPTIONS)
    add_compile_options(/EHs-c-)
    add_compile_definitions(_HAS_EXCEPTIONS=0)
  else()
    add_compile_options(/EHsc)
  endif()
else()
  add_compile_options(-Wall -Wextra -Wpedantic -Werror)
  if(CADACLYSM_NO_EXCEPTIONS)
    add_compile_options(-fno-exceptions)
  endif()
endif()

enable_testing()
set(CADACLYSM_CPP_INCLUDE "${CMAKE_CURRENT_SOURCE_DIR}/include")

add_executable(cadaclysm_result_test tests/result_test.cpp)
target_include_directories(cadaclysm_result_test PRIVATE "${CADACLYSM_CPP_INCLUDE}")
add_test(NAME result COMMAND cadaclysm_result_test)

# Each header compiles on its own, in its own translation unit.
add_library(cadaclysm_header_result OBJECT tests/include_result.cpp)
target_include_directories(cadaclysm_header_result PRIVATE "${CADACLYSM_CPP_INCLUDE}")

# ---- against the built libraries ------------------------------------------------------
set(CADACLYSM_LIBRARY_DIR "" CACHE PATH
    "A cargo target directory holding the library CADACLYSM_FLAVOUR names (e.g. target/release)")
set(_cadaclysm_sample "${CMAKE_CURRENT_SOURCE_DIR}/../../../../samples/cube.scad")
if(NOT EXISTS "${_cadaclysm_sample}")  # the SDK layout: cpp/ sits beside samples/
  set(_cadaclysm_sample "${CMAKE_CURRENT_SOURCE_DIR}/../samples/cube.scad")
endif()
if(NOT EXISTS "${_cadaclysm_sample}")
  set(_cadaclysm_sample "")
endif()
set(CADACLYSM_SAMPLE "${_cadaclysm_sample}" CACHE FILEPATH "The file the smoke opens")
set(CADACLYSM_LICENSE "" CACHE FILEPATH "A license file for the smoke, or empty")

if(CADACLYSM_LIBRARY_DIR)
  if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../../include/cadaclysm.h")
    set(_cadaclysm_c_headers "${CMAKE_CURRENT_SOURCE_DIR}/../../include"
                             "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-lib/include"
                             "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-blacksmith-capi/include"
                             "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-view-capi/include")
  else()  # the SDK repository: cpp/ sits beside include/, which holds cadaclysm_view.h and
          # cadaclysm_flavour.h too
    set(_cadaclysm_c_headers "${CMAKE_CURRENT_SOURCE_DIR}/../include")
  endif()
  set(CADACLYSM_INCLUDE_DIRS "${CADACLYSM_CPP_INCLUDE}" ${_cadaclysm_c_headers})
  include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/cadaclysmConfig.cmake")
  find_package(Threads REQUIRED)

  add_library(cadaclysm_header_reader OBJECT tests/include_reader.cpp)
  target_link_libraries(cadaclysm_header_reader PRIVATE cadaclysm::reader)

  # Scene::links() / joints(): the mechanism facts against samples/mechanism.stp,
  # found beside whichever sample CADACLYSM_SAMPLE names.
  if(CADACLYSM_SAMPLE)
    add_executable(cadaclysm_kinematics_test tests/kinematics_test.cpp)
    target_link_libraries(cadaclysm_kinematics_test PRIVATE cadaclysm::reader)
    add_custom_command(TARGET cadaclysm_kinematics_test POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE_DIR:cadaclysm_kinematics_test>")
    add_test(NAME kinematics COMMAND cadaclysm_kinematics_test "${CADACLYSM_SAMPLE}")

    # Scene::pmi(): the PMI facts against samples/pmi-block.stp, beside the same sample.
    add_executable(cadaclysm_pmi_test tests/pmi_test.cpp)
    target_link_libraries(cadaclysm_pmi_test PRIVATE cadaclysm::reader)
    add_custom_command(TARGET cadaclysm_pmi_test POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE_DIR:cadaclysm_pmi_test>")
    add_test(NAME pmi COMMAND cadaclysm_pmi_test "${CADACLYSM_SAMPLE}")
    # Node::material, Scene::image_count / image: samples/textured-quad.glb, beside the
    # sample, and the sample itself (cube.scad: no material, no image).
    get_filename_component(_cadaclysm_sample_dir "${CADACLYSM_SAMPLE}" DIRECTORY)
    add_executable(cadaclysm_material_test tests/material_test.cpp)
    target_link_libraries(cadaclysm_material_test PRIVATE cadaclysm::reader)
    add_custom_command(TARGET cadaclysm_material_test POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE_DIR:cadaclysm_material_test>")
    add_test(NAME material COMMAND cadaclysm_material_test
             "${_cadaclysm_sample_dir}/textured-quad.glb" "${CADACLYSM_SAMPLE}")
  endif()

  # Node::lightmap_uvs over a STEP with faces (mechanism.stp has none); skipped when absent.
  set(_cadaclysm_faced "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-acis/tests/fixtures/fusion/rhino-fillet-mixed-radii.stp")
  if(NOT EXISTS "${_cadaclysm_faced}")
    set(_cadaclysm_faced "-")
  endif()
  add_executable(cadaclysm_lightmap_test tests/lightmap_test.cpp)
  target_link_libraries(cadaclysm_lightmap_test PRIVATE cadaclysm::reader)
  add_custom_command(TARGET cadaclysm_lightmap_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE_DIR:cadaclysm_lightmap_test>")
  add_test(NAME lightmap COMMAND cadaclysm_lightmap_test "${_cadaclysm_faced}")

  # A transmit file opened by path: its node's name, colour and triangles; skipped without a crates/ tree; a missing fixture fails.
  set(_cadaclysm_transmit "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-parasolid/tests/fixtures/made/named-box.x_b")
  if(NOT IS_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-acis")  # an SDK checkout: no crates/
    set(_cadaclysm_transmit "-")
  endif()
  add_executable(cadaclysm_transmit_test tests/transmit_test.cpp)
  target_link_libraries(cadaclysm_transmit_test PRIVATE cadaclysm::reader)
  add_custom_command(TARGET cadaclysm_transmit_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE_DIR:cadaclysm_transmit_test>")
  add_test(NAME transmit COMMAND cadaclysm_transmit_test "${_cadaclysm_transmit}")

  # view_loader.h alone: the search, its messages, the camera maths and the PNG writer,
  # and cvl_draw_object/cvl_pick over a table of fakes; cvl_open over a stand-in library
  # that answers zero. No view library and no GPU; the build directory is the empty place
  # it searches.
  add_library(cadaclysm_view_loader_fake SHARED tests/view_loader_fake.cpp)
  target_include_directories(cadaclysm_view_loader_fake PRIVATE ${CADACLYSM_INCLUDE_DIRS})
  add_executable(cadaclysm_view_loader_test tests/view_loader_test.cpp)
  target_include_directories(cadaclysm_view_loader_test PRIVATE ${CADACLYSM_INCLUDE_DIRS})
  target_link_libraries(cadaclysm_view_loader_test PRIVATE ${CMAKE_DL_LIBS})
  add_dependencies(cadaclysm_view_loader_test cadaclysm_view_loader_fake)
  add_test(NAME view_loader COMMAND cadaclysm_view_loader_test "${CMAKE_CURRENT_BINARY_DIR}"
                                    "$<TARGET_FILE:cadaclysm_view_loader_fake>")

  # cadaclysm::flavour()/features() and blacksmith::flavour()/features(): the linked library
  # answers for itself, the separate pair as "reader"/"kernel" with no features.
  add_executable(cadaclysm_flavour_test tests/flavour_test.cpp)
  set(_cadaclysm_flavour_files "$<TARGET_FILE:cadaclysm::reader>")
  if(cadaclysm_FLAVOUR STREQUAL "formats")
    target_link_libraries(cadaclysm_flavour_test PRIVATE cadaclysm::reader)
    target_compile_definitions(cadaclysm_flavour_test PRIVATE CADACLYSM_FLAVOUR_TEST_FORMATS)
  else()
    target_link_libraries(cadaclysm_flavour_test PRIVATE cadaclysm::blacksmith)
    list(APPEND _cadaclysm_flavour_files "$<TARGET_FILE:cadaclysm::blacksmith>")
  endif()
  add_custom_command(TARGET cadaclysm_flavour_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            ${_cadaclysm_flavour_files} "$<TARGET_FILE_DIR:cadaclysm_flavour_test>")
  add_test(NAME flavour COMMAND cadaclysm_flavour_test ${cadaclysm_FLAVOUR})

  # The configuration's refusals, generated in a project of their own (tests/refuse): an
  # unknown flavour (the 0.16 names reader and kernel-reader among them) stops at the include;
  # under formats, linking cadaclysm::blacksmith fails
  # to generate, naming the missing kernel.
  set(_cadaclysm_refuse
    "${CMAKE_COMMAND}" -S "${CMAKE_CURRENT_SOURCE_DIR}/tests/refuse" -G "${CMAKE_GENERATOR}"
    "-DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER}" "-DCADACLYSM_LIBRARY_DIR=${CADACLYSM_LIBRARY_DIR}")
  add_test(NAME flavour_unknown COMMAND ${_cadaclysm_refuse}
           -B "${CMAKE_CURRENT_BINARY_DIR}/refuse-unknown" -DCADACLYSM_FLAVOUR=bogus)
  set_tests_properties(flavour_unknown PROPERTIES PASS_REGULAR_EXPRESSION
    "CADACLYSM_FLAVOUR must be full, kernel, formats or separate")
  foreach(_cadaclysm_old reader kernel-reader)
    add_test(NAME flavour_${_cadaclysm_old}_refused COMMAND ${_cadaclysm_refuse}
             -B "${CMAKE_CURRENT_BINARY_DIR}/refuse-${_cadaclysm_old}" -DCADACLYSM_FLAVOUR=${_cadaclysm_old})
    set_tests_properties(flavour_${_cadaclysm_old}_refused PROPERTIES PASS_REGULAR_EXPRESSION
      "CADACLYSM_FLAVOUR must be full, kernel, formats or separate")
  endforeach()
  if(cadaclysm_FLAVOUR STREQUAL "formats")
    add_test(NAME flavour_formats_has_no_kernel COMMAND ${_cadaclysm_refuse}
             -B "${CMAKE_CURRENT_BINARY_DIR}/refuse-formats" -DCADACLYSM_FLAVOUR=formats)
    set_tests_properties(flavour_formats_has_no_kernel PROPERTIES PASS_REGULAR_EXPRESSION
      "cadaclysm::the_formats_flavour_has_no_kernel__configure_with_CADACLYSM_FLAVOUR_full")
  endif()

  # Everything below links the kernel, which the formats flavour does not have.
  if(cadaclysm_FLAVOUR STREQUAL "formats")
    return()
  endif()

  # The smoke twice: checked (the stale-view traps run) and unchecked (the release
  # layout of every class compiles and passes the same scenario).
  function(cadaclysm_smoke name checked)
    add_executable(${name} smoke.cpp)
    target_compile_definitions(${name} PRIVATE CADACLYSM_CHECKED=${checked})
    target_link_libraries(${name} PRIVATE cadaclysm::blacksmith Threads::Threads)
    # Windows finds a DLL beside the executable; elsewhere this is harmless.
    add_custom_command(TARGET ${name} POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
              "$<TARGET_FILE_DIR:${name}>")
    if(CADACLYSM_SAMPLE)
      add_test(NAME ${name} COMMAND ${name} "${CADACLYSM_SAMPLE}" ${CADACLYSM_LICENSE})
    endif()
  endfunction()
  cadaclysm_smoke(cadaclysm_smoke 1)
  cadaclysm_smoke(cadaclysm_smoke_fast 0)

  # The FEM records over rows built by hand: the branches no fixture in this repo
  # reaches. It calls nothing in either library, but it includes both headers, so it
  # links them as the header tests do and takes the DLLs beside it.
  add_executable(cadaclysm_fem_test tests/fem_test.cpp)
  target_link_libraries(cadaclysm_fem_test PRIVATE cadaclysm::blacksmith)
  add_custom_command(TARGET cadaclysm_fem_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_fem_test>")
  add_test(NAME fem_records COMMAND cadaclysm_fem_test)

  # Assembly, Solid::named and Solid::name, over _shared_assembly()'s shape -- needs a
  # license, as the smoke does, but no sample file.
  add_executable(cadaclysm_assembly_test tests/assembly_test.cpp)
  target_link_libraries(cadaclysm_assembly_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_assembly_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_assembly_test>")
  add_test(NAME assembly COMMAND cadaclysm_assembly_test ${CADACLYSM_LICENSE})

  # Assembly::link/Assembly::joint, at parity with the Python reference's _mechanism()
  # and its two mechanism tests -- see Node's blacksmith.test.js and Rust's mod tests for
  # the same facts worked out. Needs a license, no sample file.
  add_executable(cadaclysm_mechanism_test tests/mechanism_test.cpp)
  target_link_libraries(cadaclysm_mechanism_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_mechanism_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_mechanism_test>")
  add_test(NAME mechanism COMMAND cadaclysm_mechanism_test ${CADACLYSM_LICENSE})

  # Assembly::pair/state/base and pair_freedom_count, at parity with the Python
  # reference's _paired() and its tests -- see Node's blacksmith.test.js and Rust's mod
  # tests for the same facts worked out. Needs a license, no sample file.
  add_executable(cadaclysm_pair_test tests/pair_test.cpp)
  target_link_libraries(cadaclysm_pair_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_pair_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_pair_test>")
  add_test(NAME pair COMMAND cadaclysm_pair_test ${CADACLYSM_LICENSE})

  # Subd, SubdMesh and SubdReport over the cadaclysm_blacksmith_subd_* calls, at parity with the
  # Python reference's test_subd_* tests (The Kiln, plan 2b). Needs a license, no sample file;
  # the STEP read-back opens the reader, which the copy step below stages beside it.
  add_executable(cadaclysm_subd_test tests/subd_test.cpp)
  target_link_libraries(cadaclysm_subd_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_subd_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_subd_test>")
  add_test(NAME subd COMMAND cadaclysm_subd_test ${CADACLYSM_LICENSE})

  # Sketch, SolveReport, Dof and PartDof over the cadaclysm_blacksmith_sketch_* calls, at parity
  # with the Python reference's test_a_sketch_* tests (sketch-constraints plan 4). Needs a license,
  # no sample file.
  add_executable(cadaclysm_sketch_test tests/sketch_test.cpp)
  target_link_libraries(cadaclysm_sketch_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_sketch_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_sketch_test>")
  add_test(NAME sketch COMMAND cadaclysm_sketch_test ${CADACLYSM_LICENSE})

  # Sketch part 2: smooth/translated/rotated, add_polygon_at, chamfer, patterns, auto_constrain, at
  # parity with the Python reference's part 2 sketch tests. Needs a license, no sample file.
  add_executable(cadaclysm_sketch2_test tests/sketch2_test.cpp)
  target_link_libraries(cadaclysm_sketch2_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_sketch2_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_sketch2_test>")
  add_test(NAME sketch2 COMMAND cadaclysm_sketch2_test ${CADACLYSM_LICENSE})

  # Solid::face_round_radius/face_chamfer_distance/edge_beziers/isocurve_beziers and mesh_file, at
  # parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_solid_drawing_test tests/solid_drawing_test.cpp)
  target_link_libraries(cadaclysm_solid_drawing_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_solid_drawing_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_solid_drawing_test>")
  add_test(NAME solid_drawing COMMAND cadaclysm_solid_drawing_test ${CADACLYSM_LICENSE})
  # Profile::polyline/arc/arc_through/ellipse/from_beziers/beziers/loops/chain_order, at parity
  # with the Python reference's sketch-curve tests. Needs a license, no sample file.
  add_executable(cadaclysm_curves_test tests/curves_test.cpp)
  target_link_libraries(cadaclysm_curves_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_curves_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_curves_test>")
  add_test(NAME curves COMMAND cadaclysm_curves_test ${CADACLYSM_LICENSE})

  # The oriented box, edge and profile lengths, containment (one-shot and Classifier) and
  # closest points, at parity with the Python reference's measure tests. Needs a license, no
  # sample file.
  add_executable(cadaclysm_measure_test tests/measure_test.cpp)
  target_link_libraries(cadaclysm_measure_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_measure_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_measure_test>")
  add_test(NAME measure COMMAND cadaclysm_measure_test ${CADACLYSM_LICENSE})

  # Closest point from a point: a solid's, a projector's, one face's, one edge's and a NURBS
  # curve's, at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_closest_point_test tests/closest_point_test.cpp)
  target_link_libraries(cadaclysm_closest_point_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_closest_point_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_closest_point_test>")
  add_test(NAME closest_point COMMAND cadaclysm_closest_point_test ${CADACLYSM_LICENSE})

  # Closest points from a curve: to a point within reach, to another curve, to a solid and a
  # projector, and the nearest object of a mixed list, at parity with the Python reference's tests.
  # Needs a license, no sample file.
  add_executable(cadaclysm_curve_closest_test tests/curve_closest_test.cpp)
  target_link_libraries(cadaclysm_curve_closest_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_curve_closest_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_curve_closest_test>")
  add_test(NAME curve_closest COMMAND cadaclysm_curve_closest_test ${CADACLYSM_LICENSE})

  # Closest points against a triangle mesh: a face, a shared edge and a vertex foot in closed form,
  # a line through a tetrahedron, the max distance, a solid's measuring mesh and the nearest object,
  # at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_mesh_closest_test tests/mesh_closest_test.cpp)
  target_link_libraries(cadaclysm_mesh_closest_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_mesh_closest_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_mesh_closest_test>")
  add_test(NAME mesh_closest COMMAND cadaclysm_mesh_closest_test ${CADACLYSM_LICENSE})

  # Mesh repair: an open cube checked, filled, repaired, shelled and smoothed, two crossing
  # triangles' self-intersection and the refusals, at parity with the other wrappers' tests.
  # Needs a license, no sample file.
  add_executable(cadaclysm_mesh_repair_test tests/mesh_repair_test.cpp)
  target_link_libraries(cadaclysm_mesh_repair_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_mesh_repair_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_mesh_repair_test>")
  add_test(NAME mesh_repair COMMAND cadaclysm_mesh_repair_test ${CADACLYSM_LICENSE})

  # A triangle mesh made a B-rep: a unit cube merged and faceted, less a triangle an open shell,
  # the refusals, and a STEP cube's node read back through the reader's mesh, at parity with the
  # Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_from_mesh_test tests/from_mesh_test.cpp)
  target_link_libraries(cadaclysm_from_mesh_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_from_mesh_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_from_mesh_test>")
  add_test(NAME from_mesh COMMAND cadaclysm_from_mesh_test ${CADACLYSM_LICENSE})

  # Point, edge and face queries: a point on a face or an edge, edge convexity, tangent chains,
  # angles, the smallest radius and a profile's area properties in closed form, at parity with
  # the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_inspect_test tests/inspect_test.cpp)
  target_link_libraries(cadaclysm_inspect_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_inspect_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_inspect_test>")
  add_test(NAME inspect COMMAND cadaclysm_inspect_test ${CADACLYSM_LICENSE})

  # Topology (shells, loops, coedges, flags) and the B-rep builder (faces, edges and wires from
  # curves, solids from faces), at parity with the Python reference's topology_builder test.
  # Needs a license, no sample file.
  add_executable(cadaclysm_topology_builder_test tests/topology_builder_test.cpp)
  target_link_libraries(cadaclysm_topology_builder_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_topology_builder_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_topology_builder_test>")
  add_test(NAME topology_builder COMMAND cadaclysm_topology_builder_test ${CADACLYSM_LICENSE})

  # Typed attributes on every holder, topology walks and collections, concavity at a parameter,
  # face coincidence, mesh topology and the new query steps, at parity with the C ABI's
  # topology_walk_abi test. Needs a license, no sample file.
  add_executable(cadaclysm_topology_walk_test tests/topology_walk_test.cpp)
  target_link_libraries(cadaclysm_topology_walk_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_topology_walk_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_topology_walk_test>")
  add_test(NAME topology_walk COMMAND cadaclysm_topology_walk_test ${CADACLYSM_LICENSE})

  # Closest points against an untrimmed NURBS surface: the flat sheet's interior, edge and corner
  # feet in closed form, a line through it and a line beside its edge, the max distance, a solid's
  # face surface, a surface's sheet and the nearest object, at parity with the Python reference's
  # tests. Needs a license, no sample file.
  add_executable(cadaclysm_surface_closest_test tests/surface_closest_test.cpp)
  target_link_libraries(cadaclysm_surface_closest_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_surface_closest_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_surface_closest_test>")
  add_test(NAME surface_closest COMMAND cadaclysm_surface_closest_test ${CADACLYSM_LICENSE})

  # The NURBS toolbox: knots inserted, refined and removed, reparametrised, non-rational,
  # compatible, uniform and periodic curves, Greville abscissae, matching directions, the mean
  # curve and conic kinds; a Hermite surface with its net edits, second derivatives and a
  # cylinder's curvature, at parity with the other wrappers' smokes. Needs a license, no sample.
  add_executable(cadaclysm_nurbs_toolbox_test tests/nurbs_toolbox_test.cpp)
  target_link_libraries(cadaclysm_nurbs_toolbox_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_nurbs_toolbox_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_nurbs_toolbox_test>")
  add_test(NAME nurbs_toolbox COMMAND cadaclysm_nurbs_toolbox_test ${CADACLYSM_LICENSE})

  # Point at length, divide by count and divide by length on edges and a profile's outer loop,
  # at parity with the Python reference's arc-length tests. Needs a license, no sample file.
  add_executable(cadaclysm_arc_length_test tests/arc_length_test.cpp)
  target_link_libraries(cadaclysm_arc_length_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_arc_length_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_arc_length_test>")
  add_test(NAME arc_length COMMAND cadaclysm_arc_length_test ${CADACLYSM_LICENSE})

  # NurbsCurve, Curvature and to_nurbs() on the curve values, at parity with the Python reference's
  # NurbsCurve tests. No sample file.
  add_executable(cadaclysm_nurbs_curve_test tests/nurbs_curve_test.cpp)
  target_link_libraries(cadaclysm_nurbs_curve_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_nurbs_curve_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_nurbs_curve_test>")
  add_test(NAME nurbs_curve COMMAND cadaclysm_nurbs_curve_test ${CADACLYSM_LICENSE})

  # Curves as objects: a helix, lengths by fraction, equidistant and as-contour division, a
  # line's length mass, a box face's trimmed isocurve and a box's section and contour curves,
  # at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_curve_objects_test tests/curve_objects_test.cpp)
  target_link_libraries(cadaclysm_curve_objects_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_curve_objects_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_curve_objects_test>")
  add_test(NAME curve_objects COMMAND cadaclysm_curve_objects_test ${CADACLYSM_LICENSE})

  # Composite curves and wire projection: a chain of lines walked as one curve, a rim piped round,
  # a line projected onto a box and across a cylinder's wall, at parity with the Python
  # reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_composite_curve_test tests/composite_curve_test.cpp)
  target_link_libraries(cadaclysm_composite_curve_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_composite_curve_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_composite_curve_test>")
  add_test(NAME composite_curve COMMAND cadaclysm_composite_curve_test ${CADACLYSM_LICENSE})

  # Sheets from curves (loft_curves ... join_sheets) and their records, at parity with the Python
  # reference's tests. No sample file.
  add_executable(cadaclysm_curve_sheets_test tests/curve_sheets_test.cpp)
  target_link_libraries(cadaclysm_curve_sheets_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_curve_sheets_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_curve_sheets_test>")
  add_test(NAME curve_sheets COMMAND cadaclysm_curve_sheets_test ${CADACLYSM_LICENSE})

  # Surface continuity (the guided patch, matched lofts and networks, face curvature, slope,
  # deviation, tangent plane at an edge, dk/ds), at parity with the Python reference's tests.
  add_executable(cadaclysm_surface_continuity_test tests/surface_continuity_test.cpp)
  target_link_libraries(cadaclysm_surface_continuity_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_surface_continuity_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_surface_continuity_test>")
  add_test(NAME surface_continuity COMMAND cadaclysm_surface_continuity_test ${CADACLYSM_LICENSE})

  # Threads: the size table, modelled and cosmetic threads and the tapped hole, at parity with the
  # Python reference's tests. Its own test because each modelled thread takes a minute or two.
  add_executable(cadaclysm_threads_test tests/threads_test.cpp)
  target_link_libraries(cadaclysm_threads_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_threads_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_threads_test>")
  add_test(NAME threads COMMAND cadaclysm_threads_test ${CADACLYSM_LICENSE})
  # About seven minutes alone on a desktop: past the ten-minute --timeout a loaded runner gives.
  set_tests_properties(threads PROPERTIES TIMEOUT 1800)

  # Draft: faces drafted about a neutral plane, one way and both, the angle at a point and a
  # body's analysis, at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_draft_test tests/draft_test.cpp)
  target_link_libraries(cadaclysm_draft_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_draft_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_draft_test>")
  add_test(NAME draft COMMAND cadaclysm_draft_test ${CADACLYSM_LICENSE})

  # Queries: the builder, its canonical JSON, the cross-wrapper fixture (query_fixture.json, in the
  # kernel's C ABI tests; the test is left out where that file is not beside this one), the
  # terminals' words, the verbs that take a query, and the removals. Needs a license.
  set(_cadaclysm_query_fixture "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-blacksmith-capi/tests/query_fixture.json")
  if(EXISTS "${_cadaclysm_query_fixture}")
    add_executable(cadaclysm_query_test tests/query_test.cpp)
    target_link_libraries(cadaclysm_query_test PRIVATE cadaclysm::blacksmith Threads::Threads)
    add_custom_command(TARGET cadaclysm_query_test POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
              "$<TARGET_FILE_DIR:cadaclysm_query_test>")
    add_test(NAME query COMMAND cadaclysm_query_test "${_cadaclysm_query_fixture}" ${CADACLYSM_LICENSE})
    else()
    message(STATUS "query test skipped: ${_cadaclysm_query_fixture} not found")
  endif()

  # The parting-line tools: a face's exact area, a surface's third derivatives and curvature
  # rates, split edges, isoclines and the split along them, and body draft, at parity with the
  # Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_parting_test tests/parting_test.cpp)
  target_link_libraries(cadaclysm_parting_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_parting_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_parting_test>")
  add_test(NAME parting COMMAND cadaclysm_parting_test ${CADACLYSM_LICENSE})

  # A face set's and an edge set's mass properties: a cylinder's wall as a thin shell and its
  # rims as a wire, at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_faces_mass_test tests/faces_mass_test.cpp)
  target_link_libraries(cadaclysm_faces_mass_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_faces_mass_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_faces_mass_test>")
  add_test(NAME faces_mass COMMAND cadaclysm_faces_mass_test ${CADACLYSM_LICENSE})

  # Shell with a thickness per face: a block opened at the top, its floor thicker than its walls,
  # at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_shell_varied_test tests/shell_varied_test.cpp)
  target_link_libraries(cadaclysm_shell_varied_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_shell_varied_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_shell_varied_test>")
  add_test(NAME shell_varied COMMAND cadaclysm_shell_varied_test ${CADACLYSM_LICENSE})

  # Emboss, wrap, indent, hole stacks and multi-start threads: a square embossed on a can and a
  # line wrapped onto it, a ball indenting a plate, a hole with a far-side counterbore, a
  # two-start M10, at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_emboss_test tests/emboss_test.cpp)
  target_link_libraries(cadaclysm_emboss_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_emboss_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_emboss_test>")
  add_test(NAME emboss COMMAND cadaclysm_emboss_test ${CADACLYSM_LICENSE})

  # Topology operations: glue, a compsolid and its cells, curves against a solid, a periodic cell
  # and its repeat, mixed solid x sheet booleans and the fuzzy value, at parity with the Python
  # reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_topology_ops_test tests/topology_ops_test.cpp)
  target_link_libraries(cadaclysm_topology_ops_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_topology_ops_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_topology_ops_test>")
  add_test(NAME topology_ops COMMAND cadaclysm_topology_ops_test ${CADACLYSM_LICENSE})

  # Modelling extras: flip, two-distance and angle chamfers, tolerance reset, booleans over lists
  # and the minimal box, at parity with the Python reference's tests. Needs a license, no sample
  # file.
  add_executable(cadaclysm_modelling_extras_test tests/modelling_extras_test.cpp)
  target_link_libraries(cadaclysm_modelling_extras_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_modelling_extras_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_modelling_extras_test>")
  add_test(NAME modelling_extras COMMAND cadaclysm_modelling_extras_test ${CADACLYSM_LICENSE})

  # Curve and mesh extras: the ellipsoid, the Hermite spline, torsion, rotation-minimising frames
  # and a bare mesh's measures, at parity with the Python reference's tests. Needs a license, no
  # sample file.
  add_executable(cadaclysm_curve_mesh_extras_test tests/curve_mesh_extras_test.cpp)
  target_link_libraries(cadaclysm_curve_mesh_extras_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_curve_mesh_extras_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_curve_mesh_extras_test>")
  add_test(NAME curve_mesh_extras COMMAND cadaclysm_curve_mesh_extras_test ${CADACLYSM_LICENSE})

  # Sheet metal and unroll: a tray flanged, read, laid flat, drawn and folded back, a cylinder
  # unrolled, at parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_sheet_metal_test tests/sheet_metal_test.cpp)
  target_link_libraries(cadaclysm_sheet_metal_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_sheet_metal_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_sheet_metal_test>")
  add_test(NAME sheet_metal COMMAND cadaclysm_sheet_metal_test ${CADACLYSM_LICENSE})

  # Drawing views, dimensions and the hole table on a Page, at parity with the Python reference's
  # tests. Needs a license, no sample file.
  add_executable(cadaclysm_drawing_views_test tests/drawing_views_test.cpp)
  target_link_libraries(cadaclysm_drawing_views_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_drawing_views_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_drawing_views_test>")
  add_test(NAME drawing_views COMMAND cadaclysm_drawing_views_test ${CADACLYSM_LICENSE})

  # Drawing sheets: paper and title block, layers, annotations, a revision table, a parts list
  # and PDF, at parity with the Python reference's test. Needs a license, no sample file.
  add_executable(cadaclysm_drawing_completion_test tests/drawing_completion_test.cpp)
  target_link_libraries(cadaclysm_drawing_completion_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_drawing_completion_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_drawing_completion_test>")
  add_test(NAME drawing_completion COMMAND cadaclysm_drawing_completion_test ${CADACLYSM_LICENSE})

  # Frames and weldments: the section table, a table top frame mitred and butted, its cut list,
  # welds, a gusset, an end cap and a weld bead, at parity with the Python reference's tests.
  # Needs a license, no sample file.
  add_executable(cadaclysm_weldment_test tests/weldment_test.cpp)
  target_link_libraries(cadaclysm_weldment_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_weldment_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_weldment_test>")
  add_test(NAME weldment COMMAND cadaclysm_weldment_test ${CADACLYSM_LICENSE})

  # Pin-slot joints, joint inference and exploded views, at parity with the Python reference's
  # tests. Needs a license, no sample file.
  add_executable(cadaclysm_mechanisms_plus_test tests/mechanisms_plus_test.cpp)
  target_link_libraries(cadaclysm_mechanisms_plus_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_mechanisms_plus_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_mechanisms_plus_test>")
  add_test(NAME mechanisms_plus COMMAND cadaclysm_mechanisms_plus_test ${CADACLYSM_LICENSE})

  # Structure systems, 2D nesting and mesh silhouettes: a portal frame's corner table and its
  # butt, square and end-cap rules, rectangles nested by hand count, a part dropped into a hole,
  # a cube's silhouette along its diagonal, at parity with the Python reference's tests. Needs a
  # license, no sample file.
  add_executable(cadaclysm_structure_nest_silhouette_test tests/structure_nest_silhouette_test.cpp)
  target_link_libraries(cadaclysm_structure_nest_silhouette_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_structure_nest_silhouette_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_structure_nest_silhouette_test>")
  add_test(NAME structure_nest_silhouette COMMAND cadaclysm_structure_nest_silhouette_test ${CADACLYSM_LICENSE})

  # The 2D profile toolkit: booleans, regions, containment, relationship, deviation, offset
  # corner and end styles, polyline tools, at parity with the Python reference's tests. Needs a
  # license, no sample file.
  add_executable(cadaclysm_profile_toolkit_test tests/profile_toolkit_test.cpp)
  target_link_libraries(cadaclysm_profile_toolkit_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_profile_toolkit_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_profile_toolkit_test>")
  add_test(NAME profile_toolkit COMMAND cadaclysm_profile_toolkit_test ${CADACLYSM_LICENSE})

  # Hatches as values: Profile::hatch, Hatch, Page::add_hatch_value and the sketch's region and
  # boundary hatches, at parity with the Python reference's hatch pins. The Rhino sample lives in
  # the repository, which the SDK does not carry: the test skips it where the manifest beside it
  # is missing.
  add_executable(cadaclysm_hatch_test tests/hatch_test.cpp)
  target_link_libraries(cadaclysm_hatch_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  target_compile_definitions(cadaclysm_hatch_test PRIVATE
    CADACLYSM_HATCHES_3DM="${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-rhino3dm/tests/models/hatches.3dm"
    CADACLYSM_REPO_MANIFEST="${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-rhino3dm/Cargo.toml")
  add_custom_command(TARGET cadaclysm_hatch_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_hatch_test>")
  add_test(NAME hatch COMMAND cadaclysm_hatch_test ${CADACLYSM_LICENSE})

  # Planar constructions: the 2D spline through and fitted to points, the medial axis, the draft
  # sheet and the evolved solid, at parity with the Python reference's tests. Needs a license, no
  # sample file.
  add_executable(cadaclysm_planar_constructions_test tests/planar_constructions_test.cpp)
  target_link_libraries(cadaclysm_planar_constructions_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_planar_constructions_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_planar_constructions_test>")
  add_test(NAME planar_constructions COMMAND cadaclysm_planar_constructions_test ${CADACLYSM_LICENSE})

  # Feature extents: extrude, revolve and sweep features ending up to next, on a face, at a vertex
  # and on a plane, with thin walls, at parity with the Python reference's test_feature_extents.
  # Needs a license, no sample file.
  add_executable(cadaclysm_feature_extents_test tests/feature_extents_test.cpp)
  target_link_libraries(cadaclysm_feature_extents_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_feature_extents_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_feature_extents_test>")
  add_test(NAME feature_extents COMMAND cadaclysm_feature_extents_test ${CADACLYSM_LICENSE})

  # Gear profiles: involute and cycloidal gears and the involute centre distance, at parity with
  # the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_gears_test tests/gears_test.cpp)
  target_link_libraries(cadaclysm_gears_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_gears_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_gears_test>")
  add_test(NAME gears COMMAND cadaclysm_gears_test ${CADACLYSM_LICENSE})

  # NACA airfoils: parse, points, spline and profile, at parity with the Python reference's
  # tests. Needs a license, no sample file.
  add_executable(cadaclysm_naca_test tests/naca_test.cpp)
  target_link_libraries(cadaclysm_naca_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_naca_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_naca_test>")
  add_test(NAME naca COMMAND cadaclysm_naca_test ${CADACLYSM_LICENSE})

  # Equation-driven curves: NurbsCurve::from_equation, Profile::equation and
  # Sketch::add_equation_curve_at, at parity with the Python reference's tests. Needs a license,
  # no sample file.
  add_executable(cadaclysm_equation_curves_test tests/equation_curves_test.cpp)
  target_link_libraries(cadaclysm_equation_curves_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_equation_curves_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_equation_curves_test>")
  add_test(NAME equation_curves COMMAND cadaclysm_equation_curves_test ${CADACLYSM_LICENSE})

  # Equation surfaces and solids, implicit fields and lattice infill: NurbsSurface::from_equation,
  # Solid::from_equation / from_height / from_implicit, TriangleMesh::from_implicit and
  # Solid::lattice_infill, at parity with the Python reference's tests. Needs a license, no
  # sample file.
  add_executable(cadaclysm_equation_solids_test tests/equation_solids_test.cpp)
  target_link_libraries(cadaclysm_equation_solids_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_equation_solids_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_equation_solids_test>")
  add_test(NAME equation_solids COMMAND cadaclysm_equation_solids_test ${CADACLYSM_LICENSE})

  # The planar contact solver, contact_settle, at parity with the Python reference's tests.
  # Needs a license, no sample file.
  add_executable(cadaclysm_settle_test tests/settle_test.cpp)
  target_link_libraries(cadaclysm_settle_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_settle_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_settle_test>")
  add_test(NAME settle COMMAND cadaclysm_settle_test ${CADACLYSM_LICENSE})

  # PolygonSet: booleans, buffers, measures, questions and the way to and from profiles, at
  # parity with the Python reference's test_polygon_set_* tests. No sample file.
  add_executable(cadaclysm_polygon_set_test tests/polygon_set_test.cpp)
  target_link_libraries(cadaclysm_polygon_set_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_polygon_set_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_polygon_set_test>")
  add_test(NAME polygon_set COMMAND cadaclysm_polygon_set_test ${CADACLYSM_LICENSE})

  # RTree, closest_points and k_neighbors, at parity with the Python reference's R-tree tests.
  # No sample file.
  add_executable(cadaclysm_rtree_test tests/rtree_test.cpp)
  target_link_libraries(cadaclysm_rtree_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_rtree_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_rtree_test>")
  add_test(NAME rtree COMMAND cadaclysm_rtree_test ${CADACLYSM_LICENSE})

  # Collider::clash, the one-shot clash() and the Clash row, at parity with the Python reference's
  # clash tests (clash plan 3). No sample file.
  add_executable(cadaclysm_clash_test tests/clash_test.cpp)
  target_link_libraries(cadaclysm_clash_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_clash_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_clash_test>")
  add_test(NAME clash COMMAND cadaclysm_clash_test ${CADACLYSM_LICENSE})

  # Collider::swept_clash, the one-shot swept_clash() and the SweptClash row, at parity with the
  # Python reference's test_swept_clash_* tests (swept clash plan 2b), and Assembly::parts and
  # Assembly::swept_clash, at parity with its test_assembly_* swept tests (plan 3c). No sample file.
  add_executable(cadaclysm_swept_clash_test tests/swept_clash_test.cpp)
  target_link_libraries(cadaclysm_swept_clash_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_swept_clash_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_swept_clash_test>")
  add_test(NAME swept_clash COMMAND cadaclysm_swept_clash_test ${CADACLYSM_LICENSE})

  # Assembly::mass_properties, Units and Document::rollback/roll_to, at parity with the Python
  # reference's test_assembly_mass_properties_*, test_units_* and test_document_rollback_marker.
  # Needs a license, no sample file.
  add_executable(cadaclysm_mass_units_rollback_test tests/mass_units_rollback_test.cpp)
  target_link_libraries(cadaclysm_mass_units_rollback_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_mass_units_rollback_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_mass_units_rollback_test>")
  add_test(NAME mass_units_rollback COMMAND cadaclysm_mass_units_rollback_test ${CADACLYSM_LICENSE})

  # Solid part properties, Assembly properties and bill of materials, the materials table and
  # Document::materials, at parity with the Python reference's test_part_properties_*,
  # test_assembly_properties_and_bom, test_materials_* and test_document_materials_*. Needs a
  # license, no sample file.
  add_executable(cadaclysm_properties_bom_materials_test tests/properties_bom_materials_test.cpp)
  target_link_libraries(cadaclysm_properties_bom_materials_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_properties_bom_materials_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_properties_bom_materials_test>")
  add_test(NAME properties_bom_materials COMMAND cadaclysm_properties_bom_materials_test ${CADACLYSM_LICENSE})

  # wrap(), Solid::wrapped and mesh_clash(), at parity with the Python reference's wrap and mesh
  # clash tests. No sample file.
  add_executable(cadaclysm_wrap_mesh_clash_test tests/wrap_mesh_clash_test.cpp)
  target_link_libraries(cadaclysm_wrap_mesh_clash_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_wrap_mesh_clash_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_wrap_mesh_clash_test>")
  add_test(NAME wrap_mesh_clash COMMAND cadaclysm_wrap_mesh_clash_test ${CADACLYSM_LICENSE})

  # Face and edge ids, origins, History, attributes and the edge and vertex references, at
  # parity with the Python reference's TestIdentity tests (identity plan C3). No sample file.
  add_executable(cadaclysm_identity_test tests/identity_test.cpp)
  target_link_libraries(cadaclysm_identity_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_identity_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_identity_test>")
  add_test(NAME identity COMMAND cadaclysm_identity_test ${CADACLYSM_LICENSE})

  # Content checksums and memory estimates on solids, curves, surfaces and meshes, with the
  # cross-language pins. No sample file.
  add_executable(cadaclysm_checksum_test tests/checksum_test.cpp)
  target_link_libraries(cadaclysm_checksum_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_checksum_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_checksum_test>")
  add_test(NAME checksum COMMAND cadaclysm_checksum_test ${CADACLYSM_LICENSE})

  # The kernel's thread count: set_thread_count / thread_count, and the same answer on one
  # thread and on every core. No sample file.
  add_executable(cadaclysm_thread_count_test tests/thread_count_test.cpp)
  target_link_libraries(cadaclysm_thread_count_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_thread_count_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_thread_count_test>")
  add_test(NAME thread_count COMMAND cadaclysm_thread_count_test ${CADACLYSM_LICENSE})

  # Solid::pmi and the PMI verbs, at parity with the Python reference's test_pmi_* tests, and
  # Solid::from_node keeping samples/pmi-block.stp's items, beside the same sample.
  if(CADACLYSM_SAMPLE)
    add_executable(cadaclysm_solid_pmi_test tests/solid_pmi_test.cpp)
    target_link_libraries(cadaclysm_solid_pmi_test PRIVATE cadaclysm::blacksmith Threads::Threads)
    add_custom_command(TARGET cadaclysm_solid_pmi_test POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
              "$<TARGET_FILE_DIR:cadaclysm_solid_pmi_test>")
    add_test(NAME solid_pmi COMMAND cadaclysm_solid_pmi_test "${CADACLYSM_SAMPLE}" ${CADACLYSM_LICENSE})
  endif()

  # ThicknessGauge, the Thickness rows, thickness(), mesh_thickness() and Solid::thickness_at_face,
  # at parity with the Python reference's test_thickness_* and test_mesh_thickness_* tests (wall
  # thickness plan 2b). No sample file.
  add_executable(cadaclysm_thickness_test tests/thickness_test.cpp)
  target_link_libraries(cadaclysm_thickness_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_thickness_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_thickness_test>")
  add_test(NAME thickness COMMAND cadaclysm_thickness_test ${CADACLYSM_LICENSE})

  # Transform, Quaternion, Solid::transform / convert_to_nurbs / inexact_trims and the Profile
  # maps, at parity with the Python reference's transform tests (transforms plan A4). No sample
  # file.
  add_executable(cadaclysm_transform_test tests/transform_test.cpp)
  target_link_libraries(cadaclysm_transform_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_transform_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_transform_test>")
  add_test(NAME transform COMMAND cadaclysm_transform_test ${CADACLYSM_LICENSE})

  # Interval, the Frame verbs, the nine values and Curve::value, at parity with the Python
  # reference's value tests (value geometry plan B3). The Rhino records live in the repository,
  # which the SDK does not carry: the test reads both paths at run time, failing on a missing
  # file where the manifest beside it says this is a checkout, skipping with the reason where not.
  add_executable(cadaclysm_values_test tests/values_test.cpp)
  target_link_libraries(cadaclysm_values_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  target_compile_definitions(cadaclysm_values_test PRIVATE
    CADACLYSM_VALUE_VECTORS="${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm/tests/fixtures/rhino/value_vectors.txt"
    CADACLYSM_REPO_MANIFEST="${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm/Cargo.toml")
  add_custom_command(TARGET cadaclysm_values_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_values_test>")
  add_test(NAME values COMMAND cadaclysm_values_test ${CADACLYSM_LICENSE})

  # Solid::health / healed / edge_tolerance and Brep::health / healed / edge_tolerance, at parity
  # with the Python reference's health and healing tests and their two decoder tests. The reader
  # half opens st203-bapl.stp at the repository root, which an SDK checkout does not carry: "-"
  # skips it there.
  set(_cadaclysm_st203 "${CMAKE_CURRENT_SOURCE_DIR}/../../../../st203-bapl.stp")
  if(NOT EXISTS "${_cadaclysm_st203}")
    set(_cadaclysm_st203 "-")
  endif()
  add_executable(cadaclysm_healing_test tests/healing_test.cpp)
  target_link_libraries(cadaclysm_healing_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_healing_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_healing_test>")
  add_test(NAME healing COMMAND cadaclysm_healing_test "${_cadaclysm_st203}" ${CADACLYSM_LICENSE})

  # Solid::recognize and Brep::recognize, at parity with the Python reference's recognition
  # tests and their decoder test. The reader half opens box-union-sphere.3dm from the ACIS
  # crate's fixtures, which an SDK checkout does not carry: "-" skips it there.
  set(_cadaclysm_ball "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-acis/tests/fixtures/rhino/box-union-sphere.3dm")
  if(NOT EXISTS "${_cadaclysm_ball}")
    set(_cadaclysm_ball "-")
  endif()
  add_executable(cadaclysm_recognize_test tests/recognize_test.cpp)
  target_link_libraries(cadaclysm_recognize_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_recognize_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_recognize_test>")
  add_test(NAME recognize COMMAND cadaclysm_recognize_test "${_cadaclysm_ball}" ${CADACLYSM_LICENSE})

  # Solid::restrict_bsplines / convert_to_revolution / process / purge_placement,
  # Assembly::expand / rescale, OpenOptions::heal and open_all baking a scaled placement, at
  # parity with the Python reference's TestShapeCustom. The reader half opens the ACIS crate's
  # Rhino fixtures, which an SDK checkout does not carry: "-" skips it there.
  set(_cadaclysm_rhino "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-acis/tests/fixtures/rhino")
  if(NOT EXISTS "${_cadaclysm_rhino}/box-union-sphere.3dm")
    set(_cadaclysm_rhino "-")
  endif()
  add_executable(cadaclysm_shape_custom_test tests/shape_custom_test.cpp)
  target_link_libraries(cadaclysm_shape_custom_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_shape_custom_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_shape_custom_test>")
  add_test(NAME shape_custom COMMAND cadaclysm_shape_custom_test "${_cadaclysm_rhino}" ${CADACLYSM_LICENSE})

  # Interpolator, Profile::circumscribed_polygon and Solid::merge / regions / region_solid, at
  # parity with the Python reference's interpolator, circumscribed-polygon and merge tests. No
  # sample file.
  add_executable(cadaclysm_interpolator_merge_test tests/interpolator_merge_test.cpp)
  target_link_libraries(cadaclysm_interpolator_merge_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_interpolator_merge_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_interpolator_merge_test>")
  add_test(NAME interpolator_merge COMMAND cadaclysm_interpolator_merge_test ${CADACLYSM_LICENSE})

  # Expression, the kernel's expression language on its own, at parity with the Python
  # reference's test_expression_values_names_and_spans. No sample file.
  add_executable(cadaclysm_expression_test tests/expression_test.cpp)
  target_link_libraries(cadaclysm_expression_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_expression_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_expression_test>")
  add_test(NAME expression COMMAND cadaclysm_expression_test ${CADACLYSM_LICENSE})

  # evaluate_part, a part document evaluated as a part in one call, at parity with the Rust SDK's
  # tests/part.rs and the Python reference's evaluate_part. No sample file.
  add_executable(cadaclysm_part_evaluate_test tests/part_evaluate_test.cpp)
  target_link_libraries(cadaclysm_part_evaluate_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_part_evaluate_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_part_evaluate_test>")
  add_test(NAME part_evaluate COMMAND cadaclysm_part_evaluate_test ${CADACLYSM_LICENSE})

  # Morph (space morphs), at parity with the Python reference's test_morph_*. No sample file.
  add_executable(cadaclysm_morph_test tests/morph_test.cpp)
  target_link_libraries(cadaclysm_morph_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_morph_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_morph_test>")
  add_test(NAME morph COMMAND cadaclysm_morph_test ${CADACLYSM_LICENSE})

  # Animation, AnimationTrack and AnimationChannel, at parity with the Python reference's
  # test_animation_* tests. No sample file.
  add_executable(cadaclysm_animation_test tests/animation_test.cpp)
  target_link_libraries(cadaclysm_animation_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_animation_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_animation_test>")
  add_test(NAME animation COMMAND cadaclysm_animation_test ${CADACLYSM_LICENSE})

  # Assembly::posed over the paired arm, two copies of a bracket and plan 4's gears.
  add_executable(cadaclysm_posed_test tests/posed_test.cpp)
  target_link_libraries(cadaclysm_posed_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_posed_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_posed_test>")
  add_test(NAME posed COMMAND cadaclysm_posed_test ${CADACLYSM_LICENSE})

  # Document over the cadaclysm_blacksmith_document_* and cadaclysm_bim_* calls, at parity with the
  # Python reference's document tests (document plan, 2026-11-06), on the JSON-text shape. Writes
  # two small files in its working directory (the build directory) and removes them.
  add_executable(cadaclysm_document_test tests/document_test.cpp)
  target_link_libraries(cadaclysm_document_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  if(MSVC)  # Document::scope is flagged unreachable (C4702) at /O2 once this test instantiates it
    target_compile_options(cadaclysm_document_test PRIVATE /wd4702)
  endif()
  add_custom_command(TARGET cadaclysm_document_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_document_test>")
  add_test(NAME document COMMAND cadaclysm_document_test ${CADACLYSM_LICENSE})

  # Structured diagnostics: Solid::check_diagnostics, Document::diagnostics and the reader's
  # Scene::diagnostic_entries, at parity with the Python reference's tests. Needs a license, no
  # sample file.
  add_executable(cadaclysm_diagnostics_test tests/diagnostics_test.cpp)
  target_link_libraries(cadaclysm_diagnostics_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_diagnostics_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_diagnostics_test>")
  add_test(NAME diagnostics COMMAND cadaclysm_diagnostics_test ${CADACLYSM_LICENSE})

  # Cancelling a kernel call: Cancel, the heavy calls' `const Cancel&` overloads, Error::cancelled.
  # Built again as C++20 for the std::stop_token overloads by MSVC only: Clang over the MSVC
  # library refuses the header as C++20 (its constexpr std::vector destructor meets vectors of
  # classes declared later, in default arguments). Needs a license, no sample file.
  set(_cadaclysm_cancel_stds 17)
  if(CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
    list(APPEND _cadaclysm_cancel_stds 20)
  endif()
  foreach(_cadaclysm_std IN LISTS _cadaclysm_cancel_stds)
    set(_cadaclysm_cancel cadaclysm_cancel${_cadaclysm_std}_test)
    add_executable(${_cadaclysm_cancel} tests/cancel_test.cpp)
    set_target_properties(${_cadaclysm_cancel} PROPERTIES CXX_STANDARD ${_cadaclysm_std})
    target_link_libraries(${_cadaclysm_cancel} PRIVATE cadaclysm::blacksmith Threads::Threads)
    add_custom_command(TARGET ${_cadaclysm_cancel} POST_BUILD
      COMMAND "${CMAKE_COMMAND}" -E copy_if_different
              "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
              "$<TARGET_FILE_DIR:${_cadaclysm_cancel}>")
    add_test(NAME cancel_cxx${_cadaclysm_std} COMMAND ${_cadaclysm_cancel} ${CADACLYSM_LICENSE})
  endforeach()

  # The forge's general kernel calls: Document::revision/nodes/inputs/readers/probe/
  # result_beziers/meta and Profile::from_pieces/pieces_json/fillet_corner/bounds/reversed, at
  # parity with the Python reference's tests. Needs a license, no sample file.
  add_executable(cadaclysm_forge_kernel_test tests/forge_kernel_test.cpp)
  target_link_libraries(cadaclysm_forge_kernel_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_forge_kernel_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_forge_kernel_test>")
  add_test(NAME forge_kernel COMMAND cadaclysm_forge_kernel_test ${CADACLYSM_LICENSE})
  # to_arcs, offset, section, Tool, Stock and Job over the pocketed block and the plate
  # fixtures, plus face/contour/pocket/drill driven by hand and a closed job's refusal.
  # Needs a license, as assembly does; no sample file.
  add_executable(cadaclysm_blacksmith_cam_test tests/blacksmith_cam_test.cpp)
  target_link_libraries(cadaclysm_blacksmith_cam_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_blacksmith_cam_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_blacksmith_cam_test>")
  add_test(NAME blacksmith_cam COMMAND cadaclysm_blacksmith_cam_test ${CADACLYSM_LICENSE})

  # Both silhouette queries, kernel and reader. The reader half opens the acis crate's own
  # Rhino fixtures, which an SDK checkout does not carry: "-" skips it there.
  set(_cadaclysm_rhino "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-acis/tests/fixtures/rhino")
  if(NOT EXISTS "${_cadaclysm_rhino}/sphere.sat")
    set(_cadaclysm_rhino "-")
  endif()
  add_executable(cadaclysm_silhouette_test tests/silhouette_test.cpp)
  target_link_libraries(cadaclysm_silhouette_test PRIVATE cadaclysm::blacksmith Threads::Threads)
  add_custom_command(TARGET cadaclysm_silhouette_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_silhouette_test>")
  add_test(NAME silhouette COMMAND cadaclysm_silhouette_test "${_cadaclysm_rhino}" ${CADACLYSM_LICENSE})

  add_library(cadaclysm_header_kernel OBJECT tests/include_kernel.cpp)
  target_link_libraries(cadaclysm_header_kernel PRIVATE cadaclysm::blacksmith)

  # cadaclysm/view.hpp: View offscreen over a solid, a scene, a pose and a node, the
  # refusals, the release on Scene::close, show() on the terminal, and the missing-library
  # message. The GPU half skips without cadaclysm_view or an adapter unless
  # CADACLYSM_REQUIRE_WGPU is set, the terminal half without cadaclysm_terminal unless
  # CADACLYSM_REQUIRE_TERMINAL=1 (the Linux box and the Windows gate set both).
  add_executable(cadaclysm_view_test tests/view_test.cpp)
  target_link_libraries(cadaclysm_view_test PRIVATE cadaclysm::blacksmith cadaclysm::view_loader Threads::Threads)
  add_dependencies(cadaclysm_view_test cadaclysm_view_loader_fake)
  add_custom_command(TARGET cadaclysm_view_test POST_BUILD
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "$<TARGET_FILE:cadaclysm::reader>" "$<TARGET_FILE:cadaclysm::blacksmith>"
            "$<TARGET_FILE_DIR:cadaclysm_view_test>")
  # samples/mechanism-solid.stp, found beside whichever sample CADACLYSM_SAMPLE names (as
  # the kinematics test finds it); without one the scene, pose and node checks are skipped.
  set(_cadaclysm_mechanism "")
  if(CADACLYSM_SAMPLE)
    get_filename_component(_cadaclysm_samples "${CADACLYSM_SAMPLE}" DIRECTORY)
    set(_cadaclysm_mechanism "${_cadaclysm_samples}/mechanism-solid.stp")
  endif()
  # The bundled font (crates/cadaclysm-text/fonts), for load_font's checks; absent in the
  # SDK's layout, where they are skipped.
  set(_cadaclysm_font "${CMAKE_CURRENT_SOURCE_DIR}/../../../cadaclysm-text/fonts/LiberationSans-Regular.ttf")
  if(NOT EXISTS "${_cadaclysm_font}")
    set(_cadaclysm_font "")
  endif()
  add_test(NAME view COMMAND cadaclysm_view_test "${CMAKE_CURRENT_BINARY_DIR}" "${_cadaclysm_mechanism}"
                             "$<TARGET_FILE:cadaclysm_view_loader_fake>" "${_cadaclysm_font}")
  # A pump that sleeps instead of answering hangs: fail it.
  set_tests_properties(view PROPERTIES TIMEOUT 600)

  # The header compiles with nothing included before it.
  add_library(cadaclysm_header_view OBJECT tests/include_view.cpp)
  target_link_libraries(cadaclysm_header_view PRIVATE cadaclysm::blacksmith cadaclysm::view_loader)

  # What a user's code compiles, with the default hook: Release builds catch the
  # optimiser-only warnings in it.
  add_library(cadaclysm_user_calls OBJECT tests/user_calls.cpp)
  target_link_libraries(cadaclysm_user_calls PRIVATE cadaclysm::blacksmith)
endif()
