---
venue: RAL
year: 2016
repo: BerkeleyAutomation__caging
url: https://github.com/BerkeleyAutomation/caging
commit: 2756ad9
paper: "Energy-Bounded Caging: Formal Definition and 2-D Energy Lower Bound Algorithm Based on Weighted Alpha Shapes"
languages: C++
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/run_demo.sh, docker/polydepth/CMakeLists.txt, docker/polydepth/linux_port.patch
base_image: ubuntu:16.04
gpu_required: "no"
data: bundled (data.zip in the gh-pages checkout, 20 MB; compound_gripper + grippers subsets unzipped)
demo: headless energy-bounded-cage synthesis (weighted alpha shapes + persistence) for a parallel-jaw gripper on two example objects; geomview driven in Xvfb; CSV + PNG output
run_command: docker build --progress=plain -t osrr/berkeleyautomation__caging:demo . && docker run --rm --name osrr_caging -v $PWD/results:/results osrr/berkeleyautomation__caging:demo
result: success
result_detail: "spaceship object: 10k C-obstacle samples, 917,617-simplex alpha shape, 1 energy-bounded cage found (energy lower bound 1.606, void area 323.9) + PNG; hook_driver: alpha shape 967,831 simplices, no cage; RESULT: PASS in 14 s"
fixes: built jeffmahler/Box2D fork for b2Separator; ported PQP+C2A+PolyDepth (VC++ only) to Linux with own CMake (case-sensitive includes, min/max macros, isnan, sprintf_s, stopwatch, C++11, -fkeep-inline-functions for PQP TriDistance); reconstructed MeshObject(obj,scale) OBJ loader and triangles() accessor from authors' unpublished PolyDepth fork; dropped CGAL_Qt4 from link line (CGAL 4.7 has Qt5); added libcgal-qt5-dev for CGAL cmake exports; removed system libbox2d to avoid shadowing; wrote YAML config + object list (shipped filenames.txt hold authors' absolute paths); xvfb-run for hard-wired Geomview_stream
image_size: 1.28 GB
build_minutes: 6
work_minutes: 55
date: "2026-12-05"
---

## Summary

The C++ research code (`code/`, binary `alpha`) for energy-bounded caging was built on Ubuntu 16.04 and run headless on bundled example data. The demo runs the synthesis driver in `main.cpp`. It samples colliding object poses in (x, y, theta), weights each by penetration depth, and builds a CGAL 3-D weighted alpha shape (the RAL 2016 lower-bound construction). It then runs the gravity/push energy filtration and persistence to extract energy-bounded cages and their escape-energy lower bounds. For the spaceship object between parallel jaws it finds one cage with a positive energy lower bound and renders it to PNG. For hook_driver it finds no cage. Two kinds of dependency were missing and had to be added or rebuilt:
- **Box2D:** the authors' fork, which adds b2Separator.
- **PQP + C2A + PolyDepth:** Windows-only upstream. These were ported to Linux, and the OBJ-loading `MeshObject` constructor from the authors' unpublished modification was reconstructed.

## Repository

- Checkout is the `gh-pages` branch: project web page, `docs/` (paper PDFs), `data.zip` (example objects/grippers as extruded OBJ + SDF CSV), `code/` (CMake project, ~7.9k lines C++ plus 3rdparty freeglut/glui/phat/libccd).
- Entry point `code/src/main.cpp` -> `alpha <config.yaml> <result_dir>`; config keys parsed in `CageConfigurationParser.cpp`; no example config shipped.
- Core: `Configuration_Space_Approximator.cpp` (sampling, weighted alpha shape, filtration, persistence), `Filtration.cpp`, `Connectivity_Checker.cpp`, `PotentialFunction.cpp`, `Mesh.cpp` (FCL/libccd lower-bound penetration, PolyDepth upper bound, Box2D convex decomposition), `Grasp.cpp`.
- README says "known to run on Ubuntu 14.04"; lists CGAL, SOLID, QHULL, geomview. The actual CMakeLists also needs OMPL, FCL, Box2D, glog, yaml-cpp, OpenCV and `polydepth_{Core,C2A,PQP}`.

## Steps

1. Read README/CMakeLists/main.cpp. Identified the dependencies. Ubuntu 16.04 packages everything except Box2D-with-b2Separator and PolyDepth (FCL 0.3.2, OMPL 1.0, CGAL 4.7, libccd 2.0, yaml-cpp 0.5). Trusty lacks FCL and OMPL, so xenial was chosen.
2. PolyDepth: the Google Code export (mintang/polydepth) is a password-protected zip. The EwhaGlab GitHub copies of PolyDepth and C2A, plus GammaUNC/PQP, are VC++-only. I wrote `docker/polydepth/CMakeLists.txt`, which builds `polydepth_PQP`, `polydepth_C2A` and `polydepth_Core` with the names CMake expects. Errors and fixes:
   - `'exit' / 'memcpy' was not declared`: fixed with `-include cstdlib -include cstring`.
   - `template argument ... uses local type 'save_data'`: fixed with `-std=c++11`.
   - `sprintf_s` was undeclared: `-Dsprintf_s=snprintf`.
   - `StopwatchWin32` was mapped to `StopwatchGTOD`.
   - Case fixes in `#include` lines (`C2A/c2a_bv.h`, `interpmotion.h`, `PQP_compile.h`, `gl/gl.h`).
   - `#define min/max` in LinearMath.h was renamed to `PD_MIN/PD_MAX` so it no longer leaks into the caging code.
   - `#define isnan _isnan` was replaced with `std::isnan`.
   - The caging code calls `new MeshObject(obj_filename, scale)` and `->triangles()`, which the public PolyDepth does not have. I added an OBJ loader: it scales the mesh, centres it on the vertex centroid (same convention as `Mesh::CenterFCLVertices`), computes mass properties and builds the C2A BVH. It is shipped as `docker/polydepth/linux_port.patch`.
   - At link time, `undefined reference to TriDistance(...)`: PQP defines it `inline`, which MSVC exported anyway. Fixed by compiling PQP with `-fkeep-inline-functions`.
