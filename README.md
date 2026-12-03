# cowsay.wasm

[cowsay](https://github.com/cowsay-org/cowsay) reimplemented in C for `wasm32-wasip1`.
cowsay is (c) 1999-2000 Tony Monroe, and cowsay-org maintains it since.

The popular wasm build of cowsay is [a Rust clone](https://github.com/wapm-packages/cowsay).
It weighs 700+ kB for a program that prints a cow.
That cow also has [broken legs](https://x.com/make_now_just/status/2100555120329347437).

This one stays under 100 kB, and its cow stands straight.
It prints exactly what cowsay 3.8.4 prints.

```console
$ echo moo | wasmtime run cowsay.wasm
 _____
< moo >
 -----
        \   ^__^
         \  (oo)\_______
            (__)\       )\/\
                ||----w |
                ||     ||
```

## Installation

Homebrew installs `cowsay.wasm` as a native executable.

```console
$ brew install dewasm/tap/cowsay-wasm
$ cowsay.wasm moo
```

## Building

The tests read third-party cowfiles from submodules.
Run `git submodule update --init` once after cloning.

This project uses [`mise`](https://mise.jdx.dev) to fix versions of tools:
`wasi-sdk`, `binaryen`, `wasmtime`, and `shellcheck`.
`mise install` sets them up as the build environment.
Without mise, point `WASI_SDK_PATH` at a wasi-sdk and have `wasm-opt` and `wasmtime` on your `PATH`.

```console
$ make                        # build cowsay.wasm
$ make cowsay-native          # build host binary
$ make check                  # run the whole test suite (width + wasm + native + size + docs)
$ make check-width            # run the test for width computation
$ make check-wasm             # run the differential test with cowsay.wasm
$ make cowsay-debug.wasm      # build cowsay.wasm with DWARF debug information
$ make check-debug            # run the differential test with cowsay-debug.wasm
$ make check-native           # run the differential test with the host binary
$ make check-size             # check whether cowsay.wasm is under 100 kB
$ make check-docs             # check the versions the documents name against their sources
$ make check-third-party-cows # run the differential test on every third-party cowfile
                              # (it use the host binary, or wasm if COWSAY_TEST_MODE=wasm specified)
$ make lint                   # run lint (shellcheck, perl -c)
$ make update-ucd UNICODE_VERSION=<version>
                              # refresh ucd/ to that Unicode version
```

## Behavior

For ASCII input, stdout, stderr and the exit code are identical to cowsay 3.8.4 under a modern Perl.
The only exceptions are intended fixes for bugs of the original.
Non-ASCII input, meanwhile, is measured in terminal columns rather than bytes.
Grapheme clusters stay whole, East Asian and emoji characters take two columns,
and an ANSI colour survives a wrapped line.
For the full specification, and the suite that enforces it, see [test/README.md](test/README.md).

### Cowfiles

The binary contains the `.cow` files of cowsay 3.8.4, plus **our own `clawd`**, a Claude Code crab.
That way `-f name` and `-l` work without any filesystem access at all.

Unlike the plain-text cowfiles of the original, `clawd` is drawn with ANSI truecolor escapes.
They pass through to the output, so a pipe or a file gets them too.

![cowsay -f clawd, as a terminal renders it](docs/clawd.svg)

`-f` takes a file of that name first.
Otherwise it searches the built-in cowfiles, then each directory of `COWPATH`, as cowsay 3.8.4 does.
Each one is searched for `name`, then for `name.cow`.
`COWSAY_ONLY_COWPATH=1` leaves the built-in cowfiles out.
Under a wasm runtime, a directory needs a preopen:

```console
$ wasmtime run --dir my-cows --env COWPATH=my-cows cowsay.wasm -f my-cow
```

A cowfile is a Perl script, but this implementation reads a restricted grammar of it instead.
[test/README.md](test/README.md) states that grammar in full, and anything outside it is refused.

### `cowthink`

Like the original, thought bubbles are selected by the program name.
So an invocation path containing `think`, in any case, switches to `cowthink`.

```console
$ cp cowsay.wasm cowthink.wasm && echo moo | wasmtime run cowthink.wasm
```

## License

GPL-3.0-only, the license of cowsay.
The cowfiles under `cows/`, other than `clawd`, are taken from cowsay 3.8.4 unmodified.
