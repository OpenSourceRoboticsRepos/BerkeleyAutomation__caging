# CLAUDE.md

## What this is

Research code from the Berkeley AUTOLAB for **energy-bounded caging (EBC)** of planar objects:
- RAL 2016: "Energy-Bounded Caging: Formal Definition and 2-D Energy Lower Bound Algorithm Based on Weighted Alpha Shapes" (Mahler, Pokorny, McCarthy, van der Stappen, Goldberg).
- WAFR 2016: "Synthesis of Energy-Bounded Planar Caging Grasps using Persistent Homology".

The checkout is the project's `gh-pages` branch: the web page (`index.html`, `images/`, `docs/` PDFs), the example data (`data.zip`, ~20 MB) and the C++ code in `code/`.

## Build (native, as upstream intended: Ubuntu 14.04-era)

```
cd code && mkdir build && cd build && cmake .. && make -j    # -> build/src/alpha
```
Dependencies hard-coded in `code/CMakeLists.txt`: CGAL (+ Core, ImageIO, Qt4), Boost (random/thread/filesystem), OpenCV 2, OpenGL, Box2D **with b2Separator** (jeffmahler/Box2D fork), libccd, FCL 0.3-style headers, glog, OMPL, yaml-cpp, Eigen3, and `polydepth_Core polydepth_C2A polydepth_PQP` (PolyDepth/C2A/PQP from UNC/Ewha; Windows-only upstream). `3rdparty/` builds freeglut and glui; `phat` is header-only.

## Run

```
alpha <config.yaml> <result_dir>/
```
YAML keys (all required, see `src/CageConfigurationParser.cpp`): `extrusion, bounding, debug, random_grasps, close_grippers, samples, sampling_scale, gripper_type (0 parallel jaw, 1 rigid, 2 quad, 3 tri), gripper_radius (jaw width), gripper_path (prefix of .obj/.csv), object_list (text file of object prefixes)`.
Each object/gripper is `<prefix>.obj` (extruded 2-D mesh) + `<prefix>.csv` (SDF grid). The `filenames.txt` files in data.zip contain the authors' absolute paths, so write your own list.
`main.cpp` always opens a `CGAL::Geomview_stream`, so `geomview` and an X display are required (use `xvfb-run`).
Outputs in `<result_dir>`: `<object>_synthesis_output.csv` (pose, energy lower bound `energy`, void volume/area, timings), PNG renderings of each cage and its "birth" pose; `persistance_pairs.csv`/`chosen_persistance_pairs.csv` go to the CWD.

## Architecture (code/src, code/include)

- `main.cpp`: synthesis driver: loads config, gripper and objects, calls `CageChecker::synthesize_grasps`, writes CSV/PNG.
- `CageChecker`: wraps object + gripper meshes and the C-space approximator; rendering helpers.
- `Configuration_Space_Approximator`: rejection-samples colliding object poses (x, y, theta), weights each by penetration depth (lower bound via FCL/libccd in `Mesh::LowerBoundCollision`), builds a **3-D weighted alpha shape / regular triangulation** (CGAL), and runs the energy filtration + persistence to find voids (EBCs) and their escape-energy lower bound.
- `Filtration`, `Connectivity_Checker`, `PotentialFunction` (gravity / push potential), `Simplex`.
- `Mesh` (FCL + PolyDepth mesh objects, Box2D convex decomposition, SDFs), `Grasp` (parallel-jaw, one-finger, quad, tri grippers), `SDF`.
- `CageEscapePlanner` (OMPL RRT* upper bound on escape energy; not called by the default main), `StaticCageSimulator`/`ConvergenceTest`/`Render` (Box2D simulation).

## Docker (replication)

- `Dockerfile` (Ubuntu 16.04): installs packaged deps, builds jeffmahler/Box2D, builds PQP + C2A + PolyDepth from GitHub with `docker/polydepth/CMakeLists.txt` and `docker/polydepth/linux_port.patch` (case/Windows fixes, C++11, and a reconstructed `MeshObject(obj_file, scale)` OBJ loader + `triangles()` accessor that the caging code expects from the authors' unpublished PolyDepth fork), builds `code/` (copy; `CGAL_Qt4` removed from the link line), unzips example data.
- `docker/run_demo.sh` (default CMD): parallel-jaw EBC synthesis on `compound_gripper/spaceship...` and `hook_driver` (10k samples, jaw width 20), prints `[demo] RESULT: PASS|FAIL`.

```
docker build --progress=plain -t osrr/berkeleyautomation__caging:demo .
docker run --rm --name osrr_caging -v $PWD/results:/results osrr/berkeleyautomation__caging:demo
```
Env overrides: `SAMPLES`, `WIDTH`, `RESULTS`. CPU only, ~15 s.

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/berkeleyautomation__caging:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/berkeleyautomation__caging:demo osrr/berkeleyautomation__caging:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).
