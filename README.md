# sml-unionfind

[![CI](https://github.com/sjqtentacles/sml-unionfind/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-unionfind/actions/workflows/ci.yml)

A disjoint-set (union-find) data structure for Standard ML, with **union by
rank** and **path compression** for near-constant amortised cost per
operation. Pure SML over the Basis library, with no dependencies.

The structure tracks a partition of the integers `0 .. n-1` into disjoint
sets and answers two questions quickly: *which set is x in?* (`find`) and
*are a and b in the same set?* (`connected`), while `union` merges sets.

Verified on **MLton** and **Poly/ML**; the suite produces byte-for-byte
identical output across both.

## API

```sml
signature UNIONFIND =
sig
  type t
  val make      : int -> t                 (* n singletons {0}..{n-1}; Size if n<0 *)
  val find      : t -> int -> int * t       (* representative; t threaded (compressed) *)
  val union     : t -> int -> int -> t      (* merge a's and b's sets *)
  val connected : t -> int -> int -> bool * t
  val count     : t -> int                  (* number of disjoint sets *)
end
```

### Mutation semantics

`t` owns a small amount of private mutable state -- the `parent` and `rank`
arrays of the classic disjoint-set forest. That mutation is an internal
optimisation only: path compression rewrites parent links during `find`, but
never changes which sets exist. The externally observable behaviour is
therefore purely functional and deterministic, identical across compilers.

Because `find` and `connected` compress paths, they thread `t` back to the
caller to make that effect explicit in the type, even though the value
returned is the same structure. `count` needs no threading.

### Example

```sml
val uf = Unionfind.make 10              (* 10 singletons; count = 10 *)
val uf = Unionfind.union uf 0 1
val uf = Unionfind.union uf 1 2         (* {0,1,2} now one set *)
val (yes, uf) = Unionfind.connected uf 0 2   (* yes = true *)
val () = print (Int.toString (Unionfind.count uf) ^ "\n")  (* 8 *)
```

## Build & test

Requires [MLton](http://mlton.org/) and/or [Poly/ML](https://polyml.org/).

```sh
make test        # build + run the suite under MLton
make test-poly   # run the suite under Poly/ML
make all-tests   # both
make example     # build + run the grid percolation demo
make clean
```

## Demo

`make example` builds `examples/demo.sml`, a grid percolation simulation. It
opens cells from a fixed pseudo-random pattern (a small deterministic LCG --
no clock or randomness, so the output never changes), unions adjacent open
cells, and uses two virtual anchor nodes to decide whether open cells form a
path from the top row to the bottom. The grid is drawn as ASCII:

```
#  closed      .  open      ~  open and connected to the top (full)
```

The demo is intentionally dependency-free. A richer PNG rendering of the
percolating cluster could be added later (e.g. via an image library); for now
the output is ASCII.

## Installing with smlpkg

```sh
smlpkg add github.com/sjqtentacles/sml-unionfind
smlpkg sync
```

Reference `lib/github.com/sjqtentacles/sml-unionfind/unionfind.mlb` from your
own `.mlb` (MLton / MLKit), or feed `sources.mlb` to `tools/polybuild`
(Poly/ML).

## Layout

```
sml.pkg                                       smlpkg manifest
Makefile                                      MLton + Poly/ML targets
.github/workflows/ci.yml                      CI: MLton + Poly/ML
lib/github.com/sjqtentacles/sml-unionfind/
  unionfind.sig    UNIONFIND signature
  unionfind.sml    union by rank + path compression
  sources.mlb      ordered source list
  unionfind.mlb    public basis
test/
  harness.sml  shared assertion harness
  test.sml     deterministic suite (22 checks)
  entry.sml / main.sml
examples/
  demo.sml     grid percolation demo (ASCII)
tools/polybuild  Poly/ML build wrapper
```

## Tests

22 deterministic checks covering initial state, transitive unions, set
counting, self-union / redundant-union no-ops, multi-component sequences with
representative equality, full merging, and edge cases (`make 0`, `make 1`).
Run `make all-tests` to verify identical output under both compilers.

## License

MIT. See [LICENSE](LICENSE).
