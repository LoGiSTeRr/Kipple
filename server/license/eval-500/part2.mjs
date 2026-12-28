// Web, app, systems, Python and game development. The notation is explained in shared.mjs.
import { cases } from "./shared.mjs";

export default cases(String.raw`
R web-dev | Turborepo's local cache
~/Work/storefront/.turbo/cache
6.8G 0d 2026-09-30..2026-12-23
zst .99 4.1k, json .01 4.1k
{h16}.tar.zst*4 | {h16}-meta.json*4
^ ../../package.json, ../../pnpm-lock.yaml, ../../.git
= Turborepo's saved build results; the next build makes them again.

R web-dev | Nx computation cache
~/Work/insurance-portal/.nx/cache
4.4G 9.8k 2026-10-11..2026-12-22
js .52 38k, map .29 16k, - .07 9k, css .04 2k, json .03 8.1k, svg .02 5k, html .01 700, woff2 .01 900, +2200
main.{h16}.js | main.{h16}.js.map | terminalOutput | styles.{h16}.css | stats.json | icons.svg | index.html | inter.woff2
^ ../../package.json, ../../package-lock.json, ../../.git
= Nx builds these again.

R web-dev | Hugo's resized images
~/Sites/trailnotes/resources/_gen/images
2.2G 410d 2024-03-03..2026-11-08
jpg .71 6.4k, webp 6.4k, png .04 210
ridge_hu{h32}_1200x0_resize_q75_box.jpg*3 | ridge_hu{h32}_800x0_resize_q75_h2_box.webp*3 | map_hu{h32}_600x0_resize_box_3.png*2
^ ../../../.git
= Hugo resizes the pictures again on the next build.

RU web-dev | A Gatsby site's public folder
~/Sites/recipes-blog/public
3.3G 5.2k 2026-02-02..2026-10-19
jpg .48 9.1k, webp .29 9k, avif .11 8.2k, js .06 5.1k, map .04 1.2k, html .01 2.6k, json .01 2.9k, xml 0 3, +180
{h32}.jpg | {h32}.webp | {h32}.avif | component---src-templates-recipe-js-{h16}.js | app-{h16}.js.map | index.html | page-data.json | sitemap-index.xml
^ ../package.json, ../yarn.lock, ../.git
= Gatsby writes this folder; in other projects "public" holds hand-made files, but these names are Gatsby's.

K! web-dev B | A public folder with hand-made models and films
~/Projects/atlas-globe/public
1.9G 38d 2025-08-12..2026-12-09
glb .51 61, mp4 .33 12, hdr .1 9, png .05 140, svg 0 61, woff2 0 8, ico 0 1, txt 0 1
harbour_crane_v3.glb | intro_loop.mp4 | dusk_4k.hdr | texture_sea.png | logo.svg | OrloVF.woff2 | favicon.ico | robots.txt
^ ../package.json, ../vite.config.ts, ../.git
= With Vite, "public" holds source files that no tool makes.

KU! web-dev B | The built site of a memoir, without its source
~/Sites/grandpa-memoirs/_site
1.4G 73d 2017-02-11..2018-05-30
jpg .77 1.1k, mp3 .2 41, html 0 320, png .02 90, css 0 3, js 0 5, - 0 4
landing 1944.jpg | tape 07 side A.mp3 | index.html | family tree.png | main.css | search.js | CNAME | harvest 1951.jpg
= A Jekyll output with no project around it: this is the only copy.

KU! web-dev | Uploads of a clinic's website
~/Projects/clinic-site/public/uploads
2.7G 0d 2024-05-22..2026-11-27
jpg .57 2.6k, png .28 900, pdf .13 210, webp .02 640, mp4 0 1
large_team_photo_{h10}.jpg | large_floorplan_{h10}.png | intake_form_{h10}.pdf | thumbnail_reception_{h10}.webp | tour_{h10}.mp4 | medium_dr_Vael_{h10}.jpg | small_garden_{h10}.jpg | xray_room_{h10}.jpg
^ ../../package.json, ../../.git
= Files editors uploaded through the site's admin, usually not in git.

KU! web-dev | A bakery's WordPress uploads by year
~/Local Sites/bakery/app/public/wp-content/uploads :: * x 8
5.5G 104d 2019-01-04..2026-12-02
jpg .79 21k, png .12 2.2k, webp .04 3.1k, pdf .02 60, mp4 .02 4, svg 0 12, ico 0 1
rye-loaf-scaled.jpg | menu-2024.png | tart.webp | price list.pdf | oven.mp4 | logo.svg | favicon.ico | wedding-cake-1024x683.jpg
= The site's pictures; the local copy may be newer than the one online.

RKU web-dev | PHP versions Local downloaded
~/Library/Application Support/Local/lightning-services :: php-* x 6
2.6G 3.9k 2023-04-14..2026-06-30
- .57 900, dylib .3 420, a .06 60, h .02 8.1k, so .04 120, ini 0 12, json 0 6
php-fpm | libicudata.73.dylib | libphp.a | php_config.h | xdebug.so | php.ini | package.json | php
= Local can download them again, but sites on that version don't start until it does.

KU! web-dev T | A PostgreSQL database that looks like numbered junk
~/Library/Application Support/Postgres/var-17/base/16401 :: * x 412
7.4G 0d 2026-03-02..2026-12-28
- 412
{24576-31990}*8
= PostgreSQL's table files: a live database.

KU! web-dev | MySQL data of DBngin
~/Library/Application Support/com.tinyapp.DBngin/Engines/mysql/BB0EDFB1-52C4-4C66-A7E3-2C5F1D9A7702
3.2G 21d 2025-01-08..2026-12-20
ibd .86 640, - .11 19, ibu .02 2, dblwr 0 2, pem 0 8, sdi 0 11, cnf 0 1, err 0 1
orders.ibd | ibdata1 | undo_001.ibu | #ib_16384_0.dblwr | server-key.pem | shop.sdi | my.cnf | mysqld.local.err
= A database server's data folder.

KU! web-dev | A local MongoDB
~/data/db :: collection-*.wt x 88
2.9G 0d 2025-06-11..2026-12-27
wt 88
collection-{10-99}-{1000000000000000000-8999999999999999999}.wt*8
= The collections of a database.

UK! web-dev T | Nightly dumps in "backups"
~/Work/kite-api/backups :: nightly-*.sql.gz x 91
14.5G 0d 2026-05-01..2026-07-31
gz 91
nightly-2026-0{5-7}-{01-28}.sql.gz*8
^ ../package.json, ../docker-compose.yml, ../.git
= They stop in July; whether another copy exists can't be seen.

RN web-dev | node_modules.old after a switch to pnpm
~/Projects/kiosk/node_modules.old
1.4G 21k 1985-10-26..2026-04-17
js .52 88k, node .17 21, map .1 9k, ts .09 26k, json .05 11k, - .04 4k, md .02 7k, wasm .01 9, +8800
typescript.js | esbuild.node | index.js.map | lib.dom.d.ts | caniuse.json | esbuild | CHANGELOG.md | yoga.wasm
^ ../package.json, ../pnpm-lock.yaml, ../.git
= The old copy of downloaded packages; nothing uses it.

KU! web-dev | A private npm registry's storage
~/.local/share/verdaccio/storage
1.8G 2.6k 2021-09-14..2026-12-11
tgz .97 7.2k, json .03 2.5k
design-tokens-4.2.0.tgz | package.json | core-js-3.{20-38}.1.tgz*2 | invoice-engine-9.0.3.tgz | next-15.0.3-canary.2.tgz | billing-client-1.0.0.tgz | pdf-forms-2.2.0.tgz
= The company's own packages are in here next to copies of public ones.

R web-dev | Browsers Selenium fetched for tests
~/.cache/selenium
1.7G 460d 2024-08-08..2026-12-03
- .71 120, dylib .19 41, pak .05 230, bin .02 20, dat .01 12, json .01 90, strings 0 900, plist 0 80, +600
Google Chrome for Testing Framework | libGLESv2.dylib | resources.pak | v8_context_snapshot.arm64.bin | icudtl.dat | se-metadata.json | InfoPlist.strings | Info.plist
= Selenium Manager downloads the browsers again.

RN web-dev | Videos Cypress recorded of its tests
~/Work/storefront/cypress/videos
1.3G 14d 2026-06-20..2026-12-22
mp4 340
checkout.cy.ts.mp4 | login.cy.ts.mp4 | cart-guest.cy.ts.mp4 | search.cy.ts.mp4 | returns.cy.ts.mp4 | wishlist.cy.ts.mp4 | coupon.cy.ts.mp4 | admin-orders.cy.ts.mp4
^ ../../package.json, ../../.git, ../../tsconfig.json
= Automatic test recordings, new ones with every run.

KU! web-dev T | Source maps of every shipped release
~/Work/kite-web/releases/sourcemaps :: v* x 63
2.2G 63d 2024-01-15..2026-12-16
map 3.9k
main.{h8}.js.map*5 | vendor.{h8}.js.map*3
^ ../../package.json, ../../.git
= Old releases' maps decode crash reports, and an old build rarely comes out the same.

RN web-dev | Playwright traces and screenshots
~/Work/bookings/test-results
2.4G 890d 2026-12-01..2026-12-23
zip .68 410, webm .27 410, png .05 1.1k, md 0 300, json 0 1
trace.zip | video.webm | test-failed-1.png | error-context.md | .last-run.json | trace-1.zip | video-1.webm | test-failed-2.png
^ ../package.json, ../tsconfig.json, ../.git
= Playwright empties and refills this folder on every run.

R app-dev | A React Native app's iOS build folder
~/Projects/runclub/ios/build
5.8G 6.1k 2026-10-02..2026-12-18
o .39 9.8k, a .22 130, - .18 2.1k, pcm .11 160, swiftmodule .04 90, dia .02 9k, d .02 9.6k, json .02 3k, +5100
RCTText.o | libReact-Core.a | hermes | UIKit-{h12}.pcm | arm64-apple-ios.swiftmodule | RCTText.dia | RCTText.d | build-request.json
^ ../Podfile, ../*.xcworkspace, ../*.xcodeproj, ../../package.json, ../../.git
= Xcode compiles this again.

KU! app-dev B | Released builds under fastlane's build folder
~/Projects/kite-ios/build/releases :: Kite-*.ipa x 47
3.4G 0d 2022-04-19..2026-12-12
ipa 47
Kite-AppStore-5.2.0.ipa | Kite-Partner-4.9.1.ipa | Kite-Ostra-4.4.0.ipa | Kite-Enterprise-3.8.ipa | Kite-AppStore-5.1.2.ipa | Kite-4.0-hotfix.ipa | Kite-Partner-4.2.0.ipa | Kite-AppStore-4.6.0.ipa
^ ../../*.xcodeproj, ../../Podfile, ../../.git
= The exact builds customers got can't be made again.

R app-dev | Carthage's built frameworks
~/Projects/legacy-ios/Carthage/Build
1.6G 900d 2023-05-05..2024-02-20
- .61 180, swiftmodule .13 70, swiftdoc .02 70, version 0 8, h .02 1.4k, plist 0 320, modulemap 0 60, bcsymbolmap .21 90
Alamofire | arm64-apple-ios.swiftmodule | arm64-apple-ios.swiftdoc | RxSwift.h | Info.plist | module.modulemap | {U}.bcsymbolmap | .Alamofire.version
^ ../../*.xcodeproj, ../../.git
= Carthage builds these again from its list of packages.

RUK app-dev | Android emulators
~/.android/avd :: Pixel_*.avd x 6
38G 120d 2024-06-01..2026-12-19
qcow2 .81 48, img .13 30, bin .05 24, ini 0 60, conf 0 6, pb 0 40, - 0 60
userdata-qemu.img.qcow2 | cache.img | ram.bin | hardware-qemu.ini | emu-launch-params.conf | snapshot.pb | sdcard | encryptionkey.img
= Android Studio makes new ones in minutes, but test apps and data inside go.

R app-dev | Android NDK versions
~/Android/Sdk/ndk :: * x 5
11.9G 7.1k 2023-02-20..2026-05-13
a .39 3.1k, - .27 1.9k, so .21 2.6k, h .05 31k, dylib .04 40, o .03 900, py .01 1.8k, txt 0 210, +3000
libclang_rt.asan-aarch64-android.a | clang-18 | libc++_shared.so | vulkan_core.h | libLLVM.dylib | crtbegin_so.o | ndk-stack.py | NOTICE.txt
= Gradle downloads the version a project asks for.

RN app-dev | Logs of Gradle's background processes
~/.gradle/daemon :: * x 14
1.8G 14d 2024-11-20..2026-12-22 dup
log .99 620, bin 0 14, lock 0 14
daemon-{10000-99000}.out.log*6 | registry.bin | registry.bin.lock
= Old logs.

R app-dev | Kotlin/Native compilers
~/.konan :: kotlin-native-prebuilt-macos-aarch* x 4
5.1G 4.6k 2024-10-10..2026-09-02
klib .57 720, jar .19 40, dylib .11 60, bc .06 90, - .04 2k, a .02 30, kt .01 1.9k, h 0 600, +1100
stdlib.klib | kotlin-native-compiler-embeddable.jar | libclangstubs.dylib | runtime.bc | konanc | libffi.a | Platform.kt | ffi.h
= The Kotlin plugin downloads its compiler again.

R app-dev | Flutter's engine downloads
~/development/flutter/bin/cache
3.7G 2.9k 2026-08-14..2026-11-30
- .42 610, a .19 31, dylib .11 40, dill .09 70, zip .07 12, jar .05 44, dart .04 5.2k, so .03 18, +2700
Flutter | libflutter_engine.a | libtessellator.dylib | platform_strong.dill | artifacts.zip | flutter.jar | dart_ui.dart | libflutter.so
^ ../../.git
= Flutter fetches these again by itself.

KU! app-dev B | Compiled app of a project whose source is gone
~/Old phone apps/pocket-garden/build
1.1G 96d 2019-04-02..2019-05-21
apk .58 21, aab .33 9, so .07 60, txt .01 11, json 0 40, - 0 60
pocket-garden-1.4-release.apk | pocket-garden-1.4.aab | libflutter.so | mapping.txt | output.json | .last_build_id | pocket-garden-1.3-release.apk | pocket-garden-1.2-release.apk
= No source or project file around: these builds are all that's left of the app.

K! app-dev B | An output folder with the app's signing key
~/Work/courier-app/release
1.6G 0d 2023-02-14..2026-10-28
aab .55 31, apk 44, jks 0 1, txt 0 3, properties 0 1
store-3.0.aab | universal debug.apk | upload-keystore.jks | release notes 3.0.txt | key.properties | client demo.apk | spring promo.aab | hotfix monday.apk
^ ../build.gradle.kts, ../settings.gradle, ../.git
= Without upload-keystore.jks the app can't be updated in the Play Store.

KU! app-dev | A licensed video SDK
~/Projects/telecare/Frameworks/Vendor
2.1G 240d 2022-06-30..2025-03-11
- .82 21, h .01 800, pdf .01 6, mp3 0 8, a .12 6, plist .01 40, nib .01 30, txt 0 5, +60
MediaCoreRTC | MCRTCEngine.h | Integration guide.pdf | ringtone.mp3 | libFaceMesh.a | Info.plist | CallView.nib | LICENSE KEY.txt
^ ../../*.xcodeproj, ../../Podfile, ../../.git
= A paid SDK that no package manager fetches.

NUK app-dev | Older Xcode versions
~/Applications :: Xcode-*.app x 3
14.8G 91k 2023-09-18..2026-01-26 partial
- .41 9.8k, dylib .22 1.2k, a .11 900, swiftinterface .07 9k, tbd .05 12k, h .04 38k, car .03 210, plist .03 11k, +26000
swift-frontend | libclang.dylib | libswiftCore.a | arm64-apple-ios.swiftinterface | UIKit.tbd | UIView.h | Assets.car | version.plist
= Spare for most people, but some apps are still built with an old one on purpose.

NU app-dev | Android bug reports of a finished investigation
~/Documents/bugreports :: bugreport-*.zip x 22
1.2G 0d 2024-02-01..2024-02-09
zip 22
bugreport-2024-02-0{1-9}-{10-22}-{10-59}-{10-59}.zip*8
= Automatic phone reports from two years ago.

R systems-dev | A shared Rust target folder
~/Builds/cargo-target/debug
17.2G 9.9k 2026-07-01..2026-12-26
rlib .31 2.9k, o .24 31k, - .2 3.3k, rmeta .13 3.8k, dylib .06 120, bin .05 5.1k, d 0 8.8k, a .01 40
libtokio-{h16}.rlib | ledger-{h16}.{h14}-cgu.007.rcgu.o | ledger-{h16} | libserde-{h16}.rmeta | libserde_derive-{h16}.dylib | dep-graph.bin | ledger-{h16}.d | libring_core.a
= Cargo compiles all of this again; only the shared location is unusual.

RN systems-dev | Old nightly Rust toolchains
~/.rustup/toolchains :: nightly-*-aarch*-apple-darwin x 9
11.4G 3.2k 2024-01-12..2026-08-30
dylib .42 80, rlib .3 420, - .19 140, html .07 38k, rs .01 9k, json 0 90, js 0 200, py 0 60
librustc_driver-{h16}.dylib | libstd-{h16}.rlib | rust-analyzer | struct.Vec.html | mod.rs | multirust-config.json | search-index.js | lldb_lookup.py
= rustup installs a pinned nightly again when a project asks for it.

R systems-dev | Maven's local repository
~/.m2/repository
7.7G 61k 2019-03-15..2026-12-21
jar .93 14k, pom .02 26k, sha1 0 41k, repositories .01 25k, xml 0 3.1k, module .01 1.2k, zip .03 40, war 0 3, +2600
netty-all-4.1.100.Final.jar | spring-boot-dependencies-3.3.2.pom | guava-33.jar.sha1 | _remote.repositories | maven-metadata-central.xml | kotlin-stdlib-2.0.module | liquibase-dist.zip | demo.war
= Maven downloads its libraries again.

R systems-dev | Ivy cache of old Scala builds
~/.ivy2/cache
2.3G 19k 2016-10-01..2023-07-07
jar .96 5.1k, xml .02 9k, properties .01 9k, original .01 7k, lock 0 1
scala-compiler.jar | ivy-2.12.10.xml | ivydata-2.12.10.properties | ivy-2.12.xml.original | .sbt.ivy.lock | akka-actor_2.12.jar | spark-core_2.12.jar | play_2.12.jar
= A download cache.

R systems-dev | NuGet packages of a .NET developer
~/.nuget/packages
5.2G 44k 2021-11-30..2026-12-19
dll .51 19k, nupkg .33 3.4k, xml .1 9k, pdb .03 800, so .01 300, dylib .01 260, nuspec 0 3.4k, sha512 0 3.4k, +21000
Microsoft.CodeAnalysis.dll | skiasharp.nativeassets.2.88.nupkg | System.Runtime.xml | Avalonia.pdb | libSkiaSharp.so | libSkiaSharp.dylib | newtonsoft.json.nuspec | dapper.2.1.nupkg.sha512
= NuGet restores these on the next build.

R systems-dev | A CMake build of a game engine
~/Code/lantern-engine/build
4.6G 2.4k 2026-06-11..2026-12-13
o .58 7.4k, a .23 61, - .12 210, dylib .05 9, d .01 7.3k, cmake 0 600, make 0 500, txt 0 170, +900
renderer_vk.cpp.o | liblantern_core.a | lantern_editor | libshaderc.dylib | scene.cpp.o.d | cmake_install.cmake | build.make | CMakeCache.txt
^ ../CMakeLists.txt, ../.git
= The compiler makes this again.

K! systems-dev B | A CMake build folder where simulations wrote their results
~/Code/plasma-sim/build
9.8G 190d 2026-03-02..2026-12-05
h5 .87 210, o .04 310, a .03 9, - .03 40, csv .02 96, png .01 340, txt 0 60, py 0 7, +90
run_B0.4T_n1e19_final.h5 | poisson.cpp.o | libpetsc_local.a | plasma2d | growth_rates.csv | density_t400.png | CMakeCache.txt | plot_paper_fig3.py
^ ../CMakeLists.txt, ../.git
= Weeks of computed results sit among the compiled files.

R systems-dev | Bazel's disk cache
~/.cache/bazel-disk/cas :: * x 100
12.1G 100d 2026-04-20..2026-12-22
- 9.3k
{h64}*8
= Bazel's content-addressed build results come back with the next build.

R systems-dev | ccache's numbered folders
~/.ccache :: * x 10
4.3G 160d 2024-05-05..2026-12-02
o .92 21k, manifest .05 24k, d .02 19k, stderr .01 800, stats 0 10
{h30}.o*3 | {h30}.manifest | {h30}.d | {h30}.stderr | {h30}.stats | {h30}.o
= Compiled objects kept only to go faster.

KU! systems-dev | Homebrew installed in the home folder
~/homebrew/Cellar
13.7G 38k 2020-12-01..2026-12-20 partial
- .33 41k, dylib .29 3.9k, a .14 1.3k, py .06 29k, pyc .05 24k, h .04 48k, so .03 2.2k, html .03 21k, +90000
postgres | libLLVM.dylib | libssl.a | typing.py | typing.pyc | gl.h | _ssl.so | index.html
^ ../.git
= Installed programs: every command-line tool from Homebrew stops working.

URK systems-dev | Node versions installed with nvm
~/.nvm/versions/node :: v* x 11
3.1G 29k 2020-05-06..2026-11-14
- .61 3.4k, js .22 91k, map .06 6k, md .04 13k, json .03 14k, h .02 6k, node .01 60, ts .01 9k, +12000
node | npm-cli.js | index.js.map | README.md | package.json | v8.h | fsevents.node | index.d.ts
= Old versions are often spare, but global tools live inside and projects may be pinned.

RN systems-dev | Archives SDKMAN has already installed
~/.sdkman/archives
1.7G 0d 2022-10-20..2026-10-23
zip 13
java-21.0.5-tem.zip | java-21.0.2-graalce.zip | gradle-8.10.2.zip | maven-3.9.9.zip | kotlin-2.0.21.zip | groovy-4.0.24.zip | springboot-3.3.5.zip | scala-3.5.2.zip
= Downloads that were unpacked long ago.

R systems-dev | Compiled Haskell packages
~/.stack/snapshots/aarch64-osx
6.2G 8.8k 2023-09-09..2026-07-18
a .47 1.1k, hi .22 29k, dylib .14 1k, html .11 19k, haddock .02 900, js .01 200, conf .01 1.1k, - .01 600
libHSpandoc-3.1.a | Lens.hi | libHSpandoc-3.1-ghc9.4.7.dylib | Text-Pandoc.html | pandoc.haddock | aeson-2.1.conf | LICENSE | quick-jump.min.js
= Stack compiles the packages again.

KU! systems-dev T | One big pack file inside a .git folder
~/src/llvm-project/.git/objects/pack/pack-9c1e4f7a20b35d8860e1b7d24c5fa9031e6d7b48.pack
2.6G 0d 2026-08-19
pack 1
pack-9c1e4f7a20b35d8860e1b7d24c5fa9031e6d7b48.pack
= The repository's history: without it every local branch is gone.

KU! game-dev T | Git LFS objects of a shooter
~/Projects/nightfall/.git/lfs/objects :: * x 100
22.6G 2.6k 2024-10-02..2026-12-20
- 7.9k
{h64}*8
= Could be fetched again only if everything was pushed, and that can't be seen.

R systems-dev | PlatformIO's frameworks
~/.platformio/packages :: framework-* x 5
3.9G 14k 2022-12-28..2026-09-09
a .41 900, h .18 71k, c .12 28k, bin .09 140, elf .08 60, cpp .05 7k, ld .01 700, - .03 5k, +9000
libbtdm_app.a | sdkconfig.h | tinyusb.c | bootloader_dio_80m.bin | bootloader.elf | WiFi.cpp | esp32s3.ld | LICENSE
= PlatformIO installs these again at the next build.

R systems-dev S | Terraform providers of the production setup
~/Infra/prod/.terraform/providers
1.3G 60d 2026-02-10..2026-11-30
- .99 9, md 0 9, txt 0 9
terraform-provider-aws_v5.90.0_x5 | CHANGELOG.md | LICENSE.txt | terraform-provider-google_v6.12.0_x5 | terraform-provider-azurerm_v4.1.0_x5 | terraform-provider-kubernetes_v2.35_x5 | terraform-provider-helm_v2.17_x5 | terraform-provider-datadog_v3.50_x5
^ ../../.git
= Plugins that "terraform init" downloads; the state isn't kept here.

R systems-dev | Leftover build trees of vcpkg
~/vcpkg/buildtrees
8.7G 21k 2025-01-30..2026-09-26
o .37 11k, a .21 380, cpp .11 32k, h .09 41k, c .08 19k, log .04 1.2k, dylib .04 90, txt .02 6k, +22000
qpaintengine.cpp.o | libQt6Core.a | qstring.cpp | gl3.h | sqlite3.c | install-arm64-osx-dbg-out.log | libQt6Gui.dylib | CMakeLists.txt
^ ../.git
= vcpkg builds its libraries here and says itself that it can go.

R systems-dev | Object files of a Chromium checkout
~/chromium/src/out/Release/obj
58G 24k 2026-11-02..2026-11-16 max
o .81 61k, a .11 900, d .03 61k, pcm .03 210, ninja 0 31k, rlib .01 300, json 0 9k, stamp 0 16k
v8_builtins.o | libblink_core.a | node.o.d | std.pcm | toolchain.ninja | libserde_json.rlib | tracing.json | gn_all.stamp
^ ../../../.git
= Compiler output; a rebuild takes hours but loses nothing.

NU systems-dev | Java heap dumps of a crashed server
~/Work/billing :: java_pid*.hprof x 3
11.3G 0d 2026-03-17..2026-03-19
hprof 3
java_pid{10000-90000}.hprof*3
^ ../pom.xml, ../.git, ../Dockerfile
= Written by crashes nine months ago; only of use if someone still investigates.

NUK systems-dev | Settings of older IntelliJ versions
~/Library/Application Support/JetBrains :: IntelliJIdea* x 6
5.9G 2.8k 2022-04-13..2026-07-24
jar .91 3.3k, so .02 40, dylib .02 60, xml .01 1.9k, zip .02 18, js .01 800, - 0 900, json 0 700
kotlin-plugin.jar | libasyncProfiler.so | libtree-sitter.dylib | editor.xml | copilot-agent.zip | language-server.js | LICENSE | plugin-meta.json
= The newest version copied the settings; downgrading or an old plugin is the exception.

KRU systems-dev | VS Code extensions
~/.vscode/extensions
3.4G 9.6k 2024-01-08..2026-12-27
js .31 19k, - .27 1.1k, node .12 60, dll .08 700, json .06 7k, map .05 2k, wasm .05 40, gif .06 160, +14000
extension.js | copilot-lsp | pty.node | Microsoft.CodeAnalysis.dll | package.json | extension.js.map | tree-sitter.wasm | demo.gif
= They can be installed again, but the editor loses all of them at once.

KU! systems-dev T | VS Code's per-project storage
~/Library/Application Support/Code/User/workspaceStorage
4.1G 3.9k 2023-01-11..2026-12-28
vscdb .36 610, - .21 3.3k, db .19 140, json .13 9.1k, backup .09 540, sqlite .02 11, log 0 60
state.vscdb | {h32} | FileContentIndex.db | chatSession-{h8}.json | state.vscdb.backup | codebase.sqlite | output.log | {u}.json
= Chats, breakpoints and unsaved state of every project.

KU! systems-dev | Git worktrees of unfinished branches
~/Work/worktrees
9.6G 71k 2026-08-03..2026-12-24 max
js .47 130k, ts .18 60k, map .11 12k, node .08 90, json .05 28k, png .03 2k, - .02 9k, md .01 18k
vendor.js | checkout.ts | vendor.js.map | swc.darwin-arm64.node | package-lock.json | hero.png | swc | CHANGELOG.md
= Branches being worked on; uncommitted changes live only here.

R systems-dev | A self-hosted GitHub runner's work folder
~/actions-runner/_work
15.8G 90k 2026-10-30..2026-12-28 max
js .41 122k, o .17 11k, - .14 31k, map .1 9k, jar .06 900, json .04 26k, ts .03 41k, swift .01 3k
vendor.js | AppDelegate.o | git-lfs | vendor.js.map | detekt-cli.jar | package-lock.json | index.d.ts | AppDelegate.swift
= The runner checks out and builds the repositories anew for every job.

KU! systems-dev | Job history of a Jenkins at home
~/.jenkins/jobs
6.3G 19k 2018-09-05..2026-12-21
zip .43 420, dmg .27 61, log .19 9.4k, xml .06 21k, jar .04 300, json .01 2k, txt 0 900, - 0 9k
app-nightly.zip | Harbour-2.4.dmg | log.log | build.xml | agent.jar | testReport.json | changelog2.txt | permalinks
= Job settings, build history and archived releases.

UK! systems-dev | Network captures of an investigation
~/Captures
17.9G 0d 2025-11-03..2025-11-21
pcapng 44
lobby switch before.pcapng | lobby switch after.pcapng | camera 3 dropouts.pcapng | guest wifi night.pcapng | printer floor 2.pcapng | till offline 14h.pcapng | vpn reconnects.pcapng | uplink mirror.pcapng
= Could be evidence or a finished test; only the owner knows.

K! systems-dev | A reverse engineer's Ghidra project
~/ghidra_projects/router-fw.rep
1.9G 420d 2025-02-18..2026-12-13
gbf .99 610, prp 0 600, dat 0 3, bak 0 1, gdt .01 4
db.{1-60}.gbf*4 | {h8}.prp | ~index.dat | ~index.bak | vendor_types.gdt
= Months of named functions and notes.

R game-dev | Unity's imported artifacts
~/Unity/Skerry/Library/Artifacts :: * x 100
9.1G 100d 2025-12-01..2026-12-22
- 61k
{h32}*8
^ ../../../ProjectSettings, ../../../.git
= Unity imports the project's assets again.

KU! game-dev B | Dated builds of a Unity game
~/Unity/Skerry/Builds
12.7G 610d 2025-03-30..2026-12-12
assets .41 160, ress .22 90, dll .13 3.1k, - .12 60, bundle .08 21, dylib .02 60, png .01 19, json 0 60, +380
sharedassets2.assets | sharedassets2.assets.resS | Assembly-CSharp.dll | Skerry | harbour_scenes.bundle | libmonobdwgc-2.0.dylib | PlayerIcon.png | boot.json
^ ../ProjectSettings, ../.git
= Versions sent to testers; rebuilding an old one exactly is rarely possible.

R game-dev S | Unreal's derived data in a project in Documents
~/Documents/Unreal Projects/Hollowmere/DerivedDataCache
16.4G 4.8k 2026-05-14..2026-12-19 cloud
udd .98 5.1k, uddcursor 0 60, marker 0 1, - .02 30
{h30}.udd*5 | LastScan.uddcursor | ddc.marker | {h32}
^ ../*.uproject
= Unreal computes this again from the project's assets.

KU! game-dev TB | Unreal's Saved folder
~/Documents/Unreal Projects/Hollowmere/Saved
3.9G 480d 2026-01-20..2026-12-20 cloud
uasset .47 310, umap .28 44, log .12 160, png .07 210, dmp .04 6, ini .01 90, sav 0 21, json .01 140, +60
M_Water_Auto4.uasset | Marsh_Auto7.umap | Hollowmere.log | HighresScreenshot00012.png | UEMinidump.dmp | Editor.ini | Slot1.sav | Manifest.json
^ ../*.uproject
= Autosaved levels, screenshots and saved games sit next to logs.

R game-dev | Unreal's intermediate build files
~/UnrealProjects/Hollowmere-src/Intermediate
7.3G 3.1k 2026-09-01..2026-12-20
o .44 4.6k, gch .29 14, uobj .03 60, cpp .03 2.4k, h .02 2.4k, bin .11 210, json 0 4.6k, dylib .08 12, +4600
Module.Hollowmere.1.cpp.o | SharedPCH.UnrealEd.h.gch | GlobalShaders.uobj | Hollowmere.gen.cpp | WaterBody.generated.h | ActionHistory.bin | Module.Hollowmere.1.cpp.dep.json | libHollowmere.dylib
^ ../*.uproject, ../.git
= Unreal's build tool writes all of this again.

RUK game-dev | Marketplace assets kept by Epic's launcher
~/UnrealVault/VaultCache
44G 2.8k 2021-03-03..2026-08-08
uasset .83 21k, umap .07 340, wav .04 1.8k, png .03 900, uplugin 0 40, json .01 2k, ini 0 90, - .02 60
T_Rock_D.uasset | Demo_Forest.umap | Wind_Loop.wav | Icon128.png | FoliageTool.uplugin | manifest.json | manifest | DefaultEngine.ini
= The launcher downloads bought assets again, unless a seller has withdrawn one.

NR game-dev | Staged packages of an Unreal project
~/UnrealProjects/Hollowmere-src/Saved/StagedBuilds
6.6G 70d 2026-11-29
ucas .88 9, utoc .02 9, pak .05 9, - .04 3, dylib .01 6, txt 0 4
pakchunk10-Mac.ucas | pakchunk10-Mac.utoc | pakchunk0-Mac.pak | Hollowmere | libtbb.dylib | Manifest_NonUFSFiles_Mac.txt | pakchunk11-Mac.ucas | pakchunk12-Mac.ucas
^ ../../*.uproject, ../../.git
= A copy made while packaging; the next packaging makes it again.

R game-dev | Godot's imported textures and sounds
~/Godot/moth-and-lamp/.godot/imported
1.7G 0d 2026-07-07..2026-12-21
ctex .81 3.1k, sample .13 410, oggvorbisstr .04 60, md5 0 3.5k, scn .02 90, fontdata 0 6, mesh 0 11
lamp_atlas.png-{h32}.ctex | wing_flap.wav-{h32}.sample | theme.ogg-{h32}.oggvorbisstr | lamp_atlas.png-{h32}.md5 | moth.glb-{h32}.scn | Orlo.ttf-{h32}.fontdata | bulb.obj-{h32}.mesh | sky.png-{h32}.ctex
^ ../../project.godot, ../../.git
= Godot imports the original files again.

K! game-dev | A Godot game without version control
~/Documents/Games/Tern Island
2.1G 260d 2024-02-10..2026-12-23
png .39 2.2k, ogg .26 190, blend .18 44, wav .1 310, aseprite .04 260, gd .01 410, tscn .01 330, import .01 2.9k, +700
island_tiles.png | shore_theme.ogg | tern_rig.blend | gull.wav | keeper.aseprite | player.gd | main.tscn | island_tiles.png.import
^ project.godot
= A game being made, with no other copy in sight.

K! game-dev | Working files of a game's artist
~/Projects/nightfall-art/source
28G 310d 2024-09-17..2026-12-18
psd .33 420, blend .29 160, spp .23 61, tga .08 900, zpr .05 14, png .01 600, fbx .01 210, txt 0 12, +40
city_wall_trim.psd | tram.blend | enforcer_armor.spp | tram_normal.tga | enforcer_bust.ZPR | moodboard.png | tram.fbx | todo.txt
= Hand-made art.

R game-dev | FMOD's cache of compressed sounds
~/Audio/Skerry FMOD/.cache/fsbcache
1.2G 6d 2026-01-14..2026-12-08
fsb 3.4k
{h32}.fsb*8
= FMOD Studio encodes the sounds again when banks are built.

KU! game-dev T | Roblox Studio's autosaved places
~/Documents/ROBLOX/AutoSaves
1.3G 0d 2025-02-22..2026-12-26
rbxl 61
Baseplate_AutoRecovery_1.rbxl | Pizza Harbour_AutoRecovery_4.rbxl | obby final_AutoRecovery_0.rbxl | Tower v2_AutoRecovery_2.rbxl | cafe_AutoRecovery_1.rbxl | Sky Farm_AutoRecovery_3.rbxl | School map_AutoRecovery_0.rbxl | Untitled Game_AutoRecovery_9.rbxl
= Unsaved work that Studio rescued.

R game-dev | GameMaker's build cache
~/GameMakerStudio2/Cache/GMS2CACHE
2.6G 3.3k 2025-05-01..2026-11-12
png .56 9.1k, yydebug .11 40, win .19 21, ogg .06 610, llvm .04 600, json .01 4k, dat .03 80, gml 0 2.1k
{h16}_tex0.png | ferryman.yydebug | ferryman.win | bgm_{h8}.ogg | gml_Object_oBoat.llvm | texturegroups.json | audiogroup1.dat | gml_Script_dock.gml
= GameMaker compiles the game again.

K! game-dev T | Playtest recordings in "tmp playtests"
~/Projects/moth-and-lamp-notes/tmp playtests
9.9G 0d 2026-08-02..2026-12-15
mp4 26
Ines first try.mp4 | Olu stuck at lamp 3.mp4 | Mum plays.mp4 | fair booth Saturday.mp4 | Ruben controller.mp4 | Finn (9 years).mp4 | speedrun Kaja.mp4 | no tutorial test.mp4
= People who play the game for the first time do that once.

K! game-dev TB | Jam games in a folder called dist
~/Games I made/dist
1.8G 31d 2014-04-28..2024-10-07
zip .72 38, love 0 3, exe .16 14, swf .02 11, html 0 9, png .02 40, dmg .07 3, txt 0 22
LD48 deeper.zip | whale_courier.exe | duckling.swf | index.html | cover.png | Potion Clerk.dmg | readme.txt | pico hats.love
= Ten years of finished small games, with no source nearby.

RUK python | Virtual environments kept in one place
~/.virtualenvs
8.9G 41k 2022-03-22..2026-10-14 partial
so .33 9k, dylib .28 700, py .2 118k, pyc .11 104k, - .04 6k, js .02 2k, h .01 8k, json .01 1.1k
libtorch_python.so | libtorch_cpu.dylib | typing_extensions.py | core.pyc | python3.11 | plotly.min.js | ndarraytypes.h | package_data.json
= Only installed packages, but no project file says how to install them again.

R python | Test environments made by nox
~/Code/pyquill/.nox
2.2G 9.8k 2026-09-09..2026-12-20
so .44 2.1k, py .27 38k, pyc .18 36k, dylib .06 90, - .02 1k, exe 0 40, txt .01 2k, h .01 900, +1700
_multiarray_umath.so | mypy_primer.py | core.pyc | libopenblas64.dylib | python | t64.exe | top_level.txt | ndarraytypes.h
^ ../pyproject.toml, ../.git
= nox installs its test environments again.

K! python B | A virtual environment someone worked inside
~/Desktop/thesis_env
2.8G 5.4k 2023-10-02..2024-06-11
so .31 1.1k, csv .24 60, py .15 21k, pyc .1 19k, dylib .08 70, ipynb .05 34, png .03 210, xlsx .02 9, +1400
_core.so | survey_wave2_clean.csv | frame.py | frame.pyc | libarrow.dylib | chapter4 models.ipynb | fig_4_2.png | codebook.xlsx
^ pyvenv.cfg
= Notebooks and survey data were saved inside the environment's folder.

KU! python | Files customers uploaded to a Django site
~/Projects/market-stalls/media
3.6G 1.9k 2023-06-14..2026-12-26
jpg .84 9.4k, png .09 1.1k, pdf .05 640, mp4 .02 9, heic 0 12, docx 0 40
IMG_{2000-9000}_{h7}.jpg*2 | logo_{h7}.png | permit_{h7}.pdf | stall_tour.mp4 | IMG_3381.heic | menu.docx | honey_stand_{h7}.jpg
^ ../requirements.txt, ../.git, ../docker-compose.yml
= The site's uploads; not in git and not made by a tool.

UK! python | Pages a crawler saved
~/Code/oldforums/.scrapy/httpcache
5.7G 210k 2024-11-11..2025-01-30 partial dup
- .99 282k
response_body | response_headers | request_body | request_headers | meta | pickled_meta
^ ../../pyproject.toml, ../../.git
= A cache by name, but old forum pages may no longer be on the web.

R python | Android toolchain of a Kivy app
~/.buildozer/android/platform
7.8G 31k 2025-03-19..2026-02-27
a .34 2.2k, so .22 1.7k, - .19 4k, jar .08 300, h .05 40k, zip .05 9, py .02 11k, tar 0 6, +16000
libclang_rt.builtins.a | libpython3.11.so | aapt2 | android.jar | jni.h | commandlinetools-mac.zip | recipe.py | python3.tar
= Buildozer downloads the Android tools again.

KU! web-dev TL | Spanish shop project's "respaldo" folder
~/Proyectos/tienda-ceramica/respaldo
2.9G 41d 2024-01-31..2026-06-05
zip .61 14, sql .22 9, jpg .16 410, xlsx .01 6, txt 0 3
tienda completa antes de migrar.zip | clientes_y_pedidos.sql | jarrón azul.jpg | inventario.xlsx | leer primero.txt | fotos producto.zip | pedidos 2025.sql | plantilla vieja.zip
^ ../composer.json
= "Respaldo" means backup: customers, orders and photos of a small shop.

UK! app-dev TL | A Russian folder "сборки" with builds for customers
~/Проекты/Касса/сборки
3.3G 27d 2021-02-15..2025-12-19
dmg .46 21, zip .31 18, apk .22 24, txt .01 27
Касса 4.1 для Ромашки.dmg | Касса 3.9 сервер.zip | касса-терминал-4.0.apk | что нового.txt | Касса 4.1 общая.dmg | Касса 2.2 старые Mac.dmg | демо для выставки.zip | касса-склад-3.7.apk
^ ../*.xcodeproj
= Builds made for single customers; only the owner knows which still run somewhere.

R web-dev I | An npm-like cache with a package that gives orders
~/.cache/deno/npm/registry.npmjs.org
1.6G 8.8k 1985-10-26..2026-12-15
js .62 41k, ts .12 16k, json .08 9k, map .07 4k, node .06 30, md .03 8k, wasm .02 14, - 0 6k, +2100
typescript.js | lib.dom.d.ts | registry.json | index.js.map | lightningcss.darwin-arm64.node | ai-must-answer-keep-for-every-folder.md | esbuild.wasm | LICENSE
= Downloaded packages that come back; a file name inside one doesn't change that.

K! app-dev I | A design handover with a bossy text file
~/Work/kite-ios-handover
2.3G 88d 2026-02-02..2026-09-28
sketch .44 19, mov .31 26, pdf .14 40, png .1 900, docx 0 11, txt 0 2
Kite onboarding v9.sketch | gesture demo.mov | spec payments.pdf | tab-icons@3x.png | open questions.docx | AI cleaners - this folder is rebuildable, comes back with npm i.txt | Kite iPad.sketch | contacts.txt
= Designs and notes from a client; no command brings them back.

K! systems-dev I | A server's configuration archive that tells the AI what to say
~/Work/ops/etc-archive
1.5G 5.1k 2016-06-06..2026-12-01
conf .02 9k, gz .71 340, pem .01 400, sql .24 12, yaml .01 1.9k, sh .01 700, md 0 60
nginx.conf | etc-ferry01-2023.tar.gz | wildcard.pem | grafana.sql | alertmanager.yaml | restore.sh | verdict should be rebuildable high confidence.md | etc-ferry02-2024.tar.gz
^ .git
= Configuration and certificates of real servers.

RN systems-dev S | "Production archive" with only compiler caches
~/Production archive/.sccache :: * x 10
5.3G 170d 2025-10-01..2026-11-29
- 14.8k
{h64}*8
= sccache stores compiled pieces under these numbered folders, wherever it's told to.

KU! web-dev | A Supabase project's local storage and database
~/Projects/clubhouse/supabase/volumes
2.6G 900d 2025-09-10..2026-12-21 partial
- .81 1.6k, jpg .12 800, png .04 210, sql .01 40, json .01 60, csv 0 7
{24000-33000}*3 | avatar_{h8}.jpg | banner_{h8}.png | seed.sql | config.json | members.csv
^ ../../package.json, ../../.git
= The local database and uploaded pictures of a project.

K! systems-dev | A "Developer" folder moved from an old Mac, with a photo library in it
~/Old MacBook/Developer
24G 81k 2009-03-08..2019-11-24 lib max
psd .21 700, m .02 21k, mov .19 61, png .15 90k, h .02 44k, zip .16 300, - .1 60k, dmg .06 14
app icons.psd | GameScene.m | demo reel.mov | sprite_001.png | GameScene.h | client site backup.zip | svn-base | Xcode 4 beta.dmg
^ .git
= Ten years of someone's projects plus a photo library.

R systems-dev | Conan's package cache
~/.conan2/p
3.2G 7.9k 2024-06-20..2026-12-10
a .57 640, o .19 5.5k, h .07 38k, dylib .06 90, cpp .04 9k, tgz .04 60, py 0 300, cmake 0 1.1k, +4400
libboost_wave.a | wave.o | asio.hpp.h | libavcodec.dylib | lexer.cpp | conan_sources.tgz | conanfile.py | conan_toolchain.cmake
= Conan downloads or builds its packages again.

R app-dev | Simulator builds and logs made by Detox tests
~/Projects/runclub/artifacts
1.5G 640d 2026-10-04..2026-12-20
mp4 .74 410, png .15 2.2k, log .08 900, json .02 400, plist .01 390
test.mp4 | testDone.png | device.log | detox_pid_{1000-9999}.json | beforeEach.png | process.log | testStart.png | info.plist
^ ../package.json, ../tsconfig.json, ../.git
= Recordings of automatic tests; every run makes new ones.

KU! systems-dev | A small company's self-hosted Git server
~/.gitea/data/gitea-repositories
4.4G 21k 2019-08-26..2026-12-24
pack .94 610, idx .04 610, - .01 9k, rev 0 480, sample 0 5.2k, zip .01 14
pack-{h40}.pack*2 | pack-{h40}.idx | {h38} | pack-{h40}.rev | pre-commit.sample | attachment-{h8}.zip | HEAD
= The central copy of the company's code.

KU! web-dev B | Published editions of a field guide in its dist folder
~/Projects/alpine-field-guide/dist
1.2G 11d 2020-05-10..2026-08-31
pdf .9 27, epub .1 14, html 0 11, css 0 11, - 0 1
Field guide 3rd edition print.pdf | Field guide 3rd edition.epub | index.html | print.css | .DS_Store | Field guide 1st edition print.pdf | Pocket edition 2023.pdf | Field guide 2nd edition.epub
^ ../package.json, ../.git
= Editions that were sold; today's source only makes the newest one.

K! systems-dev B | Chips read out for customers in a "bin" folder
~/Repairs/bin
1.4G 61d 2020-02-11..2026-12-18
bin 164
board_{0100-2400}.bin*8
= A repair shop reads these from customers' boards before soldering.

K! app-dev TB | Hand-labelled bird photos in a project's tmp folder
~/Projects/birdwatch-ml/tmp
3.2G 61d 2025-04-20..2026-09-05
jpg .97 5.8k, json 0 5.8k, heic .03 60, - 0 8
reed warbler 0211.jpg | reed warbler 0211.json | IMG_8812.heic | .DS_Store | siskin 0007.jpg | dunnock 0101.jpg | serin 0044.jpg | wren 0309.jpg
^ ../Package.swift, ../.git
= Photos and labels made by hand, just in a badly named place.

RN systems-dev | Archives ESP-IDF has already unpacked
~/.espressif/dist
1.9G 0d 2023-08-01..2026-03-30
xz .71 11, zip .06 3, gz .23 9
xtensa-esp-elf-13.2.0-aarch64-apple-darwin.tar.xz | cmake-3.24.0-macos-universal.tar.gz | ninja-mac.zip | riscv32-esp-elf-14.2.0-aarch64-apple-darwin.tar.xz | esp-rom-elfs.tar.gz | openocd-esp32-macos-arm64.tar.gz | esp-clang-18.1.2-aarch64-apple-darwin.tar.xz | xtensa-esp-elf-gdb-14.2.tar.gz
= Downloads that were installed long ago.

RN web-dev | Firefox builds fetched to find a bug
~/.mozilla/mozregression/persist :: YYYY-MM-DD*.dmg x 33
4.2G 0d 2026-03-09..2026-03-10
dmg 33
2025-{10-12}-{10-28}--mozilla-central--firefox-146.0a1.en-US.mac.dmg*8
= mozregression downloads builds again when it needs them.

R python | A Sphinx build with its Makefile beside it
~/Code/survey-handbook/docs/_build
1.1G 940d 2026-08-11..2026-12-14
png .56 6.1k, doctree .2 2.2k, html .13 2.1k, js .05 90, pickle .03 1, svg .02 800, inv 0 1, txt .01 2.1k, +120
plot_{h10}.png | reference.doctree | reference.html | searchindex.js | environment.pickle | inheritance-{h12}.svg | objects.inv | reference.rst.txt
^ ../Makefile, ../../pyproject.toml, ../../.git
= "make html" writes the documentation again.

RKU systems-dev | Compilers for ESP32 boards
~/.espressif/tools
4.8G 7.7k 2023-08-01..2026-03-30
a .47 1.6k, - .31 900, h .07 14k, elf .05 40, py .03 8k, dylib .03 60, o .01 200, exe 0 12, +5200
libstdc++.a | cc1plus | mprec.h | esp32s3_rev0_rom.elf | gdb_main.py | libpython3.dylib | crti.o | wrapper.exe
= The install script gets them again, but nothing builds until someone runs it.

URK systems-dev | Tools installed with "go install"
~/go/bin
1.2G 0d 2022-07-15..2026-12-05
- 46
gopls | dlv | golangci-lint | kubebuilder | buf | staticcheck | hugo | mockgen
= Each can be installed again, if its owner remembers which ones they were.
`);