3. CMake for caging: `The imported target "CGAL::CGAL_Qt5" references the file libCGAL_Qt5.so... does not exist`. Fixed by installing `libcgal-qt5-dev`. `CGAL_Qt4` (not in 16.04, unused) was removed from the link line of the build copy with sed.
4. Compile: `Box2D/Dynamics/b2Separator.h: No such file`. This comes from the author's fork jeffmahler/Box2D @3e3cc10, which I built static with -fPIC. A link error then showed that the system `libbox2d-dev` shadowed the fork (`undefined reference to b2Separator::Separate`), so the apt package was removed. After that, all of `code/` compiled unchanged.
5. Runtime: `main.cpp` hard-wires `CGAL::Geomview_stream`, so geomview + `xvfb-run` are installed. I wrote a YAML config and an object list, because the shipped `filenames.txt` files point to `/home/jmahler/...`.
   - The first trials used `grippers/plane_example` (plane/c, rigid gripper), with 0 cages found.
   - `gripper_radius: 0` gives zero iterations, because the grip-width loop does not execute.
   - A small sweep with the parallel-jaw gripper on `compound_gripper` objects (hook_driver, wrench, spaceship; width 20, bounding 25, 10k samples) gave 1 EBC for the spaceship. That case became the demo.
6. Final `Dockerfile` + `docker/run_demo.sh`; build OK (1.28 GB), demo PASS. The output is deterministic because main uses `srand(110)`.

## Result

```
[demo] running alpha (samples=10000, jaw width=20) ...
[demo] alpha exit code 0 after 14 s
  Using object /opt/caging/data/caging/compound_gripper/spaceship_nx_class_b1d143998961beda8cd849ea1f38d97e_clean_0
  Sampled poses with collision ratio 1
  Created alpha shape 917617
  Filtering from 917617 simplices
  FOUND ENERGY-BOUNDED CAGES
  Here is the best pose: 1.47844 1.66986 2.36272
  Here is the largest delta: 1.60609
  Cage check time: 5.93107
  Using object /opt/caging/data/caging/compound_gripper/hook_driver
  Sampled poses with collision ratio 1
  Created alpha shape 967831
  Filtering from 967831 simplices
  DID NOT FIND ANY ENERGY-BOUNDED CAGES
  Cage check time: 6.31259
[demo] spaceship_nx_class_b1d143998961beda8cd849ea1f38d97e_clean_0: 1 energy-bounded cage(s)
    pose=(1.47844, 1.66986, 2.36272) energy_lower_bound=1.60609 void_area=323.942 png=/results/spaceship_..._rot_-0_grasp_0_0_width_20_.png
[demo] hook_driver: 0 energy-bounded cage(s)
[demo] RESULT: PASS
```
The PNG shows the spaceship (blue) held between the two jaws (red), with the push/gravity direction drawn in green.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/BerkeleyAutomation__caging.git
cd BerkeleyAutomation__caging
docker build --progress=plain -t osrr/berkeleyautomation__caging:demo .
docker run --rm --name osrr_caging -v $PWD/results:/results osrr/berkeleyautomation__caging:demo
# options: -e SAMPLES=20000 -e WIDTH=30 ; interactive: docker run --rm -it ... bash, then xvfb-run -a alpha cfg.yaml out/
```
Build log: `/data/ecervera/replication_scratch/BerkeleyAutomation__caging/build.log`. The build took about 1 minute with the apt layer cached; a fresh build is estimated at about 6 minutes.

## Limitations / notes

- The authors' Linux build of PolyDepth was never released. The `MeshObject(obj, scale)` loader is a reconstruction. It is used for rendering triangles and for the PolyDepth penetration-depth *upper bound* (`Mesh::UpperBoundCollision`), which the default synthesis path does not use. The lower bound behind the alpha-shape weights comes from FCL/libccd, which is unmodified.
- No example config ships with the code. Parameters (bounding 25, jaw width 20, 10k samples, gravity direction 0) were chosen by a small sweep and are not taken from the paper, so the numbers are not comparable to the paper's tables. The plane/C example under `grippers/` found no cage with the settings tried.
- `main.cpp` runs the WAFR-style synthesis built on the RAL lower-bound machinery. The RRT* upper-bound check (`Upper_Bound_Escape_Energy`) is commented out upstream and was not run. `compound_grippers_main.cpp` is not built upstream.
- CPU only, no GPU path needed.
