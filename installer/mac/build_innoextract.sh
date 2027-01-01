#!/bin/zsh
# Builds a self-contained innoextract (arm64, macOS 12+) for the Mac installer:
# it unpacks the game from the GOG installer for Windows.
#   build_innoextract.sh WORK_DIR  ->  WORK_DIR/innoextract
set -e
W=${1:?work dir}; mkdir -p $W; cd $W
MIN=12.0; F="-arch arm64 -mmacosx-version-min=$MIN -O2"
get() { # URL SHA256
  f=${1:t}; [ -f $f ] || curl -fsSLO $1
  echo "$2  $f" | shasum -a 256 -c - >/dev/null
}
get https://github.com/boostorg/boost/releases/download/boost-1.93.0/boost-1.93.0-b2-nodocs.tar.xz 1baff5ff15cf3a36b09711761b2487bab4ad8a32b752419e60ea0c99ee04320f
get https://github.com/tukaani-project/xz/releases/download/v5.8.5/xz-5.8.5.tar.bz2 68510a9bfaf7ab6b76d2020dcbe1500d8d242b2f5fcb1402e18d31e3b8b58273
if [ ! -d innoextract-src ]; then
  git clone -q https://github.com/dscharrer/innoextract.git innoextract-src
  git -C innoextract-src checkout -q 6e9e34ed0876014fdb46e684103ef8c3605e382e
fi
# Boost.System is headers only now, there is no library to ask for.
sed -i '' -E '/^find_package\(Boost REQUIRED/,/\)/s/^([[:space:]]*)system$/\1/' innoextract-src/CMakeLists.txt
[ -d xz-5.8.5 ] || tar xf xz-5.8.5.tar.bz2
[ -d boost-1.93.0 ] || tar xf boost-1.93.0-b2-nodocs.tar.xz
P=$W/prefix
[ -f $P/lib/liblzma.a ] || (cd xz-5.8.5; ./configure -q --prefix=$P --disable-shared --enable-static --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo --disable-scripts --disable-doc --disable-nls CFLAGS="$F" >/dev/null; make -j6 install >/dev/null)
[ -f $P/lib/libboost_iostreams.a ] || (cd boost-1.93.0; ./bootstrap.sh --with-toolset=clang >/dev/null
  ./b2 -j6 -d0 toolset=clang link=static runtime-link=shared threading=multi variant=release cxxflags="$F -std=c++14" cflags="$F" linkflags="$F" \
    --with-iostreams --with-filesystem --with-date_time --with-program_options --with-random \
    -sNO_BZIP2=0 -sNO_LZMA=1 -sNO_ZSTD=1 --prefix=$P install >/dev/null)
cmake -S innoextract-src -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=$MIN \
  -DCMAKE_PREFIX_PATH=$P -DCMAKE_IGNORE_PREFIX_PATH="/opt/homebrew;/usr/local" -DBoost_USE_STATIC_LIBS=ON -DLZMA_USE_STATIC_LIBS=ON \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5 > cmake.log 2>&1 || { tail -30 cmake.log; exit 1; }
cmake --build build -j6 > make.log 2>&1 || { grep -A5 error make.log | head -40; exit 1; }
cp build/innoextract innoextract; strip innoextract
git -C innoextract-src log -1 --format='%h %ad %s'; otool -L innoextract; otool -l innoextract | grep -A3 LC_BUILD_VERSION | grep minos; ls -la innoextract; ./innoextract --version | head -3
