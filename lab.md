# Lab results, node_modules, macOS 26.7.3 (25G342), arm64, 2026-12-24 7d31b81

## projects

v24.24.0
11.21.3
$ find ~/Projects -name node_modules -type d -prune -exec du -sh {} +
481M	/Users/runner/Projects/shop/node_modules
102M	/Users/runner/Projects/old/api/node_modules
 98M	/Users/runner/Projects/blog/node_modules

real	0m0.171s
user	0m0.012s
sys	0m0.153s
without -prune:       38 folders, with:        3
      26.4 MB  shop/.next
🍺  visual-studio-code was successfully installed!
Extension 'dbaeumer.vscode-eslint' v3.0.34 was successfully installed.
Extension 'ms-python.vscode-pylance' v2026.4.1 was successfully installed.
every node_modules on this Mac:
npm root -g: /opt/homebrew/lib/node_modules
     494.0 MB  /Users/runner/Projects/shop/node_modules
     106.5 MB  /Users/runner/Projects/old/api/node_modules
     103.0 MB  /Users/runner/Projects/blog/node_modules
      24.0 MB  /Users/runner/hostedtoolcache/CodeQL/2.27.7/x64/codeql/javascript/tools/typescript-parser-wrapper/node_modules
      18.7 MB  /opt/homebrew/Cellar/node@24/24.24.0/lib/node_modules
      17.9 MB  /Users/runner/actions-runner/cached/externals/node24/lib/node_modules
      17.9 MB  /Users/runner/hostedtoolcache/node/24.24.0/arm64/lib/node_modules
      17.9 MB  /opt/runner-cache/externals/node24/lib/node_modules
      17.8 MB  /Applications/Visual Studio Code.app/Contents/Resources/app/extensions/node_modules
      16.7 MB  /Users/runner/hostedtoolcache/node/22.24.0/arm64/lib/node_modules
      16.2 MB  /Users/runner/actions-runner/cached/externals/node20/lib/node_modules
       7.5 MB  /Users/runner/.vscode/extensions/ms-python.python-2026.14.0-darwin-arm64/out/client/node_modules
       7.0 MB  /Applications/Visual Studio Code.app/Contents/Resources/app/node_modules
       1.7 MB  /Users/runner/.npm/_npx/cc2145a2fe1558fa/node_modules
       1.6 MB  /Users/runner/.npm/_npx/1415fee72ff6294b/node_modules
       0.2 MB  /Applications/Visual Studio Code.app/Contents/Resources/app/extensions/git/node_modules
       0.1 MB  /Applications/Visual Studio Code.app/Contents/Resources/app/extensions/copilot/node_modules
7.1M	/Users/runner/.vscode/extensions/ms-python.python-2026.14.0-darwin-arm64/out/client/node_modules
--- the trash command
/usr/bin/trash
TRASH(8)		    System Manager's Manual		      TRASH(8)

NAME
     trash – Moves files and directories to the user trash folder

SYNOPSIS
     trash [-h] [--help] [-s] [-stopOnError] [-v] [--verbose] FILE [FILE...]

DESCRIPTION
     The trash moves files and directories into the user trash folder.	The
     options are as follows:

     -h | --help
		display usage information for the tool and exit

     -v | --verbose
		display more verbose status

     -s | --stopOnError
		exit with an error if any move to a trash folder fails

EXAMPLES
     In a directory with a file named "Foo.txt" and a directory "Bar",

     trash Foo.txt Bar

     moves the file and directory into the user's trash folder, if it exists
     and permissions allow the items to be moved into the user's trash folder.

HISTORY
git sees nothing above this line
files:    22025

real	0m0.059s
user	0m0.011s
sys	0m0.009s
ls: node_modules: No such file or directory
.DS_Store
node_modules
  run `npm fund` for details

found 0 vulnerabilities

real	0m7.313s
user	0m4.185s
sys	0m4.801s

○  (Static)  prerendered as static content

blog without node_modules:
> blog@0.0.0 build
> tsc -b && vite build

sh: tsc: command not found
npm warn install-scripts
npm warn install-scripts Run `npm install-scripts ls` to review, or `npm install-scripts approve <pkg>` to allow.

real	0m0.740s
user	0m0.645s
sys	0m0.321s
dist/assets/index-BJp7vQGc.js   221.01 kB │ gzip: 69.02 kB

[32m✓ built in 78ms[39m
no lock file:
npm error code EUSAGE
npm error
npm error The `npm ci` command can only install with an existing package-lock.json or
npm error npm-shrinkwrap.json with lockfileVersion >= 1. Run an install with npm@5 or
--- node_modules opened by a running server
before 200
after 500
  ]
}
 GET / 500 in 9ms
 GET / 500 in 9ms
