# Replication image for BerkeleyAutomation/caging (RAL 2016, "Energy-Bounded Caging: Formal Definition
# and 2-D Energy Lower Bound Algorithm Based on Weighted Alpha Shapes"; code also used for WAFR 2016).
#
# Builds the research code (code/ -> build/src/alpha) on Ubuntu 16.04 with CGAL 4.7, FCL 0.3, OMPL 1.0,
# OpenCV 2.4, plus three dependencies that are not packaged anywhere:
#   * jeffmahler/Box2D (Box2D 2.3 fork that adds b2Separator, needed by the caging code)
#   * PQP (GammaUNC), C2A and PolyDepth (EwhaGlab): Windows/VC++ only upstream, built here with
#     docker/polydepth/CMakeLists.txt + docker/polydepth/linux_port.patch (Linux port, OBJ loader for MeshObject)
# The demo runs the energy-bounded-cage synthesis (weighted alpha shapes of C-obstacle samples +
# persistence over the gravity/push energy filtration) for a parallel-jaw gripper on example objects
# from the bundled data.zip, headless (geomview is driven inside Xvfb), and writes CSV + PNG results.
#
# Usage:
#   docker build --progress=plain -t osrr/berkeleyautomation__caging:demo .
#   docker run --rm --name osrr_caging osrr/berkeleyautomation__caging:demo
#   # keep outputs (CSV + PNG renderings of the cages):
#   docker run --rm --name osrr_caging -v $PWD/results:/results osrr/berkeleyautomation__caging:demo
#   # custom run: docker run --rm -it osrr/berkeleyautomation__caging:demo bash
#   #   then: xvfb-run -a alpha <config.yaml> <result_dir>/   (see docker/run_demo.sh for the YAML keys)
FROM ubuntu:16.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential cmake git ca-certificates unzip pkg-config \
      libcgal-dev libcgal-qt5-dev libgmp-dev libmpfr-dev libeigen3-dev \
      libboost-random-dev libboost-thread-dev libboost-filesystem-dev libboost-system-dev libboost-serialization-dev \
      libopencv-dev libgl1-mesa-dev libglu1-mesa-dev libxi-dev libxmu-dev libx11-dev libxrandr-dev libxxf86vm-dev \
      libccd-dev libfcl-dev libgoogle-glog-dev libompl-dev libyaml-cpp-dev \
      geomview xvfb xauth \
 && rm -rf /var/lib/apt/lists/*

# --- Box2D fork with b2Separator (static, -fPIC) ---
RUN git clone https://github.com/jeffmahler/Box2D /opt/deps/Box2D \
 && cd /opt/deps/Box2D && git checkout 3e3cc10ff97cdbc24206655047702469531e0558 \
 && mkdir /tmp/b2 && cd /tmp/b2 && cmake /opt/deps/Box2D/Box2D -DBOX2D_BUILD_EXAMPLES=OFF -DCMAKE_BUILD_TYPE=Release \
 && make -j"$(nproc)" install && rm -rf /tmp/b2

# --- PQP + C2A + PolyDepth (Linux port) -> libpolydepth_{PQP,C2A,Core} ---
COPY docker/polydepth /opt/deps/polydepth_port
RUN mkdir -p /opt/deps/polydepth && cd /opt/deps/polydepth \
 && git clone https://github.com/GammaUNC/PQP PQP && (cd PQP && git checkout 713de5b70dd1849b915f6412330078a9814e01ab) \
 && git clone https://github.com/EwhaGlab/C2A C2A && (cd C2A && git checkout 3d22ea8802e2731fedc18a9d094a803b48ecb9f3) \
 && git clone https://github.com/EwhaGlab/PolyDepth PolyDepth && (cd PolyDepth && git checkout 3bc585f9d2f1767b17ba4ed3f1ba739052ba6f82) \
 && patch -p1 < /opt/deps/polydepth_port/linux_port.patch \
 && cp /opt/deps/polydepth_port/CMakeLists.txt . \
 && mkdir build && cd build && cmake .. -DCMAKE_BUILD_TYPE=Release && make -j"$(nproc)" install && ldconfig

# --- caging research code ---
COPY code /opt/caging/code
# CGAL_Qt4 does not exist in Ubuntu 16.04 (CGAL 4.7 ships Qt5) and is not used: drop it from the link line (copy only).
RUN cd /opt/caging/code && rm -f Makefile && sed -i 's/ CGAL_Qt4)/)/' CMakeLists.txt \
 && mkdir build && cd build && cmake .. && make -j"$(nproc)" \
 && ln -s /opt/caging/code/build/src/alpha /usr/local/bin/alpha

# --- example data (data.zip from the gh-pages branch, bundled in this checkout) ---
COPY data.zip /opt/caging/data.zip
RUN cd /opt/caging && unzip -q data.zip 'data/caging/compound_gripper/*' 'data/caging/grippers/*' && rm data.zip

COPY docker/run_demo.sh /opt/caging/run_demo.sh
ENV GLOG_logtostderr=1
WORKDIR /opt/caging
CMD ["bash", "/opt/caging/run_demo.sh"]
