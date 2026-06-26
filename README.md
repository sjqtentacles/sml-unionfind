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
  val make        : int -> t                 (* n singletons {0}..{n-1}; Size if n<0 *)
  val find        : t -> int -> int * t       (* representative; t threaded (compressed) *)
  val union       : t -> int -> int -> t      (* merge a's and b's sets *)
  val unionD      : t -> int -> int -> bool * t  (* union; reports if a merge happened *)
  val connected   : t -> int -> int -> bool * t
  val count       : t -> int                  (* number of disjoint sets *)
  val length      : t -> int                  (* total elements (the n) *)
  val size        : t -> int -> int * t       (* size of x's set *)
  val componentOf : t -> int -> int list * t  (* members of x's set, ascending *)
  val components  : t -> int list list * t    (* all sets as ascending lists *)
end
```

A second, fully **persistent** generic union-find — `UnionFindFn` — works over
an arbitrary ordered element type (not just a dense `0..n-1` range), backed by
an immutable association list and parameterised by a comparison:

```sml
signature UNIONFIND_FN =
sig
  type elem
  type t
  val empty     : t
  val add       : t -> elem -> t
  val find      : t -> elem -> elem
  val union     : t -> elem -> elem -> t
  val connected : t -> elem -> elem -> bool
  val count     : t -> int
  val members   : t -> elem -> elem list
end

functor UnionFindFn (Key : sig
                             type ord_key
                             val compare : ord_key * ord_key -> order
                           end) :> UNIONFIND_FN where type elem = Key.ord_key
```

### Mutation semantics

`t` owns a small amount of private mutable state -- the `parent`, `rank`, and
`size` arrays of the classic disjoint-set forest. That mutation is an internal
optimisation only: path compression rewrites parent links during `find`, but
never changes which sets exist. The externally observable behaviour is
therefore purely functional and deterministic, identical across compilers.
(`UnionFindFn`, by contrast, performs *no* mutation at all.)

Because `find`, `connected`, `size`, `componentOf`, and `components` may
compress paths, they thread `t` back to the caller to make that effect explicit
in the type, even though the value returned is the same structure. `count` and
`length` need no threading.

### Example

```sml
val uf = Unionfind.make 10              (* 10 singletons; count = 10 *)
val uf = Unionfind.union uf 0 1
val uf = Unionfind.union uf 1 2         (* {0,1,2} now one set *)
val (yes, uf) = Unionfind.connected uf 0 2   (* yes = true *)
val (sz, uf)  = Unionfind.size uf 0          (* sz = 3 *)
val (members, uf) = Unionfind.componentOf uf 0  (* [0,1,2] *)
val (merged, uf)  = Unionfind.unionD uf 0 2     (* merged = false (already joined) *)
val () = print (Int.toString (Unionfind.count uf) ^ "\n")  (* 8 *)

(* generic, persistent variant over strings *)
structure SUF = UnionFindFn (struct type ord_key = string
                                    val compare = String.compare end)
val s = SUF.union (SUF.union SUF.empty "a" "b") "b" "c"
val () = print (Bool.toString (SUF.connected s "a" "c") ^ "\n")  (* true *)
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
  test.sml     deterministic suite (54 checks)
  entry.sml / main.sml
examples/
  demo.sml     grid percolation demo (ASCII)
tools/polybuild  Poly/ML build wrapper
```

## Tests

54 deterministic checks covering initial state, transitive unions, set
counting, self-union / redundant-union no-ops, multi-component sequences with
representative equality, full merging, edge cases (`make 0`, `make 1`); the new
`length`/`size`, `unionD` merge reporting, `componentOf`/`components`; exception
paths (`Size`, `Subscript`); a randomized connectivity oracle that cross-checks
the union-find against a brute-force transitive closure on every pair; and the
generic `UnionFindFn` over both `int` and `string` keys. Run `make all-tests`
to verify identical output under both compilers.

## License

MIT. See [LICENSE](LICENSE).
